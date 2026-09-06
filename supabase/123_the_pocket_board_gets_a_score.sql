-- ═══════════════════════════════════════════════════════════════════════════
-- 123 — THE POCKET BOARD GETS A SCORE
--
-- Run AFTER 122. IDEMPOTENT. Adds one function (`leaderboard_pocket_scores`)
-- and extends `leaderboard_build_snapshot()` to also write `board = 'pocket'`
-- rows. No column added, no row deleted, no earlier patch edited.
--
-- ── THE BUG THIS CLOSES ────────────────────────────────────────────────────
-- `leaderboard_pockets()` (118 §6) has read `board = 'pocket'` since it was
-- written, and `leaderboard_standings` has allowed that value since 118 §2.
-- Nothing has ever written one: `leaderboard_build_snapshot()` (118 §5,
-- replaced by 121 to add the achievement award) inserts only `'circle'`
-- rows. The pocket board has been returning zero rows since 118 shipped —
-- not a regression, a half-built feature. This file finishes it.
--
-- ── SAME FORMULA, DIFFERENT POPULATION ────────────────────────────────────
--     score = (attendances ÷ effective_members + programs_held) × consistency
-- `leaderboard_score()` (118 §4) is reused verbatim — the arithmetic does
-- not change. What changes is who is being counted:
--   · Circle members are `profiles` rows; pocket members are `org_members`
--     rows (`member_type = 'pocket'`). Most have no app account at all —
--     that is the normal case for a pocket roster, not a data gap.
--   · The circle span starts at `circle_joined_at` (120), pinned because it
--     is a `profiles` column the ranked person cannot write. `org_members`
--     has no equivalent pinned join-date column — `joined_date` is exactly
--     the field a Pocket In-Charge legitimately edits (someone's real join
--     date was mis-entered, correct it) and exactly the field they are
--     ranked by, so it cannot be trusted alone. `created_at` IS pinned
--     (118 §1: forced on INSERT, restored on UPDATE by
--     `stamp_org_member_deactivated_at`), so `GREATEST(joined_date,
--     created_at)` is the honest combination: backdating `joined_date`
--     gains nothing (the row's real creation floor still applies), while an
--     honestly LATER `joined_date` — someone who was added to the roster in
--     January but did not actually start attending until October — is
--     respected. `joined_date` is DATE and `created_at` is TIMESTAMPTZ;
--     `joined_date::timestamptz` (midnight, in the function's pinned UTC
--     session) makes the two comparable. Postgres's GREATEST/LEAST ignore
--     NULL arguments rather than propagating them, so a NULL `joined_date`
--     (the column has no NOT NULL) falls through to `created_at` alone —
--     the same graceful-fallback shape 120 used for `circle_joined_at`,
--     without needing a matching COALESCE here.
--   · Attendance is `attendance_records` with `entity_type = 'org_member'`,
--     joined through `programs.pocket_id` rather than `.circle_id`.
--   · Consistency reads `member_engagement` with `entity_type =
--     'org_member'`, over the same span-overlap population as `eff` — not
--     `is_active` — for the identical anti-gaming reason 118's `cons` CTE
--     gives: `is_active` alone would let a Pocket In-Charge deactivate their
--     least consistent member and raise the multiplier on the spot.
--   · Only active pockets score (`pockets.is_active`, 99b), mirrored as its
--     own `active_pockets` CTE so every other CTE below sources it rather
--     than `pockets` directly — the same shape as 118's `active_circles`.
--   · Size floor is 3 active members, `is_ranked = false` below that — the
--     identical rule as circles, same headcount population (every member
--     the pocket ever had contributes to `raw`; only the currently-active
--     ones count toward the floor).
--
-- ── DOES THE POCKET IN-CHARGE COUNT AS A MEMBER? NO — AND IT IS STRUCTURAL,
--    NOT A JUDGEMENT CALL ─────────────────────────────────────────────────
-- For circles the Circle In-Charge counts because they ARE the population:
-- a Circle In-Charge is a `profiles` row with `circle_id` set, exactly like
-- every other circle member, and 118's `eff`/`cons` already pick them up
-- through the plain `profiles.circle_id` join with no special case.
--
-- A Pocket In-Charge is different in kind, not just in role: `profiles.
-- pocket_id` makes them a `profiles` row, while every pocket MEMBER is an
-- `org_members` row (`member_type = 'pocket'`) — a separate table entirely,
-- created for people who mostly have no app account. Counting the In-Charge
-- symmetrically with circles would mean unioning two different tables into
-- one population, which none of `eff`/`cons`/`att` below do.
--
-- Checked directly rather than assumed: `programRoster()`
-- (lib/providers/programs_provider.dart) is the one place attendance gets
-- assigned an `entity_type`, and for a pocket programme it builds the
-- roster ENTIRELY from `org_members_view` filtered to that pocket, with
-- `entityType: 'org_member'` hardcoded — a `profiles` row (the Pocket
-- In-Charge included) is never offered on that screen and can never be
-- marked present at a pocket programme. `attendance_records.entity_type =
-- 'profile'` exists as a value for CIRCLE and organisation-wide programmes
-- only. So even setting the table mismatch aside, there is no attendance
-- path that could ever put a numerator contribution against the Pocket
-- In-Charge for a pocket programme — counting them in the divisor while
-- they can structurally never appear in the numerator would only ever
-- depress the score, never reward their own attendance.
--
-- The symmetric treatment is therefore: the population is `org_members`
-- WHERE `member_type = 'pocket' AND pocket_id = <this pocket>`, exactly as
-- specified, with no `profiles` row unioned in. Reported, not assumed.
--
-- ── TIMEZONE ────────────────────────────────────────────────────────────
-- `SET TimeZone = 'UTC'`, same convention as every date-sensitive function
-- in 118: `joined_date::timestamptz`, `created_at`, `deactivated_at` are all
-- resolved against the session's TimeZone GUC, and a cron build (role
-- `postgres`) must agree with a PostgREST build (role `authenticated`).
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE POCKET SCORE
--
-- Mirrors `leaderboard_circle_scores` (118 §4) CTE-for-CTE. Correlated
-- subqueries throughout, same reasoning as 118: this runs once per period
-- over a handful of pockets, and clarity beats a query plan nobody reads.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS leaderboard_pocket_scores(INT);
CREATE FUNCTION leaderboard_pocket_scores(p_year INT)
RETURNS TABLE (
  pocket_id         UUID,
  score             NUMERIC,
  consistency       NUMERIC,
  effective_members NUMERIC,
  programs_held     INT,
  attendances       INT,
  is_ranked         BOOLEAN
) AS $$
  WITH active_pockets AS (
    -- A soft-deleted pocket (`set_pocket_active()`, 99b_soft_delete.sql)
    -- must not score or rank. Filtered once, here — every CTE below sources
    -- this instead of `pockets` directly.
    SELECT id FROM pockets WHERE is_active
  ),
  held AS (
    SELECT pk.id AS pid,
           (SELECT COUNT(*) FROM programs p
             WHERE p.pocket_id = pk.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year)::int AS n
    FROM active_pockets pk
  ),
  att AS (
    SELECT pk.id AS pid,
           (SELECT COUNT(*) FROM attendance_records ar
              JOIN programs p ON p.id = ar.program_id
             WHERE p.pocket_id = pk.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year
               AND ar.entity_type = 'org_member')::int AS n
    FROM active_pockets pk
  ),
  eff AS (
    SELECT pk.id AS pid,
           COALESCE(SUM(
             (SELECT COUNT(*) FROM programs p
               WHERE p.pocket_id = pk.id
                 AND EXTRACT(YEAR FROM p.held_on) = p_year
                 -- GREATEST(joined_date, created_at): see the file header —
                 -- `joined_date` is editable by the person being ranked,
                 -- `created_at` is pinned (118 §1), so backdating the former
                 -- gains nothing. NULLs in either argument are ignored by
                 -- GREATEST, not propagated, so a NULL joined_date falls
                 -- through to created_at alone.
                 AND p.held_on >= GREATEST(om.joined_date::timestamptz, om.created_at)::date
                 AND p.held_on <= COALESCE(om.deactivated_at::date, CURRENT_DATE)
             )::numeric
           ), 0) AS raw,
           -- Same split as 118's `eff.headcount`: `raw` sums pro-rata over
           -- EVERY org_member this pocket ever had, active or not (a
           -- departure must not erase opportunities already missed); this
           -- headcount answers a different question — is there a real
           -- pocket to rank right now — so it counts only who is still here.
           COUNT(om.id) FILTER (WHERE om.is_active)::int AS headcount
    FROM active_pockets pk
    LEFT JOIN org_members om
           ON om.pocket_id = pk.id AND om.member_type = 'pocket'
    GROUP BY pk.id
  ),
  cons AS (
    SELECT pk.id AS pid,
           COALESCE(
             COUNT(om.id) FILTER (WHERE COALESCE(e.streak, 0) >= 3)::numeric
               / NULLIF(COUNT(om.id), 0), 0) AS rate
    FROM active_pockets pk
    -- ⚠️ SPAN OVERLAP, NOT is_active — identical reasoning to 118's `cons`.
    -- is_active alone would hand a Pocket In-Charge a one-click score raise:
    -- deactivate the least consistent member and the multiplier rises.
    LEFT JOIN org_members om
           ON om.pocket_id = pk.id AND om.member_type = 'pocket'
          AND EXTRACT(YEAR FROM GREATEST(om.joined_date::timestamptz, om.created_at)) <= p_year
          AND (om.deactivated_at IS NULL
               OR EXTRACT(YEAR FROM om.deactivated_at) >= p_year)
    LEFT JOIN member_engagement e
           ON e.entity_type = 'org_member' AND e.entity_id = om.id
    GROUP BY pk.id
  )
  SELECT
    h.pid,
    leaderboard_score(a.n, COALESCE(f.raw / NULLIF(h.n, 0), 0), h.n, k.rate),
    ROUND(k.rate, 4),
    ROUND(COALESCE(f.raw / NULLIF(h.n, 0), 0), 4),
    h.n,
    a.n,
    f.headcount >= 3
  FROM held h
  JOIN att  a ON a.pid = h.pid
  JOIN eff  f ON f.pid = h.pid
  JOIN cons k ON k.pid = h.pid;
