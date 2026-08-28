-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — BUILD_10 MEMBER + GAMIFICATION
--
-- Run AFTER 99c_finance_can_log.sql. IDEMPOTENT. Seeds six rows, replaces one
-- function, adds two, adds one policy, tightens one. No columns, no drops.
--
-- WHAT BUILD_10 NEEDED THAT DID NOT EXIST
--
--   §1  The `achievements` catalogue was EMPTY. 00_schema PART 8 seeds
--       donation_types and ceremonial_titles and stops there, so every
--       achievement query returned [] and no badge could ever be shown.
--
--   §2  `member_achievements` had exactly one policy — `member_ach_select_own`,
--       a SELECT. With RLS on and no INSERT policy, awarding was DENY ALL for
--       everyone including Nazim. Nothing could ever be earned.
--
--       The fix is deliberately NOT an insert policy. BUILD_10 says
--       achievements are "auto-earned (no Nazim approval needed)", and a client
--       write path means a member can award themselves — the same reasoning
--       that keeps `member_engagement` write-free (99 §6.4). Awards are made
--       inside `recalculate_engagement()`, which already runs SECURITY DEFINER
--       from the attendance trigger. No client can insert here, and none needs
--       to.
--
--   §3  A regular member cannot read anyone else's `member_engagement` row —
--       `eng_select_policy` allows only their own, or staff. So the circle
--       leaderboard was unbuildable from the client. §3 adds a function that
--       returns rank, name and streak, and CANNOT return necki_points because
--       the column is not in its return type.
--
--   §4  A regular member could not SELECT `programs` AT ALL. Every
--       `prog_select_*` policy requires an In-Charge flag, so BUILD_10's
--       "UPCOMING — next program" had no data behind it.
--
--   §5  `wall_insert` let ANY member post to their circle's wall. BUILD_10:
--       "Cannot post (only Circle IC and Nazim can post)". Hiding the button
--       is not enforcement.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE ACHIEVEMENT CATALOGUE
--
-- The six from BUILD_10. `code` is UNIQUE and is what the award logic keys on,
-- so ON CONFLICT makes this re-runnable and lets the names be edited later
-- without breaking anything.
--
-- is_major drives the celebration: true → full-screen overlay, false → top
-- banner. Only 25 and 50 are major; a banner every third program would make
-- the milestone ones mean nothing.
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO achievements (code, name, description, icon, points, is_major) VALUES
  ('first_program', 'First Step',
   'Attended your first program', 'footprint', 10, FALSE),
  ('streak_3', 'Three in a Row',
   'Attended three programs in a row', 'local_fire_department', 25, FALSE),
  ('streak_10', 'Ten Strong',
   'Attended ten programs in a row', 'whatshot', 75, FALSE),
  ('streak_25', 'Twenty-Five',
   'Twenty-five programs without missing one', 'military_tech', 200, TRUE),
  ('streak_50', 'Fifty',
   'Fifty programs without missing one', 'workspace_premium', 500, TRUE),
  ('perfect_month', 'Perfect Month',
   'Attended every program held in a calendar month', 'calendar_month', 100, FALSE)
ON CONFLICT (code) DO UPDATE SET
  name        = EXCLUDED.name,
  description = EXCLUDED.description,
  icon        = EXCLUDED.icon,
  points      = EXCLUDED.points,
  is_major    = EXCLUDED.is_major;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  AUTO-AWARDING
-- ═══════════════════════════════════════════════════════════════════════════

-- Grant one achievement, once. The UNIQUE (entity_type, entity_id,
-- achievement_id) makes re-awarding a no-op, so callers need no guard.
--
-- Not granted to any client role: this is called only from
-- recalculate_engagement(), which the attendance trigger owns.
CREATE OR REPLACE FUNCTION award_achievement(
  p_entity_type TEXT,
  p_entity_id   UUID,
  p_code        TEXT
) RETURNS VOID AS $$
  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT p_entity_type, p_entity_id, a.id
    FROM achievements a WHERE a.code = p_code
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
$$ LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_achievement(TEXT, UUID, TEXT)
  FROM PUBLIC, anon, authenticated;


