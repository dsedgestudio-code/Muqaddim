-- ═══════════════════════════════════════════════════════════════════════════
-- 145 · A MEDAL THAT OUTLIVES THE PERIOD
--
-- Run AFTER 144. IDEMPOTENT. Three things, all of them about what survives a
-- crowning:
--
--   1. repairs the Circle Champion title, which has never once been conferred;
--   2. records WHICH CIRCLE won which year, so the board can show a laurel;
--   3. awards gold/silver/bronze to the top three members at every crowning,
--      and remembers the best each person has ever held.
--
-- Owner instruction, 2026-09-06.
--
-- ── ⚠️ 1. THE TITLE THAT COULD NEVER BE CONFERRED ──────────────────────────
-- bugv2.md SQL-03. Patch 124 added three lines to `leaderboard_build_snapshot`
-- so the year boundary would confer 'Circle Champion' on the winning circle's
-- In-Charge. Patch 125 then replaced that whole function — and its own header
-- says it worked "FROM THE DEPLOYED BODY OF 123", naming the wrong
-- predecessor. All three lines went with it.
--
-- Verified live on 2026-09-06 before writing this:
--   `pg_get_functiondef(leaderboard_build_snapshot) LIKE '%confer_circle_champion_title%'`
--     → false
--   `SELECT COUNT(*) FROM member_title_assignments` for that title → 0
--
-- `confer_circle_champion_title(INT)` still exists and is REVOKEd from PUBLIC,
-- anon and authenticated, so the builder was its only possible caller. The
-- title has been unreachable since the day it was written.
--
-- ⚠️ 125's OWN FILE WARNS ABOUT EXACTLY THIS — "this project has already
-- shipped one CREATE OR REPLACE that silently dropped a guard the author had
-- not noticed was there" — in the same paragraph where it did it. So §5 below
-- carries a check that the call is still present, and any future replacement
-- of this function must carry it too.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 WHICH CIRCLE WON WHICH YEAR
--
-- The title goes to a PERSON — the In-Charge — and people move between
-- circles, get replaced, and leave. A laurel on the board is about the CIRCLE,
-- so it needs its own record rather than being reverse-engineered from who
-- happened to hold a title.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS circle_crowns (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  circle_id  UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
  year       INT  NOT NULL,
  crowned_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (circle_id, year)
);

COMMENT ON TABLE circle_crowns IS
  'Circles that finished a year in first place. One row per circle per year; '
  'written by confer_circle_champion_title(). The laurel on the leaderboard '
  'reads this, not member_title_assignments — the title follows the In-Charge, '
  'the laurel belongs to the circle.';

ALTER TABLE circle_crowns ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "crowns_select_all" ON circle_crowns;
-- Public to anyone signed in: a laurel nobody can see is not an honour, and
-- the fact that a circle won a year is already visible in the standings.
CREATE POLICY "crowns_select_all" ON circle_crowns FOR SELECT
  USING (auth.uid() IS NOT NULL);

-- No write policy at all. `confer_circle_champion_title` is SECURITY DEFINER
-- and is the only writer; a client that could insert here could award itself
-- a laurel.
REVOKE ALL ON circle_crowns FROM PUBLIC, anon, authenticated;
GRANT SELECT ON circle_crowns TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 MEDALS
--
-- ⚠️ AWARDED EVERY CROWNING, AND THE PROFILE KEEPS THE BEST. Owner decision,
-- 2026-09-06. One row per person per season is the record of what happened;
-- `best_medal` below is what a profile displays, so a badge earned once is not
-- taken away ten days later by a quieter period.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS member_medals (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_id    UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  season_id     UUID NOT NULL REFERENCES leaderboard_seasons(id) ON DELETE CASCADE,
  -- 1 gold, 2 silver, 3 bronze. Nothing else is a medal.
  rank_position INT  NOT NULL CHECK (rank_position BETWEEN 1 AND 3),
  awarded_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (profile_id, season_id)
);

CREATE INDEX IF NOT EXISTS idx_member_medals_profile
  ON member_medals(profile_id, rank_position);

COMMENT ON TABLE member_medals IS
  'Gold/silver/bronze for the top three members at each crowning. One row per '
  'person per season. A profile shows the BEST rank_position ever held, not '
  'the latest — see member_best_medal().';

ALTER TABLE member_medals ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "medals_select_all" ON member_medals;
-- ⚠️ PUBLIC, AND THAT IS THE OWNER'S DECISION RATHER THAN AN OVERSIGHT. The
-- REVEAL is private — a member sees their own medal and not a broadcast of
-- everybody's, which is why nothing here fans out a notification. The BADGE is
-- public, like every other honour in this app. Points stay private (rule 21)
-- and nothing in this table is a score.
CREATE POLICY "medals_select_all" ON member_medals FOR SELECT
  USING (auth.uid() IS NOT NULL);

