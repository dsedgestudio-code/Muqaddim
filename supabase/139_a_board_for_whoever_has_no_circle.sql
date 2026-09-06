-- ═══════════════════════════════════════════════════════════════════════════
-- 139 · A BOARD FOR WHOEVER HAS NO CIRCLE
--
-- Run AFTER 138. IDEMPOTENT. Rewrites `leaderboard_members()` so that a caller
-- with no circle sees the ORGANISATION ranked instead of nothing at all.
-- Nothing else changes: a caller who IS in a circle sees exactly the rows they
-- saw before, in the same order.
--
-- ── ⚠️ THE BUG, WHICH IS bugv2.md SQL-04 AND WHICH THE OWNER HIT ───────────
-- The function ended with:
--
--     WHERE p.circle_id = (SELECT circle_id FROM me)
--       AND p.circle_id IS NOT NULL
--
-- `profiles.circle_id` is NULL for the Nazim, for Finance, for the Library
-- Roufka, for a Bazm In-Charge and for a pocket-only member. For every one of
-- them the predicate is `p.circle_id = NULL`, which is not false — it is NULL,
-- so no row qualifies and the board comes back empty.
--
-- Members is also the tab that opens by default. So the single most senior
-- account in the organisation opened the leaderboard onto a blank board and a
-- card apologising that they are not part of a circle.
--
-- ── WHY "THE WHOLE ORGANISATION" IS THE RIGHT ANSWER ───────────────────────
-- The Nazim's interest is not "my circle", which they do not have — it is who
-- is leading across everything they are responsible for. Same for Finance and
-- the Library Roufka. And a pocket-only member has colleagues too; they were
-- simply never in the one container this function knew how to read.
--
-- ⚠️ KEYED ON HAVING NO CIRCLE, NOT ON BEING THE NAZIM. Five roles reach this
-- dead end and only one of them is the Nazim. A role test would have fixed the
-- account that complained and left the other four exactly as broken — which is
-- the same mistake patch 138 removed from `tasks_select`.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE BOARD
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS leaderboard_members();
CREATE FUNCTION leaderboard_members()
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
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid())
  SELECT
    RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int,
    NULL::int,
    p.id,
    p.full_name,
    p.avatar_url,
    COALESCE(e.streak, 0)::int,
    0::numeric,
    TRUE,
    p.id = auth.uid()
  FROM profiles p
  LEFT JOIN member_engagement e
         ON e.entity_type = 'profile' AND e.entity_id = p.id
  WHERE p.is_active
    -- ⚠️ A GUEST IS NOT A COMPETITOR. "Signed up, no circle wanted, never
    -- asked for one" (router.dart). They had no circle before, so the old
    -- predicate excluded them for free; the org-wide branch has to say it.
    AND p.role <> 'guest'
    AND CASE
          -- In a circle: your circle, exactly as before.
          WHEN (SELECT circle_id FROM me) IS NOT NULL
            THEN p.circle_id = (SELECT circle_id FROM me)
          -- No circle: everyone.
          ELSE TRUE
        END
  ORDER BY COALESCE(e.streak, 0) DESC, p.full_name
  -- ⚠️ A CEILING, ON PURPOSE. PostgREST truncates a result set at 1000 rows
  -- and says nothing, so an organisation that grew past it would quietly show
  -- a board that is wrong rather than one that is short. Nobody reads past a
  -- hundred names on a leaderboard, and RANK() is computed before LIMIT, so
  -- the numbers on the rows that do show are the real ones.
  LIMIT 100;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_members() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_members() TO authenticated;

COMMENT ON FUNCTION leaderboard_members() IS
  'People ranked on current streak. Scoped to the caller''s own circle, or to '
  'the whole organisation when the caller has no circle (Nazim, Finance, '
  'Library, Bazm In-Charge, pocket-only member). Live, not sealed: only the '
  'circle and pocket boards are snapshot-backed.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
--
-- ⚠️ CALLED AS A REAL USER, NOT AS THE OWNER. `auth.uid()` reads the request
-- JWT claim, which is empty on a direct connection — so a check that just
-- calls the function proves nothing about either branch. Each case below sets
-- the claim to an actual profile id first.
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_nazim    UUID;
  v_member   UUID;
  v_circle   UUID;
  v_n_rows   INT;
  v_m_rows   INT;
  v_expected INT;
  v_top      TEXT;
BEGIN
  SELECT id INTO v_nazim FROM profiles
   WHERE role = 'nazim' AND is_active AND circle_id IS NULL LIMIT 1;
  SELECT id, circle_id INTO v_member, v_circle FROM profiles
   WHERE is_active AND circle_id IS NOT NULL LIMIT 1;

  IF v_nazim IS NULL OR v_member IS NULL THEN
    RAISE NOTICE 'SKIP §2 need one circle-less and one circled active profile';
    RETURN;
  END IF;

  -- ── The account that could not see anything ──────────────────────────────
  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_nazim)::text, TRUE);
  SELECT COUNT(*) INTO v_n_rows FROM leaderboard_members();
  SELECT display_name INTO v_top FROM leaderboard_members()
   ORDER BY rank_position LIMIT 1;

  IF v_n_rows > 0 THEN
    RAISE NOTICE 'OK   §2 the Nazim sees % people, led by %', v_n_rows, v_top;
  ELSE
    RAISE NOTICE 'FAIL §2 the Nazim still sees an empty board';
  END IF;

  -- It must be the ORGANISATION, not some circle that happened to match.
  SELECT COUNT(*) INTO v_expected FROM profiles
   WHERE is_active AND role <> 'guest';
  IF v_n_rows = LEAST(v_expected, 100) THEN
    RAISE NOTICE 'OK   §2 that is every active non-guest profile (%)', v_expected;
  ELSE
    RAISE NOTICE 'FAIL §2 expected % rows org-wide, got %',
                 LEAST(v_expected, 100), v_n_rows;
  END IF;

  -- ── And the circled caller must be UNCHANGED ─────────────────────────────
  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_member)::text, TRUE);
  SELECT COUNT(*) INTO v_m_rows FROM leaderboard_members();
  SELECT COUNT(*) INTO v_expected FROM profiles
   WHERE is_active AND role <> 'guest' AND circle_id = v_circle;

  IF v_m_rows = v_expected THEN
    RAISE NOTICE 'OK   §2 a circled member still sees only their circle (%)',
                 v_m_rows;
  ELSE
    RAISE NOTICE 'FAIL §2 circled member sees % rows, their circle holds %',
                 v_m_rows, v_expected;
  END IF;

  -- ⚠️ THE REGRESSION THAT WOULD MATTER MOST: the circle branch quietly
  -- widening to the whole organisation would leak every member's streak to
  -- every member, and would still look like a working board.
  IF v_m_rows < v_n_rows THEN
    RAISE NOTICE 'OK   §2 the circle board is narrower than the org board';
  ELSE
    RAISE NOTICE 'FAIL §2 the circle branch is no longer narrowing anything';
  END IF;

  PERFORM set_config('request.jwt.claims', '', TRUE);
END
$verify$;

SELECT '§1 still STABLE, DEFINER, and closed to anon' AS check,
       CASE WHEN provolatile = 's' AND prosecdef
             AND NOT has_function_privilege('anon', oid, 'EXECUTE')
             AND has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'leaderboard_members';