-- Pinned for the same reason 118's `leaderboard_circle_scores` pins it: the
-- active-span columns (`org_members.created_at`, `.deactivated_at`) are
-- TIMESTAMPTZ, `joined_date` is cast to TIMESTAMPTZ to compare against them,
-- and every ::date cast / EXTRACT(YEAR FROM ...) resolves against the
-- calling session's TimeZone GUC. A cron build (role postgres) and a
-- PostgREST build (role authenticated) must agree.
$$ LANGUAGE sql STABLE SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

-- Internal only — called from `leaderboard_build_snapshot()`, never a client
-- RPC. Same as 118's `leaderboard_circle_scores`: REVOKE with no matching
-- GRANT.
REVOKE EXECUTE ON FUNCTION leaderboard_pocket_scores(INT)
  FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 VERIFICATION
--
-- ⚠️ NO FIXTURE POCKETS SEEDED HERE — same rule as 118 §4's own warning:
-- this file applies as one batch, and `DO $$ ... EXCEPTION WHEN OTHERS`
-- does not roll back. The formula's arithmetic is proven through the pure
-- `leaderboard_score()` function (already covered by 118 §4, reused as-is
-- here since it is untouched); this section proves the aggregate is total
-- over whatever pockets actually exist. Live data is nearly empty (0
-- pockets at the time of writing) so the population-dependent checks below
-- pass trivially — said plainly, not presented as proof. The real proof is
-- the rolled-back fixture probe run standalone (see the task report).
-- ═══════════════════════════════════════════════════════════════════════════

