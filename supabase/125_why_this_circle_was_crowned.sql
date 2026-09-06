-- ═══════════════════════════════════════════════════════════════════════════
-- 125 · WHY THIS CIRCLE WAS CROWNED
--
-- Run AFTER 124. IDEMPOTENT. Adds three columns to `leaderboard_standings`,
-- teaches `leaderboard_build_snapshot()` to write them, and adds one read-only
-- function (`leaderboard_standing_detail`). No column dropped, no row deleted,
-- no earlier patch edited.
--
-- ── WHAT THIS IS FOR ───────────────────────────────────────────────────────
-- The podium says a circle came first. It has never said why. Tapping first
-- place now opens a breakdown — programmes held, attendances recorded, active
-- members, consistency — and at the reveal ceremony that same breakdown is
-- what the crowning shows.
--
-- ── WHY THE NUMBERS ARE STORED, NOT COMPUTED ON READ ───────────────────────
-- `leaderboard_circle_scores(p_year)` is LIVE and YEAR-scoped. A board is a
-- SEALED snapshot of one ten-day period. Reading the live figures to explain a
-- sealed rank would show a reader numbers that have moved since the rank was
-- fixed — and after the annual reset it would show numbers from a different
-- year entirely. Worse, the two would disagree in exactly the situation the
-- feature exists for: "why did they win" answered with figures that are not
-- the ones they won on.
--
-- So the breakdown is written INTO the snapshot, in the same INSERT that fixes
-- the rank, from the same `leaderboard_circle_scores` / `_pocket_scores` row
-- that produced the score. The rank and its explanation can never drift apart
-- because they are one write.
--
-- ── ⚠️ THE SCORE ITSELF IS STILL NOT STORED AND STILL NOT RETURNED ─────────
-- Rule 21. `programs_held`, `attendances` and `active_members` are activity
-- COUNTS — the same class of figure as `consistency`, which this table has
-- stored since 118 and every board has returned since. The composite
-- `leaderboard_score` remains unrepresentable: it is absent from this table,
-- absent from `leaderboard_standing_detail`'s RETURNS TABLE, and
-- `leaderboard_circle_scores` stays REVOKEd from every client role. Do not add
-- a score column here "for completeness".
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE COLUMNS
--
-- DEFAULT 0 and NOT NULL: every pre-125 row gets a real value rather than a
-- null the Dart would have to special-case. §3 backfills them with something
-- truer than zero.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE leaderboard_standings
  ADD COLUMN IF NOT EXISTS programs_held  INT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS attendances    INT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS active_members INT NOT NULL DEFAULT 0;

COMMENT ON COLUMN leaderboard_standings.programs_held IS
  'Programmes this entity held in the scoring year, as at the snapshot. '
  'An activity count, not a score — see 125''s header on rule 21.';
COMMENT ON COLUMN leaderboard_standings.attendances IS
  'Attendance records against those programmes, as at the snapshot.';
COMMENT ON COLUMN leaderboard_standings.active_members IS
  'Members still on the roster at the snapshot — the same headcount the '
  'three-member ranking floor is judged on, NOT the pro-rata '
  '`effective_members` the score divides by.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE BUILDER WRITES THEM
--
-- ⚠️ REPLACED WHOLE, FROM THE DEPLOYED BODY OF 123, NOT RECONSTRUCTED FROM
-- MEMORY. Every line below except the two INSERT column lists and the three
-- new SELECT expressions is 123's function verbatim — the season race, the
-- `v_prev` ordering, the achievement call, the `SET TimeZone` — because this
-- project has already shipped one CREATE OR REPLACE that silently dropped a
-- guard the author had not noticed was there.
--
-- `active_members` is computed here rather than added to
-- `leaderboard_circle_scores`' RETURNS TABLE: changing that function's
-- signature means DROP and recreate, and it is called from four other places
-- that would all have to be re-verified for a column only this snapshot wants.
-- The definitions below are the same populations those functions' own
-- `eff.headcount` uses — active profiles for a circle, active pocket
-- org_members for a pocket. If either changes there, change it here.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION leaderboard_build_snapshot()
RETURNS UUID AS $$
DECLARE
  v_year   INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index  INT  := leaderboard_period_index(CURRENT_DATE);
  v_season UUID;
  v_prev   UUID;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  -- The season immediately before this one, for prev_rank_position. Ordering
  -- by (year, period_index) rather than closed_at: a backfilled season would
  -- have a closed_at later than the period it represents.
  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  INSERT INTO leaderboard_seasons (year, period_index, opens_on)
  VALUES (v_year, v_index, leaderboard_period_start(v_year, v_index))
  ON CONFLICT (year, period_index) DO NOTHING
  RETURNING id INTO v_season;

  -- Lost the race to a concurrent reader; theirs is as good as ours.
  IF v_season IS NULL THEN
    SELECT id INTO v_season FROM leaderboard_seasons
     WHERE year = v_year AND period_index = v_index;
    RETURN v_season;
  END IF;

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members)
  SELECT
    v_season, 'circle', NULL, s.circle_id,
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'circle'
        AND ls.entity_id = s.circle_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM profiles pr
      WHERE pr.circle_id = s.circle_id AND pr.is_active)
  FROM leaderboard_circle_scores(v_year) s;

  -- 121: this INSERT is the moment a period's circle standings are fixed for
  -- the next ten days — the closest thing this schema has to "a season
  -- closing" — so it is also the moment circle_top3/circle_first are decided.
  PERFORM award_circle_leaderboard_achievements(v_season);

  -- 123: the pocket board, same shape as the circle INSERT above it — same
  -- RANK() OVER (ORDER BY is_ranked DESC, score DESC), same
  -- prev_rank_position lookup against the previous season, same
  -- scope_id = NULL. No pocket-achievement award call is added here: none
  -- exists yet, and inventing one is out of scope for this file.
  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members)
  SELECT
    v_season, 'pocket', NULL, s.pocket_id,
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'pocket'
        AND ls.entity_id = s.pocket_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM org_members om
      WHERE om.pocket_id = s.pocket_id
        AND om.member_type = 'pocket' AND om.is_active)
  FROM leaderboard_pocket_scores(v_year) s;

  RETURN v_season;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

