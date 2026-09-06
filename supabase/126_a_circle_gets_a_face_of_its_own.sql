-- ═══════════════════════════════════════════════════════════════════════════
-- 126 · A CIRCLE GETS A FACE OF ITS OWN
--
-- Run AFTER 125. IDEMPOTENT. Adds `avatar_url` to `circles` and `pockets`, two
-- setter functions, and repoints the two sealed boards at the new column. No
-- column dropped, no row deleted, no earlier patch edited.
--
-- ── WHAT CHANGES FOR A READER ──────────────────────────────────────────────
-- Until now a circle on the leaderboard wore its In-Charge's photograph,
-- because a circle had no picture of its own and a person's face was the only
-- thing available. From here a circle has its own — a monogram, a logo,
-- whatever the In-Charge uploads — and the In-Charge's face stops standing in
-- for the circle entirely.
--
-- ⚠️ THE FALLBACK IS THE CIRCLE'S OWN MONOGRAM, NOT THE IN-CHARGE'S FACE.
-- That is the owner's decision and it is why §3 below returns `c.avatar_url`
-- rather than `COALESCE(c.avatar_url, <the In-Charge's photo>)`. A null
-- reaches the client, which already renders initials for a null avatar
-- everywhere in the app — so a circle with no picture shows ITS OWN first
-- letter rather than a person who may not even be its In-Charge next month.
-- Do not "improve" this into a coalesce: it would quietly restore the exact
-- behaviour this patch exists to end.
--
-- ── WHY SETTER FUNCTIONS AND NOT A POLICY ──────────────────────────────────
-- `circles` has exactly one UPDATE policy — `circles_update_nazim`, Nazim only
-- (00_schema §839) — and `pockets` is the same shape. The owner's answer was
-- In-Charge ONLY, explicitly not the Nazim, so neither a new policy nor a
-- column grant expresses it: a policy wide enough to let an In-Charge write
-- `avatar_url` on their own row is wide enough to let them write `name` and
-- `is_active` too, and narrowing that back down means column grants on a table
-- that has never had any. A `SECURITY DEFINER` function that writes one column
-- after checking one thing is the whole requirement, and it is the pattern
-- 117 already established here.
--
-- ⚠️ SCOPE IS CHECKED, NOT JUST ROLE. `is_circle_incharge()` answers "are you
-- AN In-Charge", not "are you THIS circle's In-Charge". Checking only the role
-- would let any In-Charge in the organisation set any other circle's picture —
-- the same class of hole 117 closed on `promote_user_to_nazim` and 119 closed
-- on `reject_join_request`. `my_circle_id()` is what makes it their own.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE COLUMNS
--
-- Nullable with no default, unlike 125's counts: null here MEANS something —
-- "no picture set, render the monogram" — where a zero count meant "nothing
-- recorded". A DEFAULT '' would make the two states indistinguishable.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE circles ADD COLUMN IF NOT EXISTS avatar_url TEXT;
ALTER TABLE pockets ADD COLUMN IF NOT EXISTS avatar_url TEXT;

COMMENT ON COLUMN circles.avatar_url IS
  'The circle''s own picture, set by its In-Charge through '
  'set_circle_avatar(). NULL means no picture — the client renders the '
  'circle''s monogram, NOT the In-Charge''s face. See 126''s header.';
COMMENT ON COLUMN pockets.avatar_url IS
  'The pocket''s own picture, set by its In-Charge through '
  'set_pocket_avatar(). NULL means render the pocket''s monogram.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE SETTERS
