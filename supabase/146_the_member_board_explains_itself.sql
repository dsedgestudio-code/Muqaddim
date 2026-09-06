-- ═══════════════════════════════════════════════════════════════════════════
-- 146 · THE MEMBER BOARD EXPLAINS ITSELF
--
-- Run AFTER 145. IDEMPOTENT. Three things the members board needed and the
-- circle board already had:
--
--   1. a breakdown behind each person, so a plinth can be tapped;
--   2. a length — top ten, rather than everybody;
--   3. the decorations 145 started recording, in one call.
--
-- Owner instruction, 2026-09-06.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE BREAKDOWN BEHIND ONE PERSON
--
-- ⚠️ A SEPARATE FUNCTION, NOT `leaderboard_standing_detail`. That one explains
-- a SEALED SNAPSHOT — it reads `leaderboard_standings` for the season and
-- raises 22023 on 'member' deliberately, because the member board is live and
-- a member has no snapshot row to explain. The figures here are current by
-- definition, which is the whole difference between the two boards.
--
-- ⚠️ SECURITY DEFINER BECAUSE `att_select_scoped` STOPS A MEMBER READING
-- ANOTHER MEMBER'S ATTENDANCE, and rightly. This deliberately widens what one
-- member learns about another by exactly two figures — longest streak and
-- programmes attended — on top of the name and current streak the board
-- already shows everybody. Owner decision, 2026-09-06.
--
-- ⚠️ AND NOT ONE FIGURE MORE. No `necki_points` — rule 21 keeps points
-- private "always, including from the person who earned them", and this
-- function is exactly the kind of place that rule exists to stop. No prayer
-- data: `prayer_log` is private to its owner and says so on the screen that
-- writes it.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS member_standing_detail(UUID);
CREATE FUNCTION member_standing_detail(p_profile UUID)
RETURNS TABLE (
  display_name        TEXT,
  avatar_url          TEXT,
  streak              INT,
  longest_streak      INT,
  programs_attended   INT,
  best_medal          INT
) AS $$
  SELECT
    p.full_name,
    p.avatar_url,
    COALESCE(e.streak, 0)::int,
    COALESCE(e.longest_streak, 0)::int,
    (SELECT COUNT(*)::int FROM attendance_records ar
      WHERE ar.entity_type = 'profile' AND ar.entity_id = p.id),
    (SELECT MIN(m.rank_position)::int FROM member_medals m
      WHERE m.profile_id = p.id)
  FROM profiles p
  LEFT JOIN member_engagement e
         ON e.entity_type = 'profile' AND e.entity_id = p.id
  -- Guests are not on the board (139) and so have nothing to explain.
  WHERE p.id = p_profile AND p.is_active AND p.role <> 'guest';
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION member_standing_detail(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION member_standing_detail(UUID) TO authenticated;

COMMENT ON FUNCTION member_standing_detail(UUID) IS
  'Current streak, best streak, programmes attended and best medal for one '
  'member. Deliberately readable for ANY member, unlike the underlying '
  'attendance rows. Never returns points (rule 21) or prayer data.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE DECORATIONS
--
-- One call rather than a column added to the three board RPCs: widening a
-- `RETURNS TABLE` changes `LeaderboardStanding`, which is shared by all three
-- boards and by the reveal, the podium and two goldens. A separate lookup the
-- UI joins in memory costs one round trip for at most a dozen rows.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS leaderboard_decorations();
CREATE FUNCTION leaderboard_decorations()
RETURNS TABLE (entity_id UUID, decoration TEXT) AS $$
  -- Circles that have ever finished a year first.
  SELECT DISTINCT c.circle_id, 'crown'::text FROM circle_crowns c
  UNION ALL
  -- Each member's BEST medal ever, not their latest. Owner decision: a badge
  -- earned once is not taken away ten days later by a quieter period.
  SELECT m.profile_id,
         CASE MIN(m.rank_position)
           WHEN 1 THEN 'gold' WHEN 2 THEN 'silver' ELSE 'bronze'
         END
    FROM member_medals m
   GROUP BY m.profile_id;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_decorations() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_decorations() TO authenticated;

COMMENT ON FUNCTION leaderboard_decorations() IS
  'Persistent honours to draw on the boards: crown for a circle that has won '
  'a year, gold/silver/bronze for a member''s best medal ever. Keyed by '
  'entity_id so one lookup serves every board.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 TOP TEN, PLUS YOU
--
-- ⚠️ THE CALLER'S OWN ROW IS APPENDED WHEN THEY MISS THE CUT, and that is not
-- a nicety. Patch 139 widened this board from "your circle" (five to fifteen
-- people, so everyone was on it) to "the whole organisation" for anyone
-- without a circle. Cutting that to ten without an exception would mean a
-- member ranked eleventh opens the board and sees ten strangers and no sign
-- of themselves — the board would have stopped being about them at exactly
-- the moment they most needed it to say where they stood.
--
-- Everything else is patch 139 unchanged: the circle branch, the guest
-- exclusion, and the CASE that widens to the organisation for a caller with
-- no circle.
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
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid()),
  ranked AS (
    SELECT
      RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int AS pos,
      p.id,
      p.full_name,
      p.avatar_url,
      COALESCE(e.streak, 0)::int AS streak,
      p.id = auth.uid() AS mine
    FROM profiles p
    LEFT JOIN member_engagement e
           ON e.entity_type = 'profile' AND e.entity_id = p.id
    WHERE p.is_active
      AND p.role <> 'guest'
      AND CASE
            WHEN (SELECT circle_id FROM me) IS NOT NULL
              THEN p.circle_id = (SELECT circle_id FROM me)
            ELSE TRUE
          END
  )
  SELECT r.pos, NULL::int, r.id, r.full_name, r.avatar_url,
         r.streak, 0::numeric, TRUE, r.mine
    FROM ranked r
   -- ⚠️ `pos <= 10` CAN RETURN MORE THAN TEN ROWS, and that is correct. RANK()
   -- gives tied streaks the same position, so six people level on second place
   -- are all second. Cutting the list at ten ROWS would drop some of them and
   -- leave the board showing a tie with a member missing.
   WHERE r.pos <= 10 OR r.mine
   ORDER BY r.pos, r.full_name;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_members() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_members() TO authenticated;