-- Grants unchanged by CREATE OR REPLACE — 118 already REVOKEd this from every
-- client role, and nothing here reopens it.


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 BACKFILL
--
-- ⚠️ THIS WRITES TODAY'S FIGURES ONTO SNAPSHOTS TAKEN BEFORE TODAY, AND THAT
-- IS A KNOWN APPROXIMATION, NOT A BUG THE NEXT READER SHOULD "FIX".
--
-- The figures a past period was sealed on cannot be recovered: the scoring
-- functions are year-scoped and live, so there is no way to ask them what a
-- circle looked like eleven days ago. The choice is between leaving pre-125
-- rows at zero — which would tell a reader a circle held no programmes, which
-- is false and looks broken — and writing the current year-to-date figures,
-- which are the same measures, drifted forward. The second is closer to true.
--
-- Restricted to the CURRENT year for exactly that reason: after an annual
-- reset the live figures belong to a different season entirely, and stamping
-- them onto last year's standings would not be drift, it would be fiction.
-- Older seasons keep their zeros, and the client shows no breakdown for them.
--
-- Every snapshot built from now on records its own figures at the moment it
-- seals, so this block is a one-off for rows that predate the columns.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE leaderboard_standings ls
   SET programs_held  = s.programs_held,
       attendances    = s.attendances,
       active_members = (SELECT COUNT(*)::int FROM profiles pr
                          WHERE pr.circle_id = s.circle_id AND pr.is_active)
  FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int) s,
       leaderboard_seasons se
 WHERE ls.board = 'circle'
   AND ls.entity_id = s.circle_id
   AND ls.season_id = se.id
   AND se.year = EXTRACT(YEAR FROM CURRENT_DATE)::int
   AND ls.programs_held = 0
   AND ls.attendances = 0;

UPDATE leaderboard_standings ls
   SET programs_held  = s.programs_held,
       attendances    = s.attendances,
       active_members = (SELECT COUNT(*)::int FROM org_members om
                          WHERE om.pocket_id = s.pocket_id
                            AND om.member_type = 'pocket' AND om.is_active)
  FROM leaderboard_pocket_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int) s,
       leaderboard_seasons se
 WHERE ls.board = 'pocket'
   AND ls.entity_id = s.pocket_id
   AND ls.season_id = se.id
   AND se.year = EXTRACT(YEAR FROM CURRENT_DATE)::int
   AND ls.programs_held = 0
   AND ls.attendances = 0;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 THE READ