-- Recompute streaks, then award anything newly earned.
--
-- REPLACES 99 §1.5. The streak half is unchanged, including the 14-day grace
-- (`prev_date - rec.held_on <= 14`) that BUILD_10 asks for — a gap longer than
-- a fortnight with no program PAUSES a streak rather than breaking it, because
-- the member did not miss anything that happened.
--
-- Achievements are awarded off `max_streak`, not `current_streak`: earning is
-- permanent. Breaking a streak lowers the number on the dashboard, it does not
-- take a badge back.
CREATE OR REPLACE FUNCTION recalculate_engagement(
  p_entity_type TEXT,
  p_entity_id   UUID
) RETURNS VOID AS $$
DECLARE
  current_streak INT  := 0;
  max_streak     INT  := 0;
  prev_date      DATE := NULL;
  rec            RECORD;
  v_total        INT;
  v_last         DATE;
  v_scope_circle UUID;
  v_scope_pocket UUID;
  v_held         INT;
  v_attended     INT;
BEGIN
  FOR rec IN
    SELECT p.held_on
      FROM attendance_records ar
      JOIN programs p ON p.id = ar.program_id
     WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id
     ORDER BY p.held_on DESC
  LOOP
    IF prev_date IS NULL OR prev_date - rec.held_on <= 14 THEN
      current_streak := current_streak + 1;
      IF current_streak > max_streak THEN max_streak := current_streak; END IF;
    ELSE
      EXIT;
    END IF;
    prev_date := rec.held_on;
  END LOOP;

  SELECT COUNT(*), MAX(p.held_on) INTO v_total, v_last
    FROM attendance_records ar
    JOIN programs p ON p.id = ar.program_id
   WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id;

  INSERT INTO member_engagement (entity_type, entity_id, streak, longest_streak, last_attended)
  VALUES (p_entity_type, p_entity_id, current_streak, max_streak, v_last)
  ON CONFLICT (entity_type, entity_id) DO UPDATE SET
    streak         = EXCLUDED.streak,
    longest_streak = GREATEST(member_engagement.longest_streak, EXCLUDED.longest_streak),
    last_attended  = EXCLUDED.last_attended,
    updated_at     = NOW();

  -- ── Awards ───────────────────────────────────────────────────────────────
  IF v_total >= 1  THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'first_program'); END IF;
  IF max_streak >= 3  THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_3');  END IF;
  IF max_streak >= 10 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_10'); END IF;
  IF max_streak >= 25 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_25'); END IF;
  IF max_streak >= 50 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_50'); END IF;

  -- Perfect Month: every program HELD IN THEIR OWN SCOPE that month, attended.
  -- Scope matters — a circle member is not absent from a pocket's program, and
  -- counting those would make the badge unearnable.
  IF v_last IS NOT NULL THEN
    IF p_entity_type = 'profile' THEN
      SELECT circle_id INTO v_scope_circle FROM profiles WHERE id = p_entity_id;
    ELSE
      SELECT pocket_id INTO v_scope_pocket FROM org_members WHERE id = p_entity_id;
    END IF;

    SELECT COUNT(*) INTO v_held
      FROM programs p
     WHERE date_trunc('month', p.held_on) = date_trunc('month', v_last)
       AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
         OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

    SELECT COUNT(*) INTO v_attended
      FROM attendance_records ar
      JOIN programs p ON p.id = ar.program_id
     WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id
       AND date_trunc('month', p.held_on) = date_trunc('month', v_last)
       AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
         OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

    -- v_held > 1 deliberately: a month with a single program is not a
    -- "perfect month", it is one program, and first_program already covers it.
    IF v_held > 1 AND v_attended = v_held THEN
      PERFORM award_achievement(p_entity_type, p_entity_id, 'perfect_month');
    END IF;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION recalculate_engagement(TEXT, UUID)
  FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE LEADERBOARD
