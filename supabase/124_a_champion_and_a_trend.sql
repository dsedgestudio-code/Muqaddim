-- ═══════════════════════════════════════════════════════════════════════════
-- 124 — A CHAMPION AND A TREND
--
-- Run AFTER 123. IDEMPOTENT. Seeds one `ceremonial_titles` row, adds two new
-- functions (`confer_circle_champion_title`, `leaderboard_bazm_trend`), and
-- extends `leaderboard_build_snapshot()` to call the first of them at a year
-- boundary. No column added, no row deleted, no earlier patch edited.
--
-- Design: docs/superpowers/specs/2026-09-03-leaderboards-design.md, D-5 & D-6.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE CHAMPION TITLE — D-5 / O-2
--
-- `member_title_assignments.entity_type` is `CHECK (entity_type IN
-- ('profile','org_member'))` — a title cannot point at a circle. The owner's
-- ruling (O-2) is to confer it on the winning circle's In-Charge PROFILE, and
-- accept that the title travels with the person if they later move circles.
-- No schema change; `ceremonial_titles` / `member_title_assignments` and
-- `titles_provider.dart` are reused exactly as they already work for
-- Nazim-assigned titles.
--
-- Style follows the one title already seeded live ('Rawabit' — "Pre-defined
-- ceremonial title — display only, no system effect"), except this one DOES
-- have a system effect: it is conferred automatically, not by a Nazim's tap.
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO ceremonial_titles (name, description, is_custom, created_by)
VALUES ('Circle Champion',
        'Conferred automatically on the In-Charge of the circle that finished first when a year closed.',
        FALSE, NULL)
-- Idempotent on the unique `name`, and deliberately DO NOTHING rather than DO
-- UPDATE: unlike `achievements`, this table is Nazim-editable in the app
-- (titles_provider.dart), so a re-run of this file must not clobber a
-- description the Nazim has since changed by hand.
ON CONFLICT (name) DO NOTHING;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  WHEN IT FIRES — chosen hook: a NEW year's first snapshot build
--
-- Two candidate hooks were weighed.
--
-- REJECTED: hooking `acknowledge_yearly_rudad()`. That function acknowledges
-- ONE report (`p_report_id`) at a time, and `rudad_reports` is per-submitter
-- (`circle_id`/`pocket_id` on the row) — there is no single event that closes
-- "the org's year" all at once, only many small ones scattered across every
-- circle and pocket's own yearly filing. Wiring the conferral there means
-- either firing it once per acknowledged report (fires N times, or on
-- whichever report happens to be acknowledged first, while other circles'
-- data for that year may still be incomplete) or building new machinery to
-- detect "every circle has now been acknowledged" — which does not exist and
-- may never become true if even one In-Charge never files. FAILURE MODE: the
-- champion is never crowned for a year where the Nazim does not personally
-- acknowledge every last yearly report, which given this schema's own
-- observed data (2 profiles, 1 circle, nothing filed yet) is the likely case
-- for a long time, not an edge case.
--
-- CHOSEN: `leaderboard_build_snapshot()` confers the previous year's champion
-- the first time it builds a season whose year is greater than the year of
-- the most recently existing season (`v_prev`). That crossing is definitional
-- proof the previous year is over — no season for it will ever be built
-- again, because the builder only ever builds today's period — and it needs
-- no separate human action to happen. This is the same self-healing shape §5
-- of 118 already uses for the snapshot itself: the read path builds what it
-- needs the first time it is asked, cron or no cron. FAILURE MODE: if nobody
-- opens the app and cron is absent for the entire following year, the
-- conferral is delayed until the first read after that — identical to how a
-- missed snapshot is delayed today, and by the same argument 118 already
-- accepted as an acceptable failure mode, not a new one.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE CONFERRAL FUNCTION
--
-- Internal only — called from `leaderboard_build_snapshot()`, never a client
-- RPC. Same shape as 121's `award_circle_leaderboard_achievements()`: REVOKE
-- with no matching GRANT.
--
-- ⚠️ assigned_by IS NOT NULL. Same problem 117 solved for `audit_log.actor_id`
-- when promoting a Nazim from the SQL editor with no `auth.uid()` available:
-- "the only honest actor available is the person being promoted." Here there
-- is no human actor either — the trigger is a snapshot build, which may run
-- under pg_cron (`postgres`) or under a client's own board read
-- (`authenticated`, but still no meaningful "assigner"). Following the same
-- precedent: the champion is recorded as their own assigner. `details` on the
-- audit row says plainly this had no human actor, so nobody later reads it as
-- something that happened by a Nazim's tap.
--
-- EDGE CASES:
--   · a year with no seasons at all       → v_season stays NULL, RETURN.
--   · a tie for first (RANK() = 1 twice)  → both circles' winners CTE rows
--     are kept; every tied circle's In-Charge is conferred. Nothing in the
--     spec says a tie must be broken, and the UNIQUE constraint does not
--     stop two different people from holding the same title, so "both of you
--     won" is taken at face value rather than inventing a tiebreaker.
--   · a winning circle with no In-Charge  → the LATERAL join to `profiles`
--     produces no row for that circle, which the CTE simply omits — no crash,
--     no title conferred for that circle, the other winner (if a tie) is
--     unaffected.
--   · called twice for the same year      → UNIQUE (title_id, entity_type,
--     entity_id) makes the second INSERT's ON CONFLICT DO NOTHING, and
--     RETURNING sees no row, so no duplicate audit_log entry either. Two
--     DIFFERENT years producing two different winners is not a duplicate —
--     it is two people legitimately holding the title, which is exactly O-2's
--     accepted consequence.
--   · two profiles both hold
--     `is_circle_incharge` for the same circle → same non-determinism 118 §6
--     already guards for the avatar pick: ORDER BY created_at, id LIMIT 1,
--     the longer-tenured In-Charge wins, so which profile gets crowned does
--     not flicker between runs.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION confer_circle_champion_title(p_year INT)
RETURNS VOID AS $$
DECLARE
  v_season   UUID;
  v_title_id UUID;
BEGIN
  SELECT id INTO v_title_id FROM ceremonial_titles WHERE name = 'Circle Champion';
  IF v_title_id IS NULL THEN RETURN; END IF; -- seeded by §1 of this same file; guarded anyway

  -- The LAST season of p_year on the circle board, by period_index — not
  -- closed_at, same ordering 118/123 already use for `v_prev`, since a
  -- backfilled season's closed_at need not match the period it represents.
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = p_year
   ORDER BY period_index DESC LIMIT 1;

  IF v_season IS NULL THEN RETURN; END IF; -- a year with no seasons: nothing to crown

  WITH winners AS (
    SELECT ic.id AS profile_id
    FROM leaderboard_standings ls
    JOIN circles c ON c.id = ls.entity_id
    JOIN LATERAL (
      SELECT p.id FROM profiles p
       WHERE p.circle_id = c.id AND p.is_circle_incharge
       ORDER BY p.created_at, p.id LIMIT 1
    ) ic ON TRUE
    WHERE ls.season_id = v_season
      AND ls.board = 'circle'
      AND ls.is_ranked
      AND ls.rank_position = 1
  ),
  conferred AS (
    INSERT INTO member_title_assignments (title_id, entity_type, entity_id, assigned_by)
    SELECT v_title_id, 'profile', w.profile_id, w.profile_id
    FROM winners w
    ON CONFLICT (title_id, entity_type, entity_id) DO NOTHING
    RETURNING id, entity_id
  )
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  SELECT c.entity_id, COALESCE(p.full_name, 'unknown'), 'champion_title_conferred',
         'member_title_assignments', c.id,
         jsonb_build_object(
           'title',   'Circle Champion',
           'year',    p_year,
           'profile', c.entity_id,
           'method',  'confer_circle_champion_title() — automatic, no human actor; ' ||
                      'assigned_by is the champion themselves, same precedent as ' ||
                      'promote_user_to_nazim() in 117')
    FROM conferred c
    JOIN profiles p ON p.id = c.entity_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION confer_circle_champion_title(INT)
  FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  THE SNAPSHOT BUILDER CONFERS THE CHAMPION AT A YEAR BOUNDARY
--
-- ⚠️ SECURITY DEFINER, ALREADY WRITES REAL PRODUCTION ROWS. Deployed body read
-- live via `pg_get_functiondef` immediately before writing this section (the
-- patch-107 incident, and this project's own repeat of it, twice, are exactly
-- what that discipline guards against). Reproduced verbatim below with
-- exactly one new DECLARE, one new SELECT and one new IF block inserted —
-- nothing else touched.
--
-- Preserved, unchanged, confirmed against the live definition:
--   · the early return (`IF FOUND THEN RETURN v_season; END IF`)
--   · `v_prev` resolution ordered by (year, period_index), not closed_at
--   · the `ON CONFLICT (year, period_index) DO NOTHING` race handling and the
--     re-SELECT that returns the winner's season when this call lost
--   · the circle standings INSERT, verbatim
--   · 121's `PERFORM award_circle_leaderboard_achievements(v_season)` call
--   · 123's pocket standings INSERT, verbatim
--   · `RETURNS UUID`, `LANGUAGE plpgsql`, `SECURITY DEFINER`,
--     `SET search_path = public, pg_temp`, `SET TimeZone = 'UTC'`
--   · grants: unchanged by CREATE OR REPLACE — 118 already REVOKEd this from
--     every client role and nothing here reopens it (reconfirmed live below)
--
-- The new block sits right after the ON CONFLICT race is resolved — i.e. only
-- the call that actually won the race to create the new period's season runs
-- it, so it cannot double-fire from two concurrent callers the way the rest
-- of this function already protects the season insert itself. It runs before
-- this period's own circle/pocket inserts because it concerns last year, not
-- this period, and has no dependency on anything below it.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION leaderboard_build_snapshot()
RETURNS UUID AS $$
DECLARE
  v_year      INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index     INT  := leaderboard_period_index(CURRENT_DATE);
  v_season    UUID;
  v_prev      UUID;
  -- 124: the year the most recently existing season belongs to, so we can
  -- tell whether the season we are about to build crosses a year boundary.
  v_prev_year INT;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  -- The season immediately before this one, for prev_rank_position. Ordering
  -- by (year, period_index) rather than closed_at: a backfilled season would
  -- have a closed_at later than the period it represents.
  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  -- 124: the year of that season, if one exists at all.
  SELECT year INTO v_prev_year FROM leaderboard_seasons WHERE id = v_prev;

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

  -- 124: we are the caller that just created the FIRST season of v_year (the
  -- most recent prior season, if any, belongs to an earlier year) — see §2's
  -- header for why that crossing is the chosen "year end" signal. Guarded by
  -- v_prev_year IS NOT NULL so the very first season this app ever builds
  -- does not try to crown a champion for a year that never had one.
  IF v_prev_year IS NOT NULL AND v_prev_year < v_year THEN
    PERFORM confer_circle_champion_title(v_prev_year);
  END IF;

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked)
  SELECT
    v_season, 'circle', NULL, s.circle_id,
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'circle'
        AND ls.entity_id = s.circle_id),
    s.consistency,
    s.is_ranked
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
     prev_rank_position, consistency, is_ranked)
  SELECT
    v_season, 'pocket', NULL, s.pocket_id,
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'pocket'
        AND ls.entity_id = s.pocket_id),
    s.consistency,
    s.is_ranked
  FROM leaderboard_pocket_scores(v_year) s;

  RETURN v_season;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