COMMENT ON FUNCTION leaderboard_members() IS
  'The top ten by current streak, plus the caller''s own row when they are '
  'outside it. Scoped to the caller''s circle, or to the whole organisation '
  'when they have none (patch 139). Live, not sealed.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1/§2 both are closed to anon and open to members' AS check,
       CASE WHEN NOT has_function_privilege('anon',
              (SELECT oid FROM pg_proc WHERE proname='member_standing_detail'), 'EXECUTE')
             AND has_function_privilege('authenticated',
              (SELECT oid FROM pg_proc WHERE proname='member_standing_detail'), 'EXECUTE')
             AND NOT has_function_privilege('anon',
              (SELECT oid FROM pg_proc WHERE proname='leaderboard_decorations'), 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

-- ⚠️ RULE 21, ENFORCED IN THE RETURN TYPE. The surest way to leak points is a
-- helpful column added later; this fails the moment one appears.
--
-- ⚠️ READ VIA `pg_get_function_result`, NOT `pg_type`/`pg_attribute`. A
-- function declared `RETURNS TABLE(...)` has `prorettype = record`, which has
-- no composite type and therefore no rows in `pg_attribute` — so the obvious
-- join finds NOTHING and the check passes because it examined nothing at all.
-- It did exactly that when first written here, and reported OK with a null
-- column list, which is the shape of a check that passes for the wrong reason.
SELECT '§1 the detail cannot return points' AS check,
       pg_get_function_result(oid) AS returns,
       CASE WHEN pg_get_function_result(oid) NOT ILIKE '%point%'
             AND pg_get_function_result(oid) NOT ILIKE '%score%'
             -- and prove the lookup actually found the signature
             AND pg_get_function_result(oid) ILIKE '%streak%'
            THEN 'OK' ELSE 'FAIL — rule 21, or the check read nothing' END AS status
FROM pg_proc WHERE proname = 'member_standing_detail';

DO $verify$
DECLARE
  v_top    UUID;
  v_bottom UUID;
  v_rows   INT;
  v_mine   INT;
  v_det    RECORD;
  v_total  INT;
BEGIN
  SELECT COUNT(*) INTO v_total FROM profiles
   WHERE is_active AND role <> 'guest';

  SELECT p.id INTO v_top FROM profiles p
    LEFT JOIN member_engagement e ON e.entity_type='profile' AND e.entity_id=p.id
   WHERE p.is_active AND p.role <> 'guest' AND p.circle_id IS NULL
   ORDER BY COALESCE(e.streak,0) DESC LIMIT 1;

  -- Somebody with no circle, so they get the org-wide board, and the WORST
  -- streak — the person most likely to be outside the top ten.
  SELECT p.id INTO v_bottom FROM profiles p
    LEFT JOIN member_engagement e ON e.entity_type='profile' AND e.entity_id=p.id
   WHERE p.is_active AND p.role <> 'guest' AND p.circle_id IS NULL
   ORDER BY COALESCE(e.streak,0) ASC LIMIT 1;

  IF v_bottom IS NULL THEN
    RAISE NOTICE 'SKIP §3 nobody without a circle to test the org board with';
  ELSE
    PERFORM set_config('request.jwt.claims',
                       json_build_object('sub', v_bottom)::text, TRUE);
    SELECT COUNT(*) INTO v_rows FROM leaderboard_members();
    SELECT COUNT(*) INTO v_mine FROM leaderboard_members() WHERE is_mine;

    IF v_rows < v_total THEN
      RAISE NOTICE 'OK   §3 the board is % of % people, not everybody',
                   v_rows, v_total;
    ELSE
      RAISE NOTICE 'NOTE §3 % people total, so the top ten is everyone', v_total;
    END IF;

    -- ⚠️ THE POINT OF THE WHOLE SECTION.
    IF v_mine = 1 THEN
      RAISE NOTICE 'OK   §3 the caller can see their own row';
    ELSE
      RAISE NOTICE 'FAIL §3 the caller is missing from their own board';
    END IF;
    PERFORM set_config('request.jwt.claims', '', TRUE);
  END IF;

  -- ── The breakdown reads somebody ELSE, which is the widening ────────────
  --
  -- ⚠️ PICK THE OTHER PERSON EXPLICITLY. `v_top` and `v_bottom` were both
  -- chosen from "no circle", and on this org that is one single account — so
  -- the first version of this check silently skipped itself and printed
  -- nothing at all, which reads exactly like a pass.
  SELECT p.id INTO v_top FROM profiles p
    LEFT JOIN member_engagement e ON e.entity_type='profile' AND e.entity_id=p.id
   WHERE p.is_active AND p.role <> 'guest' AND p.id <> COALESCE(v_bottom, p.id)
   ORDER BY COALESCE(e.streak,0) DESC LIMIT 1;

  IF v_top IS NULL OR v_bottom IS NULL OR v_top = v_bottom THEN
    RAISE NOTICE 'FAIL §1 could not find two different members to test with';
  ELSE
    PERFORM set_config('request.jwt.claims',
                       json_build_object('sub', v_bottom)::text, TRUE);
    SELECT * INTO v_det FROM member_standing_detail(v_top);
    IF v_det.display_name IS NOT NULL THEN
      RAISE NOTICE 'OK   §1 a member can read %''s breakdown (% attended, best medal %)',
                   v_det.display_name, v_det.programs_attended,
                   COALESCE(v_det.best_medal::text, 'none');
    ELSE
      RAISE NOTICE 'FAIL §1 the breakdown came back empty';
    END IF;
    PERFORM set_config('request.jwt.claims', '', TRUE);
  END IF;

  -- ── Decorations ─────────────────────────────────────────────────────────
  SELECT COUNT(*) INTO v_rows FROM leaderboard_decorations();
  RAISE NOTICE 'OK   §2 % decoration(s) to draw', v_rows;
END
$verify$;
