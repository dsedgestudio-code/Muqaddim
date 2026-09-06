-- ═══════════════════════════════════════════════════════════════════════════
-- 148 · HOW MANY OF EACH
--
-- Run AFTER 147. IDEMPOTENT. One function: the medals a person holds, counted
-- per tier.
--
-- ── WHY COUNTS AND NOT A LIST ──────────────────────────────────────────────
-- Owner instruction, 2026-09-06: a member who places in three separate
-- crownings should not get three badges stacked on their profile. "Instead of
-- just spamming badges, it will be given as badge one, two, three combined —
-- so the badge will be there and then three."
--
-- And when the medals differ, each tier is counted on its own line: gold ×1,
-- silver ×2. Rolling them into one number under the best badge would show a
-- gold with ×3 beside it and claim three golds.
--
-- ⚠️ THIS REPLACES "BEST MEDAL" AS THE THING A PROFILE SHOWS, and does not
-- remove it. `member_standing_detail.best_medal` still drives the single badge
-- on a leaderboard ROW, where there is room for one mark and no room for a
-- tally. The profile has room for the tally, so it gets the truth.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS member_medal_counts(UUID);
CREATE FUNCTION member_medal_counts(p_profile UUID)
RETURNS TABLE (rank_position INT, medals INT) AS $$
  SELECT m.rank_position, COUNT(*)::int
    FROM member_medals m
   WHERE m.profile_id = p_profile
   GROUP BY m.rank_position
   -- Gold first, then silver, then bronze — the order they are read in.
   ORDER BY m.rank_position;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION member_medal_counts(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION member_medal_counts(UUID) TO authenticated;

COMMENT ON FUNCTION member_medal_counts(UUID) IS
  'One row per medal tier a member holds, with how many times they won it. '
  'Gold, then silver, then bronze; tiers never won are absent rather than '
  'returned as zero.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 closed to anon, open to members' AS check,
       CASE WHEN NOT has_function_privilege('anon',
              (SELECT oid FROM pg_proc WHERE proname='member_medal_counts'), 'EXECUTE')
             AND has_function_privilege('authenticated',
              (SELECT oid FROM pg_proc WHERE proname='member_medal_counts'), 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

DO $verify$
DECLARE
  v_who    UUID;
  v_season UUID;
  v_line   TEXT;
  v_total  INT;
  v_actual INT;
BEGIN
  SELECT profile_id INTO v_who FROM member_medals
   WHERE rank_position = 1 LIMIT 1;
  IF v_who IS NULL THEN
    RAISE NOTICE 'SKIP §2 nobody holds a medal yet';
    RETURN;
  END IF;

  -- ⚠️ MANUFACTURE A MIXED HOLDING, because the live data has one medal each
  -- and would prove nothing about the case this function exists for.
  --
  -- ⚠️ IT NEEDS A SECOND SEASON, AND THE FIRST ATTEMPT DID NOT CREATE ONE. It
  -- inserted a silver against the only existing season, where the same person
  -- already held gold — so `ON CONFLICT (profile_id, season_id)` UPDATED the
  -- gold into a silver instead of adding to it, and the check reported "2×1"
  -- while proving nothing about mixed holdings at all. A person cannot hold
  -- two medals in one period by construction; the tally only means anything
  -- across periods.
  INSERT INTO leaderboard_seasons (year, period_index, opens_on)
  VALUES (1900, 0, DATE '1900-01-01')
  ON CONFLICT (year, period_index) DO NOTHING
  RETURNING id INTO v_season;

  IF v_season IS NULL THEN
    SELECT id INTO v_season FROM leaderboard_seasons
     WHERE year = 1900 AND period_index = 0;
  END IF;

  INSERT INTO member_medals (profile_id, season_id, rank_position)
  VALUES (v_who, v_season, 2)
  ON CONFLICT (profile_id, season_id) DO UPDATE SET rank_position = 2;

  SELECT string_agg(rank_position || '×' || medals, ', ' ORDER BY rank_position)
    INTO v_line FROM member_medal_counts(v_who);
  RAISE NOTICE 'OK   §2 a mixed holding reads as: %', v_line;

  SELECT COALESCE(SUM(medals), 0) INTO v_total FROM member_medal_counts(v_who);
  SELECT COUNT(*) INTO v_actual FROM member_medals WHERE profile_id = v_who;
  IF v_total = v_actual THEN
    RAISE NOTICE 'OK   §2 the counts add up to the medals actually held (%)',
                 v_actual;
  ELSE
    RAISE NOTICE 'FAIL §2 counts total % but % medals exist', v_total, v_actual;
  END IF;

  -- ⚠️ A TIER NEVER WON MUST BE ABSENT, NOT ZERO. The profile draws one row
  -- per returned tier, so a zero row would put an empty bronze badge on
  -- somebody who has never placed third.
  IF NOT EXISTS (SELECT 1 FROM member_medal_counts(v_who) WHERE medals = 0) THEN
    RAISE NOTICE 'OK   §2 unwon tiers are absent rather than zero';
  ELSE
    RAISE NOTICE 'FAIL §2 a zero row would draw an unearned badge';
  END IF;

  -- ⚠️ THE SYNTHETIC SEASON GOES TOO, and it must go before the medals are
  -- re-awarded: leaving a year-1900 season behind would make it the earliest
  -- season in the table, and `confer_circle_champion_title` resolves a year's
  -- last season by period_index — a stray row is a landmine in a function
  -- nobody will think to look at.
  DELETE FROM member_medals WHERE season_id = v_season;
  DELETE FROM leaderboard_seasons WHERE year = 1900 AND period_index = 0;

  SELECT COUNT(*) INTO v_total FROM member_medals WHERE profile_id = v_who;
  IF v_total = 1 THEN
    RAISE NOTICE 'OK   §2 the test medal and its season are gone';
  ELSE
    RAISE NOTICE 'FAIL §2 cleanup left % medal(s) behind', v_total;
  END IF;
END
$verify$;
