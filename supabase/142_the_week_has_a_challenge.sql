-- ═══════════════════════════════════════════════════════════════════════════
-- 142 · THE WEEK HAS A CHALLENGE
--
-- Run AFTER 141. IDEMPOTENT. Makes `weekly_challenges` a working feature: the
-- Nazim sets one goal for the week, everyone sees it, and progress is counted
-- from attendance that is already being recorded.
--
-- ── ⚠️ THE TABLE HAS BEEN DENY-ALL SINCE THE SCHEMA WAS WRITTEN ────────────
-- `00_schema.sql` creates it, enables RLS on it, and leaves both policies
-- COMMENTED OUT at :1073-1074. RLS with zero policies is deny-all, so no
-- client role has ever been able to read or write a single row. `99` then
-- grants `authenticated` full DML on it, which RLS refuses. Nothing in `lib/`
-- has ever referenced it — no model, no provider, no screen, no column name.
-- It is bugv2.md SQL-10, whose recommendation was to drop it.
--
-- Owner instruction, 2026-09-05: wire it up instead, scored on attendance,
-- set by the Nazim, seen by everyone.
--
-- ── ⚠️ `reward_points` IS DROPPED, AND THAT IS NOT TIDYING ─────────────────
-- Rule 21 keeps `necki_points` private "always, including from the person who
-- earned them" (`member_profile_screen.dart`). The three leaderboard RPCs have
-- no points column, `LeaderboardStanding` has no points field and
-- `LeaderboardDetail` has no score field — all so that a points value is
-- UNREPRESENTABLE rather than merely unshown.
--
-- A challenge advertising "50 points" would be the first place in the app to
-- display one. Leaving the column in place and agreeing not to read it is
-- precisely the "the caller is supposed to remember" posture this codebase
-- rejects everywhere else, so the column goes. It holds no data — the table
-- has never had a row.
--
-- ── WHAT `target` COUNTS ───────────────────────────────────────────────────
-- The column was a bare integer with nothing anywhere saying what it measured,
-- which is half of why the feature could never have worked. It now means one
-- thing and the comment says so: programmes attended inside the week.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE SHAPE
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE weekly_challenges DROP COLUMN IF EXISTS reward_points;

ALTER TABLE weekly_challenges
  ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES profiles(id),
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now();

COMMENT ON COLUMN weekly_challenges.target IS
  'How many programmes a person must be marked present at, between week_start '
  'and week_end inclusive, to complete the challenge. Counted from '
  'attendance_records — there is nothing extra for anyone to record.';

ALTER TABLE weekly_challenges DROP CONSTRAINT IF EXISTS wc_target_positive;
ALTER TABLE weekly_challenges ADD CONSTRAINT wc_target_positive
  CHECK (target > 0);

ALTER TABLE weekly_challenges DROP CONSTRAINT IF EXISTS wc_week_ordered;
ALTER TABLE weekly_challenges ADD CONSTRAINT wc_week_ordered
  CHECK (week_end >= week_start);

-- ⚠️ NO TWO CHALLENGES MAY OVERLAP. "One goal for the week" is the whole
-- feature; two live at once makes `current_weekly_challenge()` pick one
-- arbitrarily and show half the organisation a different goal from the other
-- half, depending on nothing. A UNIQUE on `week_start` would not catch it —
-- 1st–7th and 3rd–9th have different starts and overlap for five days.
CREATE EXTENSION IF NOT EXISTS btree_gist;
ALTER TABLE weekly_challenges DROP CONSTRAINT IF EXISTS wc_no_overlap;
ALTER TABLE weekly_challenges ADD CONSTRAINT wc_no_overlap
  EXCLUDE USING gist (daterange(week_start, week_end, '[]') WITH &&);


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 WHO MAY READ AND WRITE
--
-- The two policies `00_schema.sql` left commented out, plus the write side it
-- never had.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "wc_select_all" ON weekly_challenges;
CREATE POLICY "wc_select_all" ON weekly_challenges FOR SELECT
  USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "wc_write_nazim" ON weekly_challenges;