--
-- One row: the breakdown behind one entity's place on the board currently on
-- screen.
--
-- ⚠️ STABLE, NOT VOLATILE, AND THAT IS SAFE HERE ONLY BECAUSE THIS DOES NOT
-- HEAL. `leaderboard_circles()` is VOLATILE because it calls
-- `leaderboard_current_season()`, which INSERTs a snapshot when the period has
-- none — and PostgREST wraps a STABLE function in `SET TRANSACTION READ ONLY`
-- even for POST, so that INSERT would fail with 25006. This function resolves
-- the latest season by a plain SELECT and writes nothing, so it can stay
-- STABLE. It is only ever called for an entity the caller already saw on a
-- board, which means the board's own call has already healed the season.
-- If this ever needs to heal, it must become VOLATILE in the same edit.
--
-- SECURITY DEFINER for the same reason the boards are: `leaderboard_standings`
-- is readable by every signed-in user, but `profiles` and `org_members` are
-- not, and the headcount already stored on the row means this function does
-- not have to touch either. Definer is kept for consistency with the boards
-- and so a future RLS tightening on `leaderboard_standings` does not silently
-- empty this.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS leaderboard_standing_detail(TEXT, UUID);
CREATE FUNCTION leaderboard_standing_detail(p_board TEXT, p_entity UUID)
RETURNS TABLE (
  rank_position  INT,
  programs_held  INT,
  attendances    INT,
  active_members INT,
  consistency    NUMERIC,
  is_ranked      BOOLEAN,
  season_year    INT,
  period_index   INT
) AS $$
DECLARE
  v_season UUID;
BEGIN
  -- The member board is live, not sealed — it has no snapshot row to explain,
  -- and a member has no programmes of their own to count. Rejected loudly
  -- rather than returning an empty set, which a caller would read as "this
  -- circle has no data" instead of "you asked the wrong question".
  IF p_board NOT IN ('circle', 'pocket') THEN
    RAISE EXCEPTION 'leaderboard_standing_detail: board must be circle or pocket, got %', p_board
      USING ERRCODE = '22023';
  END IF;

  -- Resolved in its own statement — the same rule `leaderboard_circles()`
  -- documents at length. Ordering by (year, period_index), not closed_at: a
  -- backfilled season carries a closed_at later than the period it represents.
  --
  -- ⚠️ EVERY COLUMN HERE IS ALIAS-QUALIFIED, AND IT HAS TO BE. This
  -- function's RETURNS TABLE declares OUT parameters named `period_index` and
  -- `rank_position`, and inside a plpgsql body those shadow any column of the
  -- same name: the unqualified `ORDER BY year, period_index` this shipped with
  -- failed at runtime with 42702, "column reference period_index is
  -- ambiguous". Nothing in §5 caught it because no check CALLED the function —
  -- see the last check in this file, which now does.
  SELECT se.id INTO v_season FROM leaderboard_seasons se
   ORDER BY se.year DESC, se.period_index DESC LIMIT 1;

  IF v_season IS NULL THEN RETURN; END IF;

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.programs_held,
    ls.attendances,
    ls.active_members,
    ls.consistency,
    ls.is_ranked,
    se.year,
    se.period_index
  FROM leaderboard_standings ls
  JOIN leaderboard_seasons se ON se.id = ls.season_id
  WHERE ls.season_id = v_season
    AND ls.board = p_board
    AND ls.entity_id = p_entity;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

-- Postgres grants EXECUTE to PUBLIC at creation. Revoked before the grant, in
-- that order, because the default is the hole — 117 exists because a promote
-- function shipped callable by `anon`.
REVOKE EXECUTE ON FUNCTION leaderboard_standing_detail(TEXT, UUID)
  FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_standing_detail(TEXT, UUID)
  TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 three columns exist, NOT NULL, defaulted' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_name = 'leaderboard_standings'
  AND column_name IN ('programs_held', 'attendances', 'active_members')
  AND is_nullable = 'NO'
  AND column_default IS NOT NULL;

SELECT '§1 no score column was added' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL — rule 21' END AS status
FROM information_schema.columns
WHERE table_name = 'leaderboard_standings' AND column_name = 'score';

SELECT '§2 builder writes the three columns' AS check,
       (pg_get_functiondef(p.oid) LIKE '%programs_held, attendances, active_members%')
         AS writes_them,
       CASE WHEN pg_get_functiondef(p.oid)
                   LIKE '%programs_held, attendances, active_members%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_build_snapshot';

SELECT '§2 builder kept its TimeZone pin' AS check,
       p.proconfig AS config,
       CASE WHEN 'TimeZone=UTC' = ANY(p.proconfig) THEN 'OK'
            ELSE 'FAIL — the replace dropped the pin' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_build_snapshot';

SELECT '§2 builder kept the achievement award call' AS check,
       (pg_get_functiondef(p.oid) LIKE '%award_circle_leaderboard_achievements%')
         AS kept,
       CASE WHEN pg_get_functiondef(p.oid)
                   LIKE '%award_circle_leaderboard_achievements%'
            THEN 'OK' ELSE 'FAIL — the replace dropped it' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_build_snapshot';

SELECT '§3 current-year circle standings have a breakdown' AS check,
       COUNT(*) FILTER (WHERE ls.programs_held = 0 AND ls.attendances = 0)
         AS still_blank,
       COUNT(*) AS total,
       'INFO — blank is correct for a circle that genuinely held nothing'
         AS status
