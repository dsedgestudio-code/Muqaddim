-- 204 — THE BOARD BELONGS TO ONE HALQA.
--
-- ── ⚠️ THIS IS A LIVE FAILURE, NOT A PRECAUTION ───────────────────────────
--
-- `muqaddim-leaderboard-snapshot` runs `leaderboard_build_snapshot()` nightly
-- at 03:00 from pg_cron. pg_cron has no JWT, so `my_halqa_id()` is NULL there.
--
-- `leaderboard_standings.halqa_id` and `member_achievements.halqa_id` are both
-- NOT NULL DEFAULT `my_halqa_id()`, and neither insert names the column. So
-- the halqa is taken from WHOEVER IS LOGGED IN rather than from the circle
-- being ranked — and under cron there is nobody logged in.
--
-- Proved by simulation against production, in a rolled-back transaction:
--
--     my_halqa_id() = null
--     FAILED — null value in column "halqa_id" of relation
--              "leaderboard_standings" violates not-null constraint
--
-- The job has reported success 11 times because `leaderboard_build_snapshot()`
-- returns early when the current period's season already exists — it has never
-- once reached its INSERT. Period 16 ends 2026-09-15. On the next run after
-- that the early return stops firing, the insert runs for the first time, and
-- the whole job aborts: no season, no standings, nobody ranked.
--
-- ── ⚠️ AND THE BOARD WAS NEVER MULTI-TENANT ───────────────────────────────
--
-- `leaderboard_circle_scores` opens with `SELECT id FROM circles WHERE
-- is_active` — every circle in every halqa — and the standings insert ranks
-- with `ROW_NUMBER() OVER (ORDER BY ...)`, with no PARTITION BY. So even with
-- the NOT NULL satisfied it would rank circles from different halqas against
-- each other in one table.
--
-- All four functions are SECURITY DEFINER, so the halqa seal never applied.
-- That is the documented rule, once more: a definer function must scope
-- itself, and nothing else will.
--
-- ── WHAT CHANGES, AND WHAT DELIBERATELY DOES NOT ──────────────────────────
--
-- ⚠️ THE SCORE FUNCTIONS ARE NOT TOUCHED. A circle's score depends only on its
-- own programmes and its own members, so computing every circle in one pass
-- mixes nothing. It was only the RANKING that crossed halqas. Leaving their
-- signatures alone keeps this patch to two functions and leaves 118's and
-- 150's scoring rules — the pro-rata divisor, the size floor, the pinned
-- TimeZone — exactly as they are.
--
-- Seasons stay global. A season is a stretch of the calendar, not a property
-- of a halqa, and `leaderboard_seasons` is UNIQUE (year, period_index).
--
-- ⚠️ THE CORRECT SHAPE ALREADY EXISTS NEXT DOOR. `award_member_medals` loops
-- `FOR h IN SELECT id FROM halqas WHERE is_active`, scores each halqa on its
-- own, and inserts `halqa_id` explicitly. The member board was built
-- tenant-aware and the circle and pocket boards never got the same pass. This
-- makes them agree.
--
-- Both function bodies below are reproduced from `pg_get_functiondef` on the
-- live database, not from the patches that first created them.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE SNAPSHOT, RANKED WITHIN EACH HALQA
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.leaderboard_build_snapshot()
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
 SET "TimeZone" TO 'UTC'
AS $function$
DECLARE
  v_year      INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index     INT  := leaderboard_period_index(CURRENT_DATE);
  v_season    UUID;
  v_prev      UUID;
  v_prev_year INT;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY opens_on DESC LIMIT 1;

  SELECT year INTO v_prev_year FROM leaderboard_seasons WHERE id = v_prev;

  INSERT INTO leaderboard_seasons (year, period_index, opens_on)
  VALUES (v_year, v_index, leaderboard_period_start(v_year, v_index))
  ON CONFLICT (year, period_index) DO NOTHING
  RETURNING id INTO v_season;

  IF v_season IS NULL THEN
    SELECT id INTO v_season FROM leaderboard_seasons
     WHERE year = v_year AND period_index = v_index;
    RETURN v_season;
  END IF;

  -- ⚠️ 124 + 149, THE YEAR BOUNDARY. Both must be carried forward together.
  IF v_prev_year IS NOT NULL AND v_prev_year < v_year THEN
    PERFORM confer_circle_champion_title(v_prev_year);
    PERFORM announce_year_in_review(v_prev_year);
  END IF;

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members, halqa_id)
  SELECT
    v_season, 'circle', NULL, s.circle_id,
    -- 150: strict placement. `is_ranked` first so an unranked circle can never
    -- outrank a ranked one; then score, then consistency, then the id as the
    -- stable last resort.
    --
    -- ⚠️ 204: PARTITIONED BY HALQA. Without this one board ranks circles from
    -- different halqas against each other, and every halqa but one has no
    -- first place at all.
    ROW_NUMBER() OVER (PARTITION BY c.halqa_id
                           ORDER BY s.is_ranked DESC, s.score DESC,
                                    s.consistency DESC, s.circle_id)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'circle'
        AND ls.entity_id = s.circle_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM profiles pr
      WHERE pr.circle_id = s.circle_id AND pr.is_active),
    -- ⚠️ 204: FROM THE CIRCLE, NOT FROM `my_halqa_id()`. The column's default
    -- reads the caller, and the caller here is pg_cron with no JWT.
    c.halqa_id
  FROM leaderboard_circle_scores(v_year) s
  JOIN circles c ON c.id = s.circle_id
  -- A circle with no halqa cannot be placed on any board. There are none, and
  -- if one ever appears it must be left out rather than abort the night.
  WHERE c.halqa_id IS NOT NULL;

  PERFORM award_circle_leaderboard_achievements(v_season);
  PERFORM award_member_medals(v_season);

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members, halqa_id)
  SELECT
    v_season, 'pocket', NULL, s.pocket_id,
    ROW_NUMBER() OVER (PARTITION BY pk.halqa_id
                           ORDER BY s.is_ranked DESC, s.score DESC,
                                    s.consistency DESC, s.pocket_id)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'pocket'
        AND ls.entity_id = s.pocket_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM org_members om
      WHERE om.pocket_id = s.pocket_id
        AND om.member_type = 'pocket' AND om.is_active),
    pk.halqa_id
  FROM leaderboard_pocket_scores(v_year) s
  JOIN pockets pk ON pk.id = s.pocket_id
  WHERE pk.halqa_id IS NOT NULL;

  RETURN v_season;