CREATE POLICY "wc_write_nazim" ON weekly_challenges FOR ALL
  USING (is_nazim()) WITH CHECK (is_nazim());

-- Postgres hands anon and authenticated the full ACL on a table, and TRUNCATE
-- is not filtered by RLS — `99` granted `authenticated` full DML here on top.
-- DELETE is kept because a Nazim who set the wrong week must be able to remove
-- it; TRUNCATE is not, because nothing legitimate needs it.
REVOKE ALL ON weekly_challenges FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON weekly_challenges TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 THIS WEEK, AND HOW FAR ALONG THE CALLER IS
--
-- ⚠️ PROGRESS IS COUNTED, NOT STORED. A `challenge_progress` table would have
-- to be kept in step with attendance by a trigger, and would be wrong from the
-- moment anyone corrected a register. Attendance is already the source of
-- truth (and is itself derived — see `programs.attendance`), so the challenge
-- reads it rather than shadowing it.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS current_weekly_challenge();
CREATE FUNCTION current_weekly_challenge()
RETURNS TABLE (
  id          UUID,
  title       TEXT,
  description TEXT,
  target      INT,
  week_start  DATE,
  week_end    DATE,
  progress    INT,
  is_complete BOOLEAN
) AS $$
  SELECT
    c.id,
    c.title,
    c.description,
    c.target,
    c.week_start,
    c.week_end,
    p.attended,
    p.attended >= c.target
  FROM weekly_challenges c
  CROSS JOIN LATERAL (
    SELECT COUNT(*)::int AS attended
      FROM attendance_records ar
     WHERE ar.entity_type = 'profile'
       AND ar.entity_id = auth.uid()
       -- Inclusive of both ends: a challenge for the 1st to the 7th counts
       -- the 7th. `week_end >= week_start` is enforced in §1.
       AND ar.attended_at BETWEEN c.week_start AND c.week_end
  ) p
  -- The challenge covering today. `wc_no_overlap` guarantees at most one, so
  -- the LIMIT is a belt rather than a tie-break.
  WHERE CURRENT_DATE BETWEEN c.week_start AND c.week_end
  LIMIT 1;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION current_weekly_challenge() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION current_weekly_challenge() TO authenticated;

COMMENT ON FUNCTION current_weekly_challenge() IS
  'The challenge covering today, with the CALLER''S own progress. Returns no '
  'rows when no challenge covers today, which is an ordinary state — most '
  'weeks may not have one.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 reward_points is gone, and cannot be displayed' AS check,
       CASE WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns
                              WHERE table_name='weekly_challenges'
                                AND column_name='reward_points')
            THEN 'OK' ELSE 'FAIL — rule 21 is still reachable' END AS status;

SELECT '§2 the table is no longer deny-all' AS check,
       COUNT(*) AS policies,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies WHERE tablename = 'weekly_challenges';

SELECT '§2 anon holds nothing, authenticated cannot truncate' AS check,
       CASE WHEN NOT has_table_privilege('anon', 'weekly_challenges', 'SELECT')
             AND NOT has_table_privilege('anon', 'weekly_challenges', 'TRUNCATE')
             AND NOT has_table_privilege('authenticated', 'weekly_challenges', 'TRUNCATE')
             AND has_table_privilege('authenticated', 'weekly_challenges', 'SELECT')
            THEN 'OK' ELSE 'FAIL' END AS status;