-- A pocket-shaped worked example, as pure arithmetic — same function 118 §4
-- already tests, exercised against pocket-scale numbers instead of circle
-- ones: 4 members, 2 programmes, 3 of them attend both → 6 attendances,
-- 3 of 4 consistent.  (6/4 + 2) × 0.75 = 2.625.
SELECT '§1 pocket-shaped worked example' AS check, got, want,
       CASE WHEN got = want THEN 'OK' ELSE 'FAIL' END AS status
FROM (SELECT leaderboard_score(6, 4, 2, 0.75) AS got, 2.625::numeric AS want) t;

-- A below-floor pocket (0 or nothing held) still must not divide by zero.
SELECT '§1 an empty pocket scores zero, not NULL' AS check,
       leaderboard_score(0, 0, 0, 0) AS got,
       CASE WHEN leaderboard_score(0, 0, 0, 0) = 0
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§1 every active pocket scores without error' AS check,
       COUNT(*) AS rows_returned,
       (SELECT COUNT(*) FROM pockets WHERE is_active) AS active_pockets,
       CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM pockets WHERE is_active)
            THEN 'OK' ELSE 'FAIL — an active pocket produced no row' END AS status
FROM leaderboard_pocket_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

SELECT '§1 a soft-deleted pocket scores no row' AS check,
       COUNT(*) AS inactive_rows_returned,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — an inactive pocket was ranked' END AS status