END;
$function$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE ACHIEVEMENTS, STAMPED WITH THE MEMBER'S OWN HALQA
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.award_circle_leaderboard_achievements(p_season uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  -- ⚠️ 204: `halqa_id` NAMED, taken from the standing row being honoured.
  -- `ls.halqa_id` rather than `pr.halqa_id` because §1 has just written it and
  -- the column is NOT NULL there, so it cannot reintroduce the null this
  -- patch exists to remove.
  INSERT INTO member_achievements (entity_type, entity_id, achievement_id, halqa_id)
  SELECT 'profile', pr.id, a.id, ls.halqa_id
  FROM leaderboard_standings ls
  JOIN profiles pr ON pr.circle_id = ls.entity_id
  JOIN member_engagement e ON e.entity_type = 'profile' AND e.entity_id = pr.id
  JOIN achievements a ON a.code = 'circle_top3'
  WHERE ls.season_id = p_season
    AND ls.board = 'circle'
    AND ls.is_ranked
    AND ls.rank_position <= 3
    AND pr.is_active
    AND e.streak >= 3
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id, halqa_id)
  SELECT 'profile', pr.id, a.id, ls.halqa_id
  FROM leaderboard_standings ls
  JOIN profiles pr ON pr.circle_id = ls.entity_id
  JOIN member_engagement e ON e.entity_type = 'profile' AND e.entity_id = pr.id
  JOIN achievements a ON a.code = 'circle_first'
  WHERE ls.season_id = p_season
    AND ls.board = 'circle'
    AND ls.is_ranked
    AND ls.rank_position = 1
    AND pr.is_active
    AND e.streak >= 3
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$function$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_src TEXT;
BEGIN
  -- Comments stripped before every check below. `prosrc` carries them, and the
  -- comments here name the very strings being searched for — patch 203's guard
  -- failed on its own documentation for exactly this reason.
  SELECT regexp_replace(p.prosrc, '--[^' || chr(10) || ']*', '', 'g')
    INTO v_src
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'leaderboard_build_snapshot';

  IF v_src IS NULL THEN
    RAISE EXCEPTION 'FAIL  §3 leaderboard_build_snapshot is missing';
  END IF;

  IF position('PARTITION BY c.halqa_id' in v_src) = 0
     OR position('PARTITION BY pk.halqa_id' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §3 a board is still ranked across every halqa';
  END IF;
  RAISE NOTICE 'OK    §3 both boards rank within a halqa';

  -- Two inserts, each naming halqa_id, so neither can fall back to the
  -- column default and read the caller instead of the circle.
  IF (length(v_src) - length(replace(v_src, 'active_members, halqa_id', ''))) / 24 <> 2 THEN
    RAISE EXCEPTION 'FAIL  §3 a standings insert does not name halqa_id and '
                    'will take my_halqa_id() — NULL under pg_cron';
  END IF;
  RAISE NOTICE 'OK    §3 both standings inserts name halqa_id';

  SELECT regexp_replace(p.prosrc, '--[^' || chr(10) || ']*', '', 'g')
    INTO v_src
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public'
     AND p.proname = 'award_circle_leaderboard_achievements';

  IF (length(v_src) - length(replace(v_src, 'achievement_id, halqa_id', ''))) / 24 <> 2 THEN
    RAISE EXCEPTION 'FAIL  §3 an achievement insert does not name halqa_id';
  END IF;
  RAISE NOTICE 'OK    §3 both achievement inserts name halqa_id';
END;
$verify$;