--
-- CLAUDE.md rule 21: Necki points are always private; the leaderboard shows
-- rank and streak only. That is enforced by the RETURN TYPE here, not by the
-- caller remembering to omit a column — there is no way to select points
-- through this function.
--
-- SECURITY DEFINER because a regular member cannot read another member's
-- engagement row and should not be able to. They get exactly this projection,
-- for exactly their own circle, and nothing else.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS circle_leaderboard();
CREATE FUNCTION circle_leaderboard()
RETURNS TABLE (position INT, full_name TEXT, streak INT, is_me BOOLEAN) AS $$
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid())
  SELECT
    RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int,
    p.full_name,
    COALESCE(e.streak, 0)::int,
    p.id = auth.uid()
  FROM profiles p
  LEFT JOIN member_engagement e
         ON e.entity_type = 'profile' AND e.entity_id = p.id
  WHERE p.circle_id = (SELECT circle_id FROM me)
    AND p.circle_id IS NOT NULL
    AND p.is_active
  ORDER BY COALESCE(e.streak, 0) DESC, p.full_name;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION circle_leaderboard() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION circle_leaderboard() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  A MEMBER MAY SEE THEIR OWN CIRCLE'S PROGRAMS
--
-- Read only, own circle only. Needed for BUILD_10's "UPCOMING" section and for
-- a member to make sense of their own streak — a streak computed from programs
-- they cannot see is a number with no explanation behind it.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "prog_select_member" ON programs;
CREATE POLICY "prog_select_member" ON programs FOR SELECT USING (
  circle_id IS NOT NULL AND circle_id = my_circle_id()
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  CIRCLE WALLS ARE READ-ONLY FOR ORDINARY MEMBERS
--
-- Was: `wall_type = 'circle' AND circle_id = my_circle_id()` — and
-- my_circle_id() reads profiles.circle_id for ANY profile, so every circle
-- member could post. BUILD_10 says the circle wall is read-only for them.
--
-- Pocket walls are left exactly as they were: BUILD_09 does not restrict them,
-- and quietly changing that here would be a second decision smuggled into a
-- patch about something else.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "wall_insert" ON wall_posts;
CREATE POLICY "wall_insert" ON wall_posts FOR INSERT WITH CHECK (
  posted_by = auth.uid() AND (
    is_nazim()
    OR (wall_type = 'circle'
        AND is_circle_incharge() AND circle_id = my_circle_id())
    OR (wall_type = 'pocket' AND (
          is_bazm_incharge()
       OR pocket_id = my_pocket_id()
       OR pocket_id IN (SELECT pocket_id FROM org_members WHERE profile_id = auth.uid())))
  )
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §6  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- All six achievements, two of them major.
SELECT 'achievement catalogue' AS check, COUNT(*) AS rows,
       COUNT(*) FILTER (WHERE is_major) AS major,
       CASE WHEN COUNT(*) = 6 AND COUNT(*) FILTER (WHERE is_major) = 2
            THEN 'OK' ELSE 'FAIL' END AS status
FROM achievements;

-- No client role may award an achievement or run the recalculation.
SELECT proname,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       CASE WHEN has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('award_achievement', 'recalculate_engagement')
ORDER BY proname;

-- member_achievements must still have NO insert policy — awards are server-side.
SELECT 'member_achievements has no write policy' AS check,
       COUNT(*) FILTER (WHERE cmd <> 'SELECT') AS write_policies,
       CASE WHEN COUNT(*) FILTER (WHERE cmd <> 'SELECT') = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'member_achievements';

-- The leaderboard must be callable, and must not expose points.
SELECT 'circle_leaderboard hides necki_points' AS check,
       pg_get_function_result(oid) AS returns,
       CASE WHEN pg_get_function_result(oid) LIKE '%necki%'
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc WHERE proname = 'circle_leaderboard';

-- A member can now read their circle's programs.
SELECT 'prog_select_member exists' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'programs'
  AND policyname = 'prog_select_member';

-- ...and can no longer post to the circle wall.
SELECT 'circle wall is IC-only' AS check,
       CASE WHEN pg_get_expr(polwithcheck, polrelid) LIKE '%is_circle_incharge%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'wall_posts'::regclass AND polname = 'wall_insert';
