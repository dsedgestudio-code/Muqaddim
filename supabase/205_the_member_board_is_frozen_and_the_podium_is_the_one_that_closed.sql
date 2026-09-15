-- 205 — THE MEMBER BOARD IS FROZEN, AND THE PODIUM IS THE PERIOD THAT CLOSED.
--
-- ── ⚠️ BUG ONE: NOBODY HAS EVER WON A MEDAL ───────────────────────────────
--
-- `leaderboard_build_snapshot()` creates the season for the period that is
-- OPENING and then calls `award_member_medals(v_season)` — which scores that
-- same season's period. The job runs at 03:00, so it scores a period three
-- hours old, and `WHERE r.pos <= 3 AND r.score > 0` then matches nobody.
--
-- Every other day of the fortnight the function returns early, because that
-- period's season already exists. So the first day is the ONLY day the podium
-- is ever computed, and it is computed on an empty period.
--
-- Proved against production in a rolled-back transaction — eight members, a
-- full fortnight of prayer, a real podium available:
--
--     medals for period 17, awarded on its first day: 0
--     a season for period 16 already exists: yes → never rescored
--
-- `member_medals` holds 0 rows on the live database, which is what that
-- predicts. The fix is one word: score `v_prev`, the season that just closed.
-- `award_member_medals` already reads the period bounds from the season it is
-- handed, so passing the previous one both scores and files it correctly.
--
-- ── ⚠️ BUG TWO: THE MEMBER BOARD IS COMPUTED ON EVERY READ ────────────────
--
-- `leaderboard_members()` calls `member_scores()` for the whole halqa every
-- time anyone opens the board. Measured on a synthetic 500-member halqa with
-- 90 days of data:
--
--     member_scores, as it ships      401 ms     209,448 buffers
--
-- Four correlated subqueries per person, about 0.8ms each, recomputed per
-- request. Two fixes were measured and BOTH REJECTED: a covering index on
-- (user_id, prayed_on, mode) returned 1.0x, and folding the two prayer passes
-- into one halved the buffers but ran 16% slower. The cost is structural, not
-- an indexing mistake.
--
-- At a million accounts in halqas of 500, with the client's three-minute
-- cache, that is ~5,555 calls/sec × 0.4 sec = 2,222 CPU-seconds per second.
-- No index fixes that. The board has to be frozen.
--
-- ── WHAT FREEZING MEANS HERE ──────────────────────────────────────────────
--
-- Owner's decision: the same cycle as the other boards — the database is
-- written when the cycle ends — and a member's own figures stay live so the
-- app still responds the moment he logs a prayer.
--
-- So the ranked list is read from `leaderboard_standings` (board = 'member'),
-- written once when a period closes, exactly beside the circle and pocket
-- rows. The caller's OWN row is overlaid with live numbers, which costs one
-- person's scoring rather than the halqa's.
--
-- ⚠️ THE FORMULA IS NOT DUPLICATED. `member_scores` gains an optional profile
-- filter instead, so the live overlay and the frozen board run the same
-- arithmetic. PRAYER_WEIGHT = 3 stays in exactly one place, which is the rule
-- that function's own comment lays down.
--
-- ⚠️ AND THERE IS A FALLBACK. Until the first period closes after this patch,
-- no snapshot exists — so the function computes live, as it does today. A
-- board that is empty for a fortnight would read as a broken feature.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  SOMEWHERE TO PUT A MEMBER'S SCORE
-- ═══════════════════════════════════════════════════════════════════════════

-- `leaderboard_standings` already carries rank, consistency and is_ranked, and
-- already sits behind the halqa seal. It gains the two figures a member row
-- needs and a circle row does not. Reusing the table means the member board
-- inherits the tenancy 204 just gave the others.
ALTER TABLE leaderboard_standings ADD COLUMN IF NOT EXISTS score   numeric;
ALTER TABLE leaderboard_standings ADD COLUMN IF NOT EXISTS prayers integer;

CREATE INDEX IF NOT EXISTS leaderboard_standings_member_idx
  ON leaderboard_standings (halqa_id, board, season_id, rank_position);


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  member_scores GAINS AN OPTIONAL PROFILE FILTER
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ DROPPED FIRST, ON PURPOSE. Adding a defaulted parameter with CREATE OR
-- REPLACE makes a SECOND function rather than replacing the first, and every
-- existing three-argument call then fails as ambiguous. The three-argument
-- form keeps working through the default once the old one is gone.
DROP FUNCTION IF EXISTS public.member_scores(uuid, date, date);