REVOKE ALL ON member_medals FROM PUBLIC, anon, authenticated;
GRANT SELECT ON member_medals TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 AWARDING THEM
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_member_medals(p_season UUID)
RETURNS void AS $$
  -- ⚠️ RANK(), NOT ROW_NUMBER(). Two members on the same streak are level, and
  -- ROW_NUMBER would hand one of them silver on a tiebreak the app cannot
  -- explain. RANK gives them both the same medal and skips the next place,
  -- which is what "joint second" means everywhere else in this schema.
  INSERT INTO member_medals (profile_id, season_id, rank_position)
  SELECT r.id, p_season, r.pos
  FROM (
    SELECT p.id,
           RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int AS pos,
           COALESCE(e.streak, 0) AS streak
      FROM profiles p
      LEFT JOIN member_engagement e
             ON e.entity_type = 'profile' AND e.entity_id = p.id
     WHERE p.is_active AND p.role <> 'guest'
  ) r
  -- ⚠️ A STREAK OF ZERO IS NOT A PODIUM. On a fresh org everyone is on zero
  -- and RANK() would make the whole organisation joint first — handing out
  -- gold for having done nothing, permanently, because the profile keeps the
  -- best it ever held.
  WHERE r.pos <= 3 AND r.streak > 0
  ON CONFLICT (profile_id, season_id) DO NOTHING;
$$ LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_member_medals(UUID) FROM PUBLIC, anon, authenticated;

COMMENT ON FUNCTION award_member_medals(UUID) IS
  'Top three active non-guest members by streak, for one season. Called by '
  'leaderboard_build_snapshot() at each crowning. Not granted to any client '
  'role: a member who could call this could award themselves gold.';