FROM leaderboard_standings ls
JOIN leaderboard_seasons se ON se.id = ls.season_id
WHERE ls.board = 'circle' AND se.year = EXTRACT(YEAR FROM CURRENT_DATE)::int;

SELECT '§3 no backfilled count exceeds its live figure' AS check,
       COUNT(*) AS impossible_rows,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — a snapshot claims more than the year holds' END AS status
FROM leaderboard_standings ls
JOIN leaderboard_seasons se ON se.id = ls.season_id
JOIN leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int) s
  ON s.circle_id = ls.entity_id
WHERE ls.board = 'circle'
  AND se.year = EXTRACT(YEAR FROM CURRENT_DATE)::int
  AND (ls.programs_held > s.programs_held OR ls.attendances > s.attendances);

SELECT '§4 detail function is STABLE and definer' AS check,
       p.provolatile AS volatility,
       p.prosecdef   AS definer,
       CASE WHEN p.provolatile = 's' AND p.prosecdef
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_standing_detail';

SELECT '§4 detail returns no score column' AS check,
       (pg_get_function_result(p.oid) LIKE '%score%') AS leaks_score,
       CASE WHEN pg_get_function_result(p.oid) NOT LIKE '%score%'
            THEN 'OK' ELSE 'FAIL — rule 21' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'leaderboard_standing_detail';

SELECT '§4 anon cannot execute detail' AS check,
       has_function_privilege('anon',
         'leaderboard_standing_detail(TEXT, UUID)', 'EXECUTE') AS anon_can,
       CASE WHEN NOT has_function_privilege('anon',
              'leaderboard_standing_detail(TEXT, UUID)', 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§4 authenticated can execute detail' AS check,
       has_function_privilege('authenticated',
         'leaderboard_standing_detail(TEXT, UUID)', 'EXECUTE') AS auth_can,
       CASE WHEN has_function_privilege('authenticated',
              'leaderboard_standing_detail(TEXT, UUID)', 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§4 client roles still cannot reach the raw scores' AS check,
       has_function_privilege('authenticated',
         'leaderboard_circle_scores(INT)', 'EXECUTE') AS auth_can,
       CASE WHEN NOT has_function_privilege('authenticated',
              'leaderboard_circle_scores(INT)', 'EXECUTE')
            THEN 'OK' ELSE 'FAIL — rule 21' END AS status;

DO $$
DECLARE v_ok BOOLEAN := FALSE;
BEGIN
  -- Caught, not left to abort the script: an uncaught RAISE here would stop
  -- the patch mid-file, and every check above it would have run for nothing.
  BEGIN
    PERFORM * FROM leaderboard_standing_detail(
      'member', '00000000-0000-0000-0000-000000000000'::uuid);
  EXCEPTION WHEN invalid_parameter_value THEN
    v_ok := TRUE;
  END;
  RAISE NOTICE '%', CASE WHEN v_ok
    THEN 'OK   §4 a bad board argument raises 22023 rather than returning empty'
    ELSE 'FAIL §4 leaderboard_standing_detail accepted board = member' END;
END $$;

-- ⚠️ THE CHECK THAT WOULD HAVE CAUGHT THE 42702.
--
-- Every check above this one inspects the catalogue — signature, volatility,
-- grants, what the body's text contains. All twelve passed on a version of
-- this function that raised "column reference period_index is ambiguous" the
-- first time anyone called it, because an OUT parameter shadowed a column in
-- the season lookup. A function that cannot be executed still has a correct
-- `provolatile` and a correct `pg_get_function_result`.
--
-- So the last check calls it, for real, against whatever circle currently
-- tops the board. It asserts nothing about the numbers — those change every
-- period — only that the call returns a row rather than an error.
DO $$
DECLARE
  v_entity UUID;
  v_rows   INT;
  v_err    TEXT;
BEGIN
  SELECT ls.entity_id INTO v_entity
    FROM leaderboard_standings ls
    JOIN leaderboard_seasons se ON se.id = ls.season_id
   WHERE ls.board = 'circle'
   ORDER BY se.year DESC, se.period_index DESC, ls.rank_position
   LIMIT 1;

  IF v_entity IS NULL THEN
    RAISE NOTICE 'SKIP §5 no circle standing exists to call the detail with';
    RETURN;
  END IF;

  BEGIN
    SELECT COUNT(*) INTO v_rows
      FROM leaderboard_standing_detail('circle', v_entity);
    RAISE NOTICE '%', CASE WHEN v_rows = 1
      THEN 'OK   §5 leaderboard_standing_detail returns one row when called'
      ELSE 'FAIL §5 detail returned ' || v_rows || ' rows for the top circle' END;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §5 detail raised on a real call: % (%)', v_err, SQLSTATE;
  END;
END $$;