FROM leaderboard_pocket_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int) s
JOIN pockets pk ON pk.id = s.pocket_id AND NOT pk.is_active;

SELECT '§1 no NULL scores' AS check,
       COUNT(*) FILTER (WHERE score IS NULL) AS null_scores,
       CASE WHEN COUNT(*) FILTER (WHERE score IS NULL) = 0
            THEN 'OK' ELSE 'FAIL — a division produced NULL' END AS status
FROM leaderboard_pocket_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

SELECT '§1 consistency is a rate in 0-1' AS check,
       MIN(consistency) AS lo, MAX(consistency) AS hi,
       CASE WHEN COALESCE(MIN(consistency), 0) >= 0
             AND COALESCE(MAX(consistency), 0) <= 1
            THEN 'OK' ELSE 'FAIL — multiplier out of range' END AS status
FROM leaderboard_pocket_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

SELECT '§1 size floor is 3 active members' AS check,
       COUNT(*) FILTER (WHERE is_ranked) AS ranked,
       COUNT(*) FILTER (WHERE NOT is_ranked) AS building,
       'informational — depends on live rosters' AS status
FROM leaderboard_pocket_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

SELECT '§1 leaderboard_pocket_scores is callable by neither client role' AS check,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed_may_call,
       CASE WHEN NOT has_function_privilege('anon', oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'leaderboard_pocket_scores';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE SNAPSHOT BUILDER WRITES POCKET ROWS TOO
--
-- ⚠️ SECURITY DEFINER, ALREADY WRITES REAL PRODUCTION ROWS. Deployed body
-- read live via `pg_get_functiondef` immediately before writing this
-- section (patch 107's incident, and this project's own repeat of it,
-- twice, are exactly what that discipline guards against). Reproduced
-- verbatim below with exactly one new block inserted — the pocket standings
-- INSERT, mirroring the circle INSERT immediately above it — and nothing
-- else touched.
--
-- Preserved, unchanged, confirmed against the live definition:
--   · the early return (`IF FOUND THEN RETURN v_season; END IF`)
--   · `v_prev` resolution ordered by (year, period_index), not closed_at
--   · the `ON CONFLICT (year, period_index) DO NOTHING` race handling and
--     the re-SELECT that returns the winner's season when this call lost
--   · the circle standings INSERT, verbatim
--   · 121's `PERFORM award_circle_leaderboard_achievements(v_season)` call,
--     right after the circle INSERT — left exactly where 121 put it; the
--     new pocket INSERT is placed after it, so the achievement award still
--     fires on the same INSERT it always did, untouched by the new block
--   · `RETURNS UUID`, `LANGUAGE plpgsql`, `SECURITY DEFINER`,
--     `SET search_path = public, pg_temp`, `SET TimeZone = 'UTC'`
--   · grants: unchanged by CREATE OR REPLACE — 118 already REVOKEd this
--     from every client role and nothing here reopens it (reconfirmed live
--     below)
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

-- Grants unchanged by CREATE OR REPLACE — 118 already REVOKEd this from
-- every client role, and nothing here reopens it.


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§2 snapshot builds' AS check,
       leaderboard_build_snapshot() IS NOT NULL AS built,
       CASE WHEN leaderboard_build_snapshot() IS NOT NULL
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§2 second call returns the SAME season' AS check,
       leaderboard_build_snapshot() = leaderboard_build_snapshot() AS same,
       CASE WHEN leaderboard_build_snapshot() = leaderboard_build_snapshot()
            THEN 'OK' ELSE 'FAIL — duplicate seasons per period' END AS status;

SELECT '§2 exactly one season for this period' AS check,
       COUNT(*) AS seasons,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM leaderboard_seasons
WHERE year = EXTRACT(YEAR FROM CURRENT_DATE)::int
  AND period_index = leaderboard_period_index(CURRENT_DATE);

-- The function body itself now contains a pocket INSERT — pinned against
-- the deployed definition, not a copy of it.
SELECT '§2 the deployed function now writes board = pocket' AS check,
       CASE WHEN pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%''pocket'', NULL, s.pocket_id%'
             AND pg_get_functiondef('leaderboard_build_snapshot'::regproc)
                 LIKE '%leaderboard_pocket_scores(v_year)%'
            THEN 'OK' ELSE 'FAIL' END AS status;

-- Every preserved behaviour, pinned in one pass against the live definition.
SELECT '§2 every prior behaviour is still present in the deployed body' AS check,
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
            THEN 'OK' ELSE 'FAIL — a prior behaviour was lost' END AS status;

-- Pockets standings now populate for whatever active pockets exist — live
-- data has zero, so this is informational, not proof; the fixture probe
-- (task report) is the real evidence.
SELECT '§2 pocket standings exist for the current season, if any pocket does' AS check,
       (SELECT COUNT(*) FROM pockets WHERE is_active) AS active_pockets,
       (SELECT COUNT(*) FROM leaderboard_standings ls
          JOIN leaderboard_seasons se ON se.id = ls.season_id
         WHERE ls.board = 'pocket'
           AND se.year = EXTRACT(YEAR FROM CURRENT_DATE)::int
           AND se.period_index = leaderboard_period_index(CURRENT_DATE)) AS pocket_rows,
       'informational — depends on live rosters' AS status;

SELECT '§2 cron job scheduled (or pg_cron absent)' AS check,
       (SELECT COUNT(*) FROM cron.job
         WHERE jobname = 'muqaddim-leaderboard-snapshot') AS jobs,
       'informational — unaffected by this file, self-healing covers its absence' AS status;

SELECT '§2 leaderboard_build_snapshot still callable by neither client role' AS check,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed_may_call,
       CASE WHEN NOT has_function_privilege('anon', oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'leaderboard_build_snapshot';

-- `leaderboard_pockets()` (118 §6) already exists and already reads
-- `board = 'pocket'` — confirming it is still exactly what it was, so the
-- read side needs no change for this file's write-side fix to take effect.
SELECT '§2 leaderboard_pockets() is unchanged and still reads board = pocket' AS check,
       CASE WHEN pg_get_functiondef('leaderboard_pockets'::regproc)
                 LIKE '%ls.board = ''pocket''%'
            THEN 'OK' ELSE 'FAIL' END AS status;