-- The best medal a person has ever held, or NULL if they have none.
CREATE OR REPLACE FUNCTION member_best_medal(p_profile UUID)
RETURNS INT AS $$
  SELECT MIN(rank_position)::int FROM member_medals WHERE profile_id = p_profile;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION member_best_medal(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION member_best_medal(UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 THE CROWN GETS RECORDED
--
-- `confer_circle_champion_title` already computes the winning circles; it just
-- never wrote down which circle it was. Restated in full — a CREATE OR REPLACE
-- replaces the whole body, so an omitted branch is lost rather than merely
-- unmentioned, which is the mistake this whole patch exists to repair.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION confer_circle_champion_title(p_year INT)
RETURNS void AS $$
DECLARE
  v_season   UUID;
  v_title_id UUID;
BEGIN
  SELECT id INTO v_title_id FROM ceremonial_titles WHERE name = 'Circle Champion';
  IF v_title_id IS NULL THEN RETURN; END IF;

  -- The LAST season of p_year on the circle board, by period_index — not
  -- closed_at, same ordering 118/123 already use for `v_prev`, since a
  -- backfilled season's closed_at need not match the period it represents.
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = p_year
   ORDER BY period_index DESC LIMIT 1;

  IF v_season IS NULL THEN RETURN; END IF;

  -- NEW IN 145: the circle's own record, for the laurel on the board.
  INSERT INTO circle_crowns (circle_id, year)
  SELECT ls.entity_id, p_year
    FROM leaderboard_standings ls
   WHERE ls.season_id = v_season AND ls.board = 'circle'
     AND ls.is_ranked AND ls.rank_position = 1
  ON CONFLICT (circle_id, year) DO NOTHING;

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
-- §5 THE BUILDER, WITH 124's THREE LINES BACK
--
-- ⚠️ THIS IS 125's DEPLOYED BODY, READ OUT OF THE LIVE CATALOGUE ON
-- 2026-09-06, plus 124's three lines in their original positions and one new
-- call. Everything else is byte-for-byte what is running: the UTC TimeZone
-- pin, `programs_held`/`attendances`/`active_members`, the pocket board, the
-- ON-CONFLICT race resolution and `award_circle_leaderboard_achievements`.
--
-- If you replace this function again, COPY THE FOUR MARKED LINES FORWARD. That
-- instruction is what 125 did not follow, and §6 checks it rather than
-- trusting it.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION leaderboard_build_snapshot()
RETURNS UUID AS $$
DECLARE
  v_year      INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index     INT  := leaderboard_period_index(CURRENT_DATE);
  v_season    UUID;
  v_prev      UUID;
  v_prev_year INT;               -- ⚠️ 124, RESTORED — carry this forward
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  -- The season immediately before this one, for prev_rank_position. Ordering
  -- by (year, period_index) rather than closed_at: a backfilled season would
  -- have a closed_at later than the period it represents.
  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  SELECT year INTO v_prev_year FROM leaderboard_seasons WHERE id = v_prev;
                                 -- ⚠️ 124, RESTORED — carry this forward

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

  -- ⚠️ 124, RESTORED — carry this forward. The first snapshot of a new YEAR is
  -- the moment the previous year is finally over, and the only moment the
  -- champion can be known. Miss it and the title can never be conferred at
  -- all, which is exactly what happened between 125 and 145.
  IF v_prev_year IS NOT NULL AND v_prev_year < v_year THEN
    PERFORM confer_circle_champion_title(v_prev_year);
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

  -- ⚠️ 145 — carry this forward too. The same moment decides the members'
  -- podium. The member board is live rather than sealed, so this is the only
  -- point at which "who was top three" is a fact rather than a moving number.
  PERFORM award_member_medals(v_season);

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
   SET "TimeZone" = 'UTC';


-- ═══════════════════════════════════════════════════════════════════════════
-- §6 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ 124 HAD THIS CHECK AND IT PASSED, THEN WAS NEVER RE-RUN. It is repeated
-- here so a future replacement is caught by the patch that makes it.
SELECT '§5 the builder confers the champion title again' AS check,
       CASE WHEN pg_get_functiondef(oid) LIKE '%confer_circle_champion_title(v_prev_year)%'
            THEN 'OK' ELSE 'FAIL — 125''s regression is back' END AS status
FROM pg_proc WHERE proname = 'leaderboard_build_snapshot';

SELECT '§5 and it awards member medals' AS check,
       CASE WHEN pg_get_functiondef(oid) LIKE '%award_member_medals(v_season)%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'leaderboard_build_snapshot';

-- ⚠️ AND THAT NOTHING ELSE WAS DROPPED WHILE PUTTING THEM BACK — the exact
-- failure mode being repaired.
SELECT '§5 everything 125 added survived the replacement' AS check,
       CASE WHEN pg_get_functiondef(oid) LIKE '%programs_held%'
             AND pg_get_functiondef(oid) LIKE '%award_circle_leaderboard_achievements%'
             AND pg_get_functiondef(oid) LIKE '%leaderboard_pocket_scores%'
             AND pg_get_functiondef(oid) LIKE '%TimeZone%'
            THEN 'OK' ELSE 'FAIL — this patch dropped something itself' END AS status
FROM pg_proc WHERE proname = 'leaderboard_build_snapshot';

SELECT '§1/§2 the two tables are closed to writers' AS check,
       CASE WHEN NOT has_table_privilege('authenticated', 'circle_crowns', 'INSERT')
             AND NOT has_table_privilege('authenticated', 'member_medals', 'INSERT')
             AND has_table_privilege('authenticated', 'circle_crowns', 'SELECT')
             AND has_table_privilege('authenticated', 'member_medals', 'SELECT')
            THEN 'OK' ELSE 'FAIL — a member could award themselves' END AS status;

SELECT '§3 awarding is not callable by a client' AS check,
       CASE WHEN NOT has_function_privilege('authenticated',
              (SELECT oid FROM pg_proc WHERE proname='award_member_medals'), 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

DO $verify$
DECLARE
  v_season UUID;
  v_n      INT;
  v_zero   INT;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;
  IF v_season IS NULL THEN
    RAISE NOTICE 'SKIP §3 no season exists yet to award against';
    RETURN;
  END IF;

  PERFORM award_member_medals(v_season);
  SELECT COUNT(*) INTO v_n FROM member_medals WHERE season_id = v_season;
  RAISE NOTICE 'OK   §3 awarding ran; % medal(s) for the latest season', v_n;

  -- ⚠️ THE CHECK THAT MATTERS ON A QUIET ORG: nobody on a zero streak may
  -- hold a medal, or a fresh organisation crowns everybody at once and the
  -- badge means nothing for ever after.
  SELECT COUNT(*) INTO v_zero
    FROM member_medals m
    LEFT JOIN member_engagement e
           ON e.entity_type='profile' AND e.entity_id = m.profile_id
   WHERE COALESCE(e.streak, 0) = 0;
  IF v_zero = 0 THEN
    RAISE NOTICE 'OK   §3 no medal was awarded for a streak of zero';
  ELSE
    RAISE NOTICE 'FAIL §3 % medal(s) sit on a zero streak', v_zero;
  END IF;

  -- Idempotent: running the same season twice must not duplicate.
  PERFORM award_member_medals(v_season);
  SELECT COUNT(*) INTO v_zero FROM member_medals WHERE season_id = v_season;
  IF v_zero = v_n THEN
    RAISE NOTICE 'OK   §3 awarding twice changes nothing';
  ELSE
    RAISE NOTICE 'FAIL §3 a second run added % more', v_zero - v_n;
  END IF;
END
$verify$;