-- Grants unchanged by CREATE OR REPLACE — 118 already REVOKEd this from every
-- client role, and nothing here reopens it.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1-4 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 Circle Champion title is seeded exactly once' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM ceremonial_titles WHERE name = 'Circle Champion';

SELECT '§3 confer_circle_champion_title callable by neither client role' AS check,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed_may_call,
       CASE WHEN NOT has_function_privilege('anon', oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'confer_circle_champion_title';

SELECT '§3 it self-assigns (no human actor) the same way 117 did for actor_id' AS check,
       CASE WHEN pg_get_functiondef('confer_circle_champion_title'::regproc)
                 LIKE '%v_title_id, ''profile'', w.profile_id, w.profile_id%'
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§3 it writes an audit_log row on conferral' AS check,
       CASE WHEN pg_get_functiondef('confer_circle_champion_title'::regproc)
                 LIKE '%champion_title_conferred%'
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§4 the deployed builder now carries the year-boundary champion hook' AS check,
       CASE WHEN pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%v_prev_year IS NOT NULL AND v_prev_year < v_year%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%confer_circle_champion_title(v_prev_year)%'
            THEN 'OK' ELSE 'FAIL' END AS status;

-- Every prior behaviour, pinned in one pass against the live definition —
-- same checklist 123 §2 ran, plus the two new lines above.
SELECT '§4 every prior behaviour is still present in the deployed body' AS check,
       CASE WHEN pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%IF FOUND THEN RETURN v_season%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%ON CONFLICT (year, period_index) DO NOTHING%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%Lost the race to a concurrent reader%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%''circle'', NULL, s.circle_id%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%award_circle_leaderboard_achievements(v_season)%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%''pocket'', NULL, s.pocket_id%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%leaderboard_pocket_scores(v_year)%'
            THEN 'OK' ELSE 'FAIL — a prior behaviour was lost' END AS status;

SELECT '§4 leaderboard_build_snapshot still callable by neither client role' AS check,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed_may_call,
       CASE WHEN NOT has_function_privilege('anon', oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'leaderboard_build_snapshot';

-- ⚠️ INFORMATIONAL, NOT PROOF. Live data has 1 circle and no season has ever
-- crossed a year boundary (the only season on record is 2026/24), so this
-- always reads zero — it proves the statement runs without error, not that
-- the hook fires correctly. The real proof is the rolled-back fixture probe
-- (see the task report).
SELECT '§4 informational — live champion conferrals to date' AS check,
       COUNT(*) AS conferrals,
       'INFO — see report for the fixture-backed proof' AS status
FROM member_title_assignments mta
JOIN ceremonial_titles ct ON ct.id = mta.title_id AND ct.name = 'Circle Champion';


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  THE BAZM IN-CHARGE'S TREND — D-6
--
-- `is_bazm_incharge()` is unscoped — one office over all pockets, so a
-- leaderboard of one is not a leaderboard (D-6's own words). This is not a
-- ranking; it is his own current-period-vs-last-period trend, read-only.
--
-- ⚠️ CORRECTION TO THE SPEC, PER THE TASK BRIEF: D-6 says his programmes are
-- "held for all pockets at once". That is not how `prog_insert` works —
-- `is_bazm_incharge() AND pocket_id IS NOT NULL` means every programme he
-- logs is scoped to exactly ONE pocket; an org-wide programme (both scope
-- columns NULL) is Nazim-only. So he logs one row per pocket he visits, and
-- there is no cross-pocket "one programme, many pockets" concept in the
-- schema — this function does not invent one; it simply counts his
-- `logged_by` rows, which are already one-per-pocket by construction.
--
-- METRIC: "share of pockets that turned up" is read as coverage across the
-- WHOLE field, not just the pockets he happened to log something for —
-- `active_pockets` is every currently-active pocket org-wide, and
-- `pockets_turned_out` is how many of them had at least one attendance
-- record on a programme HE logged, in that period. A pocket he never visited
-- that period counts against him in the denominator, same as one he visited
-- but nobody attended — "slack from him shows as the entire pocket board
-- going quiet" (D-6) is exactly that: a low share, not a missing row.
--
-- PERIOD BOUNDARIES: per the task brief, `leaderboard_period_index(DATE)` and
-- `leaderboard_period_start(INT, INT)` (118 §3) are reused, not recomputed.
-- A period's END is derived from the START of the period after it (or the
-- calendar year's last day for the final period, index 36) — this is date
-- arithmetic on top of the two given primitives, not a reimplementation of
-- period_index/period_start themselves. The previous period rolls back into
-- the previous YEAR at index 36 when the current period is index 0 — the
-- same year-end wraparound `leaderboard_period_index`/`_start` themselves are
-- tested against in 118 §3's verification.
--
-- RULE 21: no points column in the signature — `programs_logged` and
-- `pockets_turned_out` are counts of gatherings, not points, the same
-- category `consistency` and `streak` already occupy on the other boards.
--
-- GATED INSIDE THE FUNCTION, not left to return zero-filled rows: for anyone
-- who is not the Bazm In-Charge this returns NO ROWS at all, rather than two
-- rows reading "0 programmes, 0/N pockets" — a zero-filled row is easy to
-- misread by a future client as "you logged nothing" when the truth is "this
-- metric is not about you". An empty result is the honest answer for
-- everyone else, the same shape `leaderboard_members()` uses implicitly by
-- scoping to the caller's own circle.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS leaderboard_bazm_trend();
CREATE FUNCTION leaderboard_bazm_trend()
RETURNS TABLE (
  period_index       INT,
  period_start       DATE,
  period_end         DATE,
  is_current         BOOLEAN,
  programs_logged    INT,
  active_pockets     INT,
  pockets_turned_out INT
) AS $$
DECLARE
  v_year       INT := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index      INT := leaderboard_period_index(CURRENT_DATE);
  v_prev_year  INT;
  v_prev_index INT;
BEGIN
  IF NOT is_bazm_incharge() THEN RETURN; END IF;

  IF v_index = 0 THEN
    v_prev_year  := v_year - 1;
    v_prev_index := 36;
  ELSE
    v_prev_year  := v_year;
    v_prev_index := v_index - 1;
  END IF;

  RETURN QUERY
  WITH periods AS (
    SELECT v_year AS yr, v_index AS idx, TRUE AS cur
    UNION ALL
    SELECT v_prev_year, v_prev_index, FALSE
  ),
  bounds AS (
    SELECT
      pr.idx,
      pr.cur,
      leaderboard_period_start(pr.yr, pr.idx) AS p_start,
      -- The end of a period is the day before the NEXT period starts, or the
      -- calendar year's last day for the final period (index 36) — computed
      -- from leaderboard_period_start, never reimplementing its arithmetic.
      CASE WHEN pr.idx = 36 THEN make_date(pr.yr, 12, 31)
           ELSE leaderboard_period_start(pr.yr, pr.idx + 1) - 1 END AS p_end
    FROM periods pr
  )
  SELECT
    b.idx,
    b.p_start,
    b.p_end,
    b.cur,
    (SELECT COUNT(*)::int FROM programs p
      WHERE p.logged_by = auth.uid()
        AND p.held_on BETWEEN b.p_start AND b.p_end),
    (SELECT COUNT(*)::int FROM pockets WHERE is_active),
    (SELECT COUNT(DISTINCT p.pocket_id)::int
       FROM programs p
       JOIN attendance_records ar
         ON ar.program_id = p.id AND ar.entity_type = 'org_member'
      WHERE p.logged_by = auth.uid()
        AND p.held_on BETWEEN b.p_start AND b.p_end)
  FROM bounds b
  ORDER BY b.cur DESC;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

REVOKE EXECUTE ON FUNCTION leaderboard_bazm_trend() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_bazm_trend() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§5 no points column in leaderboard_bazm_trend signature' AS check,
       pg_get_function_result(oid) AS returns,
       CASE WHEN pg_get_function_result(oid) ILIKE '%necki%'
             OR pg_get_function_result(oid) ILIKE '%point%'
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc WHERE proname = 'leaderboard_bazm_trend';

SELECT '§5 anon cannot read the trend' AS check,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       CASE WHEN has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc WHERE proname = 'leaderboard_bazm_trend';

SELECT '§5 authenticated can call the trend' AS check,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed_may_call,
       CASE WHEN has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'leaderboard_bazm_trend';

-- Two rows out of the box for anyone signed in — proves the SQL runs and the
-- period math does not error, without asserting on values (no seeded caller
-- can be a real Bazm In-Charge in this connection, so the gate above returns
-- zero rows here; that itself is the correct, expected behaviour for a
-- non-Bazm caller — see the fixture probe in the task report for what a real
-- Bazm In-Charge's call returns).
SELECT '§5 runs without error for the current (non-Bazm) session' AS check,
       COUNT(*) AS rows_returned,
       'INFO — expected 0 for a non-Bazm caller; see report for the fixture probe' AS status
FROM leaderboard_bazm_trend();

SELECT '§5 period arithmetic never calls leaderboard_period_start out of range' AS check,
       CASE WHEN pg_get_functiondef('leaderboard_bazm_trend'::regproc)
                 LIKE '%WHEN pr.idx = 36 THEN make_date%'
            THEN 'OK' ELSE 'FAIL' END AS status;