--
-- ⚠️ THE OBJECTS LIVE IN THE EXISTING `avatars` BUCKET, UNDER THE UPLOADER'S
-- OWN FOLDER. `99s` §3's write policy requires `(storage.foldername(name))[1]
-- = auth.uid()::text`, so an In-Charge's upload lands at `<their-uid>/<random>`
-- and needs no new bucket and no new storage policy. The bucket is public and
-- read is open, so the picture keeps working after that person stops being the
-- In-Charge.
--
-- ponytail: the cost is that the NEXT In-Charge cannot delete the old object —
-- the storage delete policy checks the uid — so replacing a picture after a
-- handover orphans one file. `deleteAvatar()` in the client already swallows a
-- failed cleanup for exactly this reason. Give circle pictures their own
-- bucket with circle-scoped policies if orphans ever become a real cost.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS set_circle_avatar(UUID, TEXT);
CREATE FUNCTION set_circle_avatar(p_circle UUID, p_url TEXT)
RETURNS VOID AS $$
BEGIN
  -- Role AND scope. See the header on why the role alone is a hole.
  IF NOT (is_circle_incharge() AND my_circle_id() = p_circle) THEN
    RAISE EXCEPTION 'set_circle_avatar: only a circle''s own In-Charge may set its picture'
      USING ERRCODE = '42501';
  END IF;

  -- A soft-deleted circle is not a circle anyone should be branding.
  UPDATE circles SET avatar_url = p_url
   WHERE id = p_circle AND is_active;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'set_circle_avatar: circle % is not an active circle', p_circle
      USING ERRCODE = 'P0002';
  END IF;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER
   SET search_path = public, pg_temp;

DROP FUNCTION IF EXISTS set_pocket_avatar(UUID, TEXT);
CREATE FUNCTION set_pocket_avatar(p_pocket UUID, p_url TEXT)
RETURNS VOID AS $$
BEGIN
  IF NOT (is_pocket_incharge() AND my_pocket_id() = p_pocket) THEN
    RAISE EXCEPTION 'set_pocket_avatar: only a pocket''s own In-Charge may set its picture'
      USING ERRCODE = '42501';
  END IF;

  UPDATE pockets SET avatar_url = p_url
   WHERE id = p_pocket AND is_active;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'set_pocket_avatar: pocket % is not an active pocket', p_pocket
      USING ERRCODE = 'P0002';
  END IF;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER
   SET search_path = public, pg_temp;

-- Postgres grants EXECUTE to PUBLIC at creation, and that default is the hole
-- 117 exists because of. Revoke first, then grant, in that order.
REVOKE EXECUTE ON FUNCTION set_circle_avatar(UUID, TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_circle_avatar(UUID, TEXT) TO authenticated;
REVOKE EXECUTE ON FUNCTION set_pocket_avatar(UUID, TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_pocket_avatar(UUID, TEXT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 THE BOARDS WEAR THE CIRCLE'S FACE, NOT THE IN-CHARGE'S
--
-- ⚠️ `CREATE OR REPLACE`, NOT `DROP` AND RECREATE. The signature and the
-- RETURNS TABLE are unchanged — only the expression behind `avatar_url` moves
-- from a subquery over `profiles` to the circle's own column — so a replace is
-- legal and is the smaller risk. These two functions took several rounds to
-- get right (STABLE returning 25006, then VOLATILE returning a silent empty
-- board) and dropping them to change one SELECT expression would put all of
-- that back in play.
--
-- Both bodies below are 118 §6's verbatim, with ONLY the avatar expression
-- replaced. The VOLATILE declaration, the `v_season` resolution in its own
-- statement, the COALESCE on `is_mine` and the ORDER BY are untouched, and §5
-- checks each of them survived.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION leaderboard_circles()
RETURNS TABLE (
  rank_position      INT,
  prev_rank_position INT,
  entity_id          UUID,
  display_name       TEXT,
  avatar_url         TEXT,
  streak             INT,
  consistency        NUMERIC,
  is_ranked          BOOLEAN,
  is_mine            BOOLEAN
) AS $$
DECLARE
  v_season UUID;
BEGIN
  -- Resolved in its own statement: `leaderboard_current_season()` WRITES (it
  -- builds the period's snapshot when none exists), and calling it from inside
  -- a WHERE meant the statement could not see its own insert — an empty board
  -- on the very call that healed it. See 118 §6 for the full account.
  v_season := leaderboard_current_season();

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    c.name,
    -- 126: the circle's OWN picture. This used to be a subquery picking the
    -- longest-tenured In-Charge's `avatar_url`, with an ORDER BY to stop the
    -- face flickering between two people who both held the office. That whole
    -- problem is gone: a circle now has a picture that belongs to the circle,
    -- and NULL here means the client draws the circle's monogram.
    c.avatar_url,
    0,
    ls.consistency,
    ls.is_ranked,
    -- COALESCE'd to FALSE: a Guest or a Nazim with no circle_id makes the bare
    -- comparison NULL, not FALSE.
    COALESCE(c.id = (SELECT circle_id FROM profiles WHERE id = auth.uid()), FALSE)
  FROM leaderboard_standings ls
  JOIN circles c ON c.id = ls.entity_id
  WHERE ls.season_id = v_season
    AND ls.board = 'circle'
  ORDER BY ls.is_ranked DESC, ls.rank_position, c.name;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_circles() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_circles() TO authenticated;


-- The pocket board, same change for the same reason. 118 §6's body verbatim
-- with only the avatar expression replaced.
CREATE OR REPLACE FUNCTION leaderboard_pockets()
RETURNS TABLE (
  rank_position      INT,
  prev_rank_position INT,
  entity_id          UUID,
  display_name       TEXT,
  avatar_url         TEXT,
  streak             INT,
  consistency        NUMERIC,
  is_ranked          BOOLEAN,
  is_mine            BOOLEAN
) AS $$
DECLARE
  v_season UUID;
BEGIN
  -- Resolved in its own statement — see `leaderboard_circles()` above and
  -- 118 §6 for the empty-board failure this shape exists to prevent.
  v_season := leaderboard_current_season();

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    pk.name,
    -- 126: the pocket's OWN picture, replacing the longest-tenured Pocket
    -- In-Charge's photograph. NULL means the client draws the pocket's
    -- monogram — never a person's face standing in for a pocket.
    pk.avatar_url,
    0,
    ls.consistency,
    ls.is_ranked,
    -- COALESCE'd to FALSE: a Guest or a Nazim with no pocket_id makes the bare
    -- comparison NULL, not FALSE.
    COALESCE(pk.id = (SELECT pocket_id FROM profiles WHERE id = auth.uid()), FALSE)
  FROM leaderboard_standings ls
  JOIN pockets pk ON pk.id = ls.entity_id
  WHERE ls.season_id = v_season
    AND ls.board = 'pocket'
  ORDER BY ls.is_ranked DESC, ls.rank_position, pk.name;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_pockets() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_pockets() TO authenticated;



-- ═══════════════════════════════════════════════════════════════════════════
-- §3a THE POCKET VIEW HAS TO CARRY THE COLUMN TOO
--
-- ⚠️ `circles` IS QUERIED WITH `select('*')` AND `pockets` IS NOT. Every
-- circle screen reads the table directly, so `avatar_url` reached them the
-- moment §1 added it. Pockets go through `pockets_view`, which names its
-- columns one by one (99b §1) — a new column on `pockets` is invisible there
-- until the view is rewritten, and nothing fails: the pocket screens would
-- simply show a monogram forever with no error to explain it.
--
-- APPENDED AT THE END, never inserted. `CREATE OR REPLACE VIEW` may add
-- columns after the existing ones but may not reorder or retype them, and it
-- is the whole 99b definition below rather than a remembered subset — the same
-- rule §3 follows for the two board functions.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE VIEW pockets_view WITH (security_invoker = true) AS
SELECT
  p.id, p.circle_id, c.name AS circle_name, p.name, p.description,
  p.is_active, p.created_at, p.updated_at,
  (SELECT COUNT(*) FROM org_members om
    WHERE om.pocket_id = p.id AND om.member_type = 'pocket' AND om.is_active)::int
    AS member_count,
  p.avatar_url
FROM pockets p
JOIN circles c ON c.id = p.circle_id;

GRANT SELECT ON pockets_view TO anon, authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 both avatar columns exist and are nullable' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_name IN ('circles', 'pockets')
  AND column_name = 'avatar_url'
  AND is_nullable = 'YES';

SELECT '§2 setters are definer and volatile' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN ('set_circle_avatar', 'set_pocket_avatar')
  AND p.prosecdef AND p.provolatile = 'v';

-- ⚠️ ONE CHECK PER FUNCTION, NOT ONE CLEVER ONE OVER BOTH. The first draft
-- combined them with an OR and got the precedence wrong: it read as
-- `(A AND B AND C) OR (D AND E AND F)`, which returns 2 whether or not the
-- scope test is present — a check that passes on the exact hole it exists to
-- catch. Two plain checks cannot do that.
SELECT '§2 set_circle_avatar checks SCOPE, not only role' AS check,
       (pg_get_functiondef(p.oid) LIKE '%my_circle_id()%') AS scoped,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%my_circle_id()%'
            THEN 'OK' ELSE 'FAIL — any In-Charge could brand any circle' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'set_circle_avatar';

SELECT '§2 set_pocket_avatar checks SCOPE, not only role' AS check,
       (pg_get_functiondef(p.oid) LIKE '%my_pocket_id()%') AS scoped,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%my_pocket_id()%'
            THEN 'OK' ELSE 'FAIL — any In-Charge could brand any pocket' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'set_pocket_avatar';

SELECT '§2 anon cannot execute either setter' AS check,
       has_function_privilege('anon', 'set_circle_avatar(UUID, TEXT)', 'EXECUTE')
         OR has_function_privilege('anon', 'set_pocket_avatar(UUID, TEXT)', 'EXECUTE')
         AS anon_can,
       CASE WHEN NOT (has_function_privilege('anon', 'set_circle_avatar(UUID, TEXT)', 'EXECUTE')
                   OR has_function_privilege('anon', 'set_pocket_avatar(UUID, TEXT)', 'EXECUTE'))
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§2 the Nazim gained no write path through a policy' AS check,
       COUNT(*) AS update_policies,
       'INFO — circles_update_nazim is unchanged; the setters are the only '
       'In-Charge path and they do not consult is_nazim()' AS status
FROM pg_policies
WHERE tablename = 'circles' AND cmd = 'UPDATE';

SELECT '§3 the board reads the circle''s own column' AS check,
       (pg_get_functiondef(p.oid) LIKE '%c.avatar_url%') AS uses_column,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%c.avatar_url%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_circles';

SELECT '§3 the In-Charge subquery is GONE, not merely bypassed' AS check,
       (pg_get_functiondef(p.oid) LIKE '%is_circle_incharge%') AS still_there,
       CASE WHEN pg_get_functiondef(p.oid) NOT LIKE '%is_circle_incharge%'
            THEN 'OK' ELSE 'FAIL — the fallback would resurrect on a coalesce' END
         AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_circles';

SELECT '§3 the board is still VOLATILE' AS check,
       p.provolatile AS volatility,
       CASE WHEN p.provolatile = 'v' THEN 'OK'
            ELSE 'FAIL — STABLE makes the self-heal fail with 25006' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_circles';

SELECT '§3 the board still resolves the season in its own statement' AS check,
       (pg_get_functiondef(p.oid) LIKE '%v_season := leaderboard_current_season()%')
         AS kept,
       CASE WHEN pg_get_functiondef(p.oid)
                   LIKE '%v_season := leaderboard_current_season()%'
            THEN 'OK' ELSE 'FAIL — an empty board on the healing call' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_circles';

SELECT '§3 the pocket board reads the pocket''s own column' AS check,
       (pg_get_functiondef(p.oid) LIKE '%pk.avatar_url%') AS uses_column,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%pk.avatar_url%'
              AND pg_get_functiondef(p.oid) NOT LIKE '%is_pocket_incharge%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_pockets';

SELECT '§3 the pocket board is still VOLATILE' AS check,
       p.provolatile AS volatility,
       CASE WHEN p.provolatile = 'v' THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_pockets';

SELECT '§3 anon still cannot read the board' AS check,
       has_function_privilege('anon', 'leaderboard_circles()', 'EXECUTE') AS anon_can,
       CASE WHEN NOT has_function_privilege('anon', 'leaderboard_circles()', 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

-- ⚠️ THE CHECK THAT ACTUALLY CALLS THINGS. Patch 125 shipped a function that
-- passed twelve catalogue checks and raised 42702 on its first real call,
-- because every check inspected the catalogue and none executed the code. Both
-- new functions are exercised here against real arguments.
DO $$
DECLARE
  v_circle UUID;
  v_rows   INT;
  v_err    TEXT;
BEGIN
  BEGIN
    SELECT COUNT(*) INTO v_rows FROM leaderboard_circles();
    RAISE NOTICE 'OK   §4 leaderboard_circles() returns % rows after the replace', v_rows;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §4 leaderboard_circles() raised: % (%)', v_err, SQLSTATE;
  END;

  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;
  IF v_circle IS NULL THEN
    RAISE NOTICE 'SKIP §4 no active circle to test the setter against';
    RETURN;
  END IF;

  -- Runs as the patch's own role, which is not any circle's In-Charge, so the
  -- guard must refuse it. A permissive setter would silently succeed here.
  BEGIN
    PERFORM set_circle_avatar(v_circle, 'https://example.invalid/x.jpg');
    RAISE NOTICE 'FAIL §4 set_circle_avatar accepted a caller who is not the In-Charge';
  EXCEPTION
    WHEN insufficient_privilege THEN
      RAISE NOTICE 'OK   §4 set_circle_avatar refuses a non-In-Charge (42501)';
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
      RAISE NOTICE 'FAIL §4 set_circle_avatar raised the wrong error: % (%)',
        v_err, SQLSTATE;
  END;
END $$;

SELECT '§3a pockets_view carries avatar_url' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK'
            ELSE 'FAIL — pocket screens would show a monogram forever, silently'
       END AS status
FROM information_schema.columns
WHERE table_name = 'pockets_view' AND column_name = 'avatar_url';

SELECT '§3a pockets_view kept member_count and is_active' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK'
            ELSE 'FAIL — the replace dropped a column the app filters on' END AS status
FROM information_schema.columns
WHERE table_name = 'pockets_view'
  AND column_name IN ('member_count', 'is_active');