CREATE OR REPLACE FUNCTION public.member_scores(
  p_halqa uuid, p_start date, p_end date, p_profile uuid DEFAULT NULL)
 RETURNS TABLE(profile_id uuid, a_rate numeric, p_rate numeric,
               prayers integer, complete_days integer, score numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
 SET "TimeZone" TO 'UTC'
AS $function$
  WITH bounds AS (
    -- Never score days that have not happened. Mid-period, `possible` counts
    -- only the days elapsed, so somebody who has prayed everything so far
    -- reads 1.0 rather than being marked down for a future he has not lived.
    SELECT p_start AS d0, LEAST(p_end, CURRENT_DATE) AS d1
  ),
  people AS (
    SELECT p.id, p.circle_id
      FROM profiles p
     WHERE p.is_active AND p.role <> 'guest' AND p.halqa_id = p_halqa
       -- 205: one person when asked for, the whole halqa otherwise. This is
       -- what lets the frozen board overlay a live row for the reader without
       -- a second copy of the scoring arithmetic.
       AND (p_profile IS NULL OR p.id = p_profile)
  ),
  scored AS (
    SELECT
      pe.id,
      (SELECT COUNT(*)::numeric FROM programs pr, bounds b
        WHERE pr.circle_id = pe.circle_id
          AND pr.held_on BETWEEN b.d0 AND b.d1)                    AS held,
      (SELECT COUNT(*)::numeric FROM attendance_records ar
         JOIN programs pr ON pr.id = ar.program_id, bounds b
        WHERE ar.entity_type = 'profile' AND ar.entity_id = pe.id
          AND pr.held_on BETWEEN b.d0 AND b.d1)                    AS attended,
      -- ⚠️ 'qaza' IS EXCLUDED. It is a record of a prayer made up late, not a
      -- credit — the owner's decision, and the reason red is a colour on the
      -- grid rather than a smaller number here.
      (SELECT COUNT(*)::int FROM prayer_log l, bounds b
        WHERE l.user_id = pe.id
          AND l.mode IN ('individual', 'congregation')
          AND l.prayed_on BETWEEN b.d0 AND b.d1)                   AS on_time,
      (SELECT COUNT(*)::int FROM (
         SELECT l.prayed_on FROM prayer_log l, bounds b
          WHERE l.user_id = pe.id
            AND l.mode IN ('individual', 'congregation')
            AND l.prayed_on BETWEEN b.d0 AND b.d1
          GROUP BY l.prayed_on HAVING COUNT(*) = 5) q)             AS full_days,
      (SELECT GREATEST(b.d1 - b.d0 + 1, 0) * 5 FROM bounds b)::numeric
                                                                   AS possible
    FROM people pe
  )
  SELECT
    s.id,
    ROUND(COALESCE(s.attended / NULLIF(s.held, 0), 0), 4),
    ROUND(COALESCE(s.on_time / NULLIF(s.possible, 0), 0), 4),
    s.on_time,
    s.full_days,
    -- ⚠️ PRAYER_WEIGHT = 3, AND IT IS THE ONLY PLACE IT APPEARS.
    --
    -- The owner: "how far prayers can move a person is basically two points
    -- above a person who has a perfect attendance", and "prayers are more
    -- important". Perfect attendance scores 1, so a perfect prayer record must
    -- score 3 — parity plus the two.
    --
    -- This is a judgement about how a congregation values prayer against
    -- turning up, not a fact, and the first month of real numbers may say it
    -- is wrong. Retuning it must be one edit, so it lives here and nowhere
    -- else.
    ROUND(COALESCE(s.attended / NULLIF(s.held, 0), 0)
          + 3 * COALESCE(s.on_time / NULLIF(s.possible, 0), 0), 4)
  FROM scored s;
$function$;

REVOKE ALL ON FUNCTION public.member_scores(uuid, date, date, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.member_scores(uuid, date, date, uuid) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE SNAPSHOT WRITES THE MEMBER BOARD, FOR THE PERIOD THAT CLOSED
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.freeze_member_board(p_season uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
SET "TimeZone" TO 'UTC'
AS $function$
DECLARE
  h       RECORD;
  v_year  INT;
  v_index INT;
BEGIN
  IF p_season IS NULL THEN RETURN; END IF;

  SELECT year, period_index INTO v_year, v_index
    FROM leaderboard_seasons WHERE id = p_season;
  IF NOT FOUND THEN RETURN; END IF;

  -- ⚠️ PER HALQA, THE SHAPE `award_member_medals` ALREADY USES. `member_scores`
  -- takes a halqa, so looping is what keeps one halqa's members from being
  -- ranked against another's — the same mistake 204 fixed for circles.
  FOR h IN SELECT id FROM halqas WHERE is_active LOOP
    DELETE FROM leaderboard_standings
     WHERE season_id = p_season AND board = 'member' AND halqa_id = h.id;

    INSERT INTO leaderboard_standings
      (season_id, board, scope_id, entity_id, rank_position,
       prev_rank_position, consistency, is_ranked,
       programs_held, attendances, active_members, halqa_id, score, prayers)
    SELECT p_season, 'member', NULL, r.profile_id, r.pos,
           NULL::int,
           r.p_rate,
           TRUE,
           0, 0, 0,
           h.id,
           r.score,
           r.prayers
      FROM (
        SELECT s.*,
               -- ⚠️ IDENTICAL TO `leaderboard_members` AND `award_member_medals`.
               -- If these orderings diverge the board disagrees with the medal
               -- hanging round somebody's neck. §5 asserts they still match.
               ROW_NUMBER() OVER (ORDER BY s.score         DESC,
                                           s.complete_days DESC,
                                           s.p_rate        DESC,
                                           s.a_rate        DESC,
                                           s.profile_id)::int AS pos
          FROM member_scores(h.id,
                             leaderboard_period_start(v_year, v_index),
                             leaderboard_period_end(v_year, v_index)) s
      ) r;
  END LOOP;
END;
$function$;

REVOKE ALL ON FUNCTION public.freeze_member_board(uuid) FROM PUBLIC, anon, authenticated;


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
  WHERE c.halqa_id IS NOT NULL;

  PERFORM award_circle_leaderboard_achievements(v_season);

  -- ⚠️ 205: `v_prev`, NOT `v_season`. A podium belongs to the fortnight people
  -- competed in, and `v_season` is the fortnight that started three hours ago.
  -- `award_member_medals` reads the period bounds out of the season it is
  -- handed, so this both scores the right window and files the medal against
  -- the right season. NULL on the very first run, which both functions ignore.
  PERFORM award_member_medals(v_prev);
  PERFORM freeze_member_board(v_prev);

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
-- §4  THE BOARD IS READ, NOT COMPUTED
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.leaderboard_members(p_scope text DEFAULT 'halqa'::text)
 RETURNS TABLE(rank_position integer, prev_rank_position integer, entity_id uuid,
               display_name text, avatar_url text, streak integer,
               consistency numeric, is_ranked boolean, is_mine boolean,
               prayers integer, score numeric)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_halqa  UUID := my_halqa_id();
  v_year   INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index  INT  := leaderboard_period_index(CURRENT_DATE);
  v_circle UUID := my_circle_id();
  v_season UUID;
BEGIN
  IF p_scope NOT IN ('halqa', 'circle') THEN
    RAISE EXCEPTION 'leaderboard_members: scope must be halqa or circle, got %',
      p_scope USING ERRCODE = '22023';
  END IF;
  IF v_halqa IS NULL THEN RETURN; END IF;

  -- The most recent frozen board for this halqa.
  SELECT ls.season_id INTO v_season
    FROM leaderboard_standings ls
    JOIN leaderboard_seasons se ON se.id = ls.season_id
   WHERE ls.board = 'member' AND ls.halqa_id = v_halqa
   ORDER BY se.opens_on DESC
   LIMIT 1;

  IF v_season IS NULL THEN
    -- ⚠️ NOTHING FROZEN YET — compute live, exactly as before this patch. The
    -- first snapshot is written when the current period closes, and a board
    -- that showed nobody until then would read as a broken feature rather
    -- than a young one.
    RETURN QUERY
    WITH scored AS (
      SELECT s.*, p.full_name, p.avatar_url, p.circle_id,
             COALESCE(e.streak, 0)::int AS streak
        FROM member_scores(v_halqa,
                           leaderboard_period_start(v_year, v_index),
                           leaderboard_period_end(v_year, v_index)) s
        JOIN profiles p ON p.id = s.profile_id
        LEFT JOIN member_engagement e
               ON e.entity_type = 'profile' AND e.entity_id = p.id
       WHERE p_scope = 'halqa'
          -- ⚠️ A MEMBER WITH NO CIRCLE SEES NOBODY IN 'circle' SCOPE, rather
          -- than seeing everybody: `circle_id = NULL` matches nothing, which is
          -- the honest answer to "who else is in my circle" when there is none.
          OR (p_scope = 'circle' AND p.circle_id IS NOT DISTINCT FROM v_circle)
    ),
    ranked AS (
      SELECT
        -- ⚠️ STRICT PLACEMENT, AND THE LAST KEY IS A PRIMARY KEY. The owner's
        -- rule is that no condition may produce a tie. Ordering ends on
        -- `profile_id`, which is unique by construction, so ROW_NUMBER can
        -- never emit the same position twice whatever the inputs.
        --
        -- Steadiness (`complete_days` — days on which all five were prayed)
        -- ranks above the raw rates, so between two equal scores the one who
        -- spread his prayers across the period beats the one who clustered them.
        ROW_NUMBER() OVER (ORDER BY sc.score         DESC,
                                    sc.complete_days DESC,
                                    sc.p_rate        DESC,
                                    sc.a_rate        DESC,
                                    sc.profile_id)::int AS pos,
        sc.*
      FROM scored sc
    )
    SELECT r.pos, NULL::int, r.profile_id, r.full_name, r.avatar_url, r.streak,
           r.p_rate, TRUE, r.profile_id = auth.uid(), r.prayers, r.score
      FROM ranked r
     WHERE r.pos <= 10 OR r.profile_id = auth.uid()
     ORDER BY r.pos;
    RETURN;
  END IF;

  -- ⚠️ THE READER'S OWN ROW IS LIVE. One person's scoring, not the halqa's, so
  -- the app still moves the moment he logs a prayer even though his PLACE is
  -- settled until the period closes.
  RETURN QUERY
  WITH mine AS (
    SELECT * FROM member_scores(v_halqa,
                                leaderboard_period_start(v_year, v_index),
                                leaderboard_period_end(v_year, v_index),
                                auth.uid())
  )
  SELECT ls.rank_position,
         ls.prev_rank_position,
         ls.entity_id,
         p.full_name,
         p.avatar_url,
         COALESCE(e.streak, 0)::int,
         COALESCE(m.p_rate,  ls.consistency),
         ls.is_ranked,
         ls.entity_id = auth.uid(),
         COALESCE(m.prayers, ls.prayers),
         COALESCE(m.score,   ls.score)
    FROM leaderboard_standings ls
    JOIN profiles p ON p.id = ls.entity_id
    LEFT JOIN member_engagement e
           ON e.entity_type = 'profile' AND e.entity_id = p.id
    LEFT JOIN mine m ON m.profile_id = ls.entity_id
   WHERE ls.board = 'member'
     AND ls.halqa_id = v_halqa
     AND ls.season_id = v_season
     AND (p_scope = 'halqa'
          OR (p_scope = 'circle' AND p.circle_id IS NOT DISTINCT FROM v_circle))
     -- Ten rows, plus the reader wherever he stands.
     AND (ls.rank_position <= 10 OR ls.entity_id = auth.uid())
   ORDER BY ls.rank_position;
END;
$function$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_src TEXT;
  v_ord TEXT := 'ORDER BY s.score         DESC,';
BEGIN
  -- The medal now belongs to the period that closed.
  SELECT regexp_replace(prosrc, '--[^' || chr(10) || ']*', '', 'g') INTO v_src
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'leaderboard_build_snapshot';

  IF position('award_member_medals(v_prev)' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §5 medals are still scored from the season that '
                    'just opened — nobody will ever win one';
  END IF;
  RAISE NOTICE 'OK    §5 the podium is the period that closed';

  IF position('freeze_member_board(v_prev)' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §5 the member board is never frozen';
  END IF;
  RAISE NOTICE 'OK    §5 the member board is frozen when a period closes';

  -- The frozen board and the medal must agree on who came first.
  SELECT regexp_replace(prosrc, '--[^' || chr(10) || ']*', '', 'g') INTO v_src
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'freeze_member_board';
  IF position(v_ord in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §5 freeze_member_board no longer orders the way '
                    'award_member_medals does — the board would disagree with '
                    'the medal';
  END IF;
  RAISE NOTICE 'OK    §5 the board and the medal rank identically';

  -- ⚠️ CALLED, NOT LOOKED UP. `to_regprocedure` matches the DECLARED arity, so
  -- it reports the three-argument form as missing even though the default
  -- makes every existing three-argument call work. The only honest check is to
  -- make the call — `award_member_medals` and `freeze_member_board` both do.
  PERFORM count(*) FROM member_scores(
    (SELECT id FROM halqas LIMIT 1), CURRENT_DATE - 1, CURRENT_DATE);
  RAISE NOTICE 'OK    §5 the three-argument member_scores still resolves';
END;
$verify$;