DO $verify$
DECLARE
  v_nazim  UUID;
  v_member UUID;
  v_prog   UUID;
  v_c1     UUID;
  v_rows   INT;
  v_done   BOOLEAN;
  v_att    INT;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_member FROM profiles
   WHERE is_active AND circle_id IS NOT NULL LIMIT 1;
  IF v_nazim IS NULL OR v_member IS NULL THEN
    RAISE NOTICE 'SKIP §4 need a Nazim and a placed member';
    RETURN;
  END IF;

  INSERT INTO weekly_challenges (title, description, target, week_start, week_end,
                                 created_by)
  VALUES ('142 verification', 'safe to delete', 2,
          CURRENT_DATE - 2, CURRENT_DATE + 2, v_nazim)
  RETURNING id INTO v_c1;

  -- ── Overlap is refused ──────────────────────────────────────────────────
  BEGIN
    INSERT INTO weekly_challenges (title, target, week_start, week_end)
    VALUES ('142 overlapping', 1, CURRENT_DATE, CURRENT_DATE + 6);
    RAISE NOTICE 'FAIL §1 two overlapping challenges were accepted';
  EXCEPTION WHEN exclusion_violation THEN
    RAISE NOTICE 'OK   §1 an overlapping week is refused';
  END;

  -- ── A zero target is refused ────────────────────────────────────────────
  BEGIN
    INSERT INTO weekly_challenges (title, target, week_start, week_end)
    VALUES ('142 zero', 0, CURRENT_DATE + 30, CURRENT_DATE + 36);
    RAISE NOTICE 'FAIL §1 a challenge with no target was accepted';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §1 a challenge must ask for something';
  END;

  -- ── The RPC finds it, and counts the caller's own attendance ────────────
  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_member)::text, TRUE);

  SELECT COUNT(*) INTO v_rows FROM current_weekly_challenge();
  IF v_rows = 1 THEN
    RAISE NOTICE 'OK   §3 the challenge covering today is found';
  ELSE
    RAISE NOTICE 'FAIL §3 expected one live challenge, got %', v_rows;
  END IF;

  SELECT progress, is_complete INTO v_att, v_done FROM current_weekly_challenge();
  RAISE NOTICE 'OK   §3 progress reads % of 2 (complete: %)', v_att, v_done;

  -- ⚠️ THE CHECK THAT MATTERS MOST: progress must be the CALLER'S, not a
  -- count of everybody's attendance. A missing `entity_id = auth.uid()` would
  -- show every member the whole organisation's total and mark them all done.
  SELECT COUNT(*)::int INTO v_rows FROM attendance_records
   WHERE entity_type='profile' AND entity_id = v_member
     AND attended_at BETWEEN CURRENT_DATE - 2 AND CURRENT_DATE + 2;
  IF v_att = v_rows THEN
    RAISE NOTICE 'OK   §3 progress is this member''s own attendance, not the org''s';
  ELSE
    RAISE NOTICE 'FAIL §3 progress % but this member attended %', v_att, v_rows;
  END IF;

  IF v_done = (v_att >= 2) THEN
    RAISE NOTICE 'OK   §3 completion agrees with the target';
  ELSE
    RAISE NOTICE 'FAIL §3 completion disagrees with progress';
  END IF;

  PERFORM set_config('request.jwt.claims', '', TRUE);

  -- ── A week nobody is in returns nothing, rather than the nearest one ─────
  DELETE FROM weekly_challenges WHERE id = v_c1;
  INSERT INTO weekly_challenges (title, target, week_start, week_end)
  VALUES ('142 future', 1, CURRENT_DATE + 60, CURRENT_DATE + 66)
  RETURNING id INTO v_c1;

  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_member)::text, TRUE);
  IF (SELECT COUNT(*) FROM current_weekly_challenge()) = 0 THEN
    RAISE NOTICE 'OK   §3 a week that has not started shows nothing';
  ELSE
    RAISE NOTICE 'FAIL §3 a future challenge is being shown as live';
  END IF;
  PERFORM set_config('request.jwt.claims', '', TRUE);

  DELETE FROM weekly_challenges WHERE title LIKE '142 %';
  RAISE NOTICE 'OK   §4 verification rows removed';
END
$verify$;
