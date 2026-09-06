-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 121 · FIFTEEN MORE HONOURS
--
-- Run AFTER 120. IDEMPOTENT. Adds fifteen rows to `achievements`, widens the
-- category taxonomy by two values, replaces four existing award functions,
-- adds four new ones, and adds two new triggers. No columns dropped, no rows
-- deleted, no earlier patch edited.
--
-- ── WHY EVERY BADGE HERE HAS TO BE AWARDED IN THIS FILE ───────────────────
-- 101 §1 deleted two Aanat badges because nothing could award them: "a badge
-- nothing can award is exactly the 'built at both ends, connected at neither'
-- failure this project keeps finding". Every badge below is wired to real
-- logic in this same file — none is left for "a later patch" to connect.
--
-- ── WHERE EACH GROUP FIRES FROM, AND WHY ──────────────────────────────────
--   Attendance-derived (back_again, perfect_quarter, streak_100) — inside
--   `recalculate_engagement()`, which the attendance trigger already calls.
--   The deployed body was read live via pg_get_functiondef before this file
--   touched it (patch 107's incident, and this project's own repeat of it
--   with `set_profile_active`, are exactly what that guards against) and is
--   reproduced here with nothing removed, only appended.
--
--   Prayer-derived (prayer_fajr_30, prayer_365) — inside
--   `award_prayer_achievements()`, same reasoning: read live, appended to.
--
--   Library-derived (books_ontime_5, books_never_late) — inside
--   `award_library_achievements()`, same reasoning: read live, appended to.
--
--   Rudad (rudad_first, rudad_6, rudad_12) — NEW function
--   `award_rudad_achievements()`, called from `trigger_rudad_streak()`, which
--   already fires `AFTER INSERT OR UPDATE OF status ON rudad_reports`. No
--   client call to remember: the trigger that already exists for the streak
--   is the trigger that now also checks the badges.
--
--   RSVP (rsvp_10) — NEW trigger on `wall_post_responses`. Nothing else
--   fires when a member answers a post, and PK (post_id, user_id) means every
--   INSERT is a genuinely new response, so `AFTER INSERT` is exactly the
--   event this badge is about.
--
--   Convening (programs_10) — NEW trigger on `programs`. Same reasoning:
--   nothing else fires when a member logs a programme, and `logged_by` is
--   set once, at INSERT.
--
--   Leaderboard (circle_top3, circle_first) — NEW function
--   `award_circle_leaderboard_achievements()`, called from
--   `leaderboard_build_snapshot()` right after it inserts the circle
--   standings for a newly-opened period. That INSERT is the moment the
--   previous period's placing is fixed for the next ten days — the closest
--   thing this schema has to "a season closing" — so it is also the moment
--   the badge is decided. `leaderboard_build_snapshot()` is already called
--   from the daily cron job and, self-healingly, from every board read, so
--   no new trigger or client call is needed for it to fire.
--
--   circle_year — NEW function `award_circle_year_achievement()`, called
--   from `refresh_my_achievements()` (101 §3a), the one entry point the
--   Honours screen already calls. This one genuinely has no attendance or
--   write event to ride on — "a year has passed" is a calendar fact, not
--   something anybody did — so the closest existing thing to a trigger is
--   the screen that already asks "what have I earned" each time it opens.
--
-- ── THE circle_top3 / circle_first RULING, IMPLEMENTED EXACTLY ────────────
-- Both require the member's OWN `member_engagement.streak >= 3`, not mere
-- membership of a placing circle. Awarding everyone on the roster would
-- reward belonging to a good circle rather than being part of why it is
-- good — the owner's ruling, enforced by the JOIN below, not by a comment.
--
-- ── TONE ────────────────────────────────────────────────────────────────
-- Prayer keeps its reverent voice (101, 99z: `prayer_7` quotes hadith).
-- Everything else here — Rudad, library, attendance, RSVP, convening,
-- leaderboard — is plain, warm, and does not market to the reader, matching
-- the register of `first_program` / `books_1` / `streak_10`.
--
-- ⚠️ READ EVERY `status` COLUMN IN §7.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  TWO MORE CATEGORIES
--
-- 101 closed the category list at ('belonging', 'programme', 'prayer',
-- 'library', 'standing') when it removed 'aanat'. Two of this file's tracks
-- — Rudad and the wall's RSVP strip — have no honest fit among those five,
-- and forcing them into 'programme' or 'belonging' would make `category`
-- lie about where the badge came from. 'standing' already existed for
-- exactly this situation (101 §4 exempts it from the "must have an award
-- path" check because it anticipated future leaderboard-shaped honours) and
-- is reused as-is for circle_top3/circle_first.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE achievements DROP CONSTRAINT IF EXISTS achievements_category_check;
ALTER TABLE achievements ADD CONSTRAINT achievements_category_check
  CHECK (category IN ('belonging', 'programme', 'prayer', 'library',
                      'standing', 'rudad', 'wall'));


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE FIFTEEN
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO achievements (code, name, description, icon, points, is_major,
                          category, is_secret, phase) VALUES
  -- ── engagement ─────────────────────────────────────────────────────────
  ('rudad_first', 'First Report',
   'Filed your first Rudad and hit submit. Somewhere upstream, someone now knows your circle exists.',
   'assignment_turned_in', 10, FALSE, 'rudad', FALSE, 'engagement'),
  ('back_again', 'Back Again',
   'Life happened, the streak broke, and you showed up anyway. That is the harder version of showing up.',
   'replay', 15, FALSE, 'programme', FALSE, 'engagement'),
  ('rsvp_10', 'Answered',
   'Ten times somebody asked and you did not leave them guessing. Yes, no or maybe — an answer is an answer.',
   'how_to_reg', 20, FALSE, 'wall', FALSE, 'engagement'),

  -- ── knowledge — the description carries the reason ────────────────────
  ('rudad_6', 'Six Months Filed',
   'Six months running, filed and never missed. A Rudad late is a Rudad nobody above you can act on — this is what keeping it moving looks like.',
   'event_repeat', 90, FALSE, 'rudad', FALSE, 'knowledge'),
  ('books_ontime_5', 'Returned On Time',
   'Five books back before they were due, every one of them. The next person in line was never left waiting.',
   'schedule', 40, FALSE, 'library', FALSE, 'knowledge'),
  ('perfect_quarter', 'Perfect Quarter',
   'Every programme in your circle, attended, three months running. A perfect month can be luck. A perfect quarter is a habit.',
   'event_available', 180, TRUE, 'programme', FALSE, 'knowledge'),
  ('prayer_fajr_30', 'Before the Sun, Again',
   'Thirty days running, Fajr before the sun every one of them. The Prophet ﷺ said the most beloved deeds to Allah are the most consistent, even if small — this is thirty days of that.',
   'nightlight', 200, FALSE, 'prayer', FALSE, 'knowledge'),
  ('programs_10', 'Convener',
   'Ten programmes logged under your name. Someone has to open the register and start the gathering — this round, ten times, it was you.',
   'campaign', 80, FALSE, 'programme', FALSE, 'knowledge'),

  -- ── character — rare, and describes the person ─────────────────────────
  ('circle_top3', 'In the Running',
   'Your circle placed in the top three, and your own streak was still live when it counted. Not everyone on the roster can say that.',
   'trending_up', 150, TRUE, 'standing', FALSE, 'character'),
  ('circle_first', 'Champions',
   'Your circle finished first, and your own streak was still live when it counted. This is what being part of why looks like.',
   'emoji_events', 300, TRUE, 'standing', FALSE, 'character'),
  ('rudad_12', 'A Year on Record',
   'Twelve months, every Rudad filed, not one missed. A full year of the circle''s record, kept by hand, kept by you.',
   'verified', 350, TRUE, 'rudad', FALSE, 'character'),
  ('books_never_late', 'Never Late',
   'Ten books borrowed, ten books back before they were due. The librarian has never once had to ask.',
   'library_books', 250, TRUE, 'library', FALSE, 'character'),
  ('streak_100', 'Hundred Gatherings',
   'A hundred programmes without missing one. This stopped being attendance a long time ago — it is who you are to this circle now.',
   'diamond', 600, TRUE, 'programme', FALSE, 'character'),
  ('prayer_365', 'A Year of Prayer',
   'Three hundred and sixty-five days, five prayers logged each one. A year is not built from one great effort — it is built from days exactly like this, repeated without being asked.',
   'mosque', 700, TRUE, 'prayer', FALSE, 'character'),
  ('circle_year', 'One Year Here',
   'A year since your circle took you in. You are not the new one any more.',
   'cake', 150, TRUE, 'belonging', FALSE, 'character')
ON CONFLICT (code) DO UPDATE SET
  name        = EXCLUDED.name,
  description = EXCLUDED.description,
  icon        = EXCLUDED.icon,
  points      = EXCLUDED.points,
  is_major    = EXCLUDED.is_major,
  category    = EXCLUDED.category,
  is_secret   = EXCLUDED.is_secret,
  phase       = EXCLUDED.phase;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  ATTENDANCE — back_again, perfect_quarter, streak_100
--
-- REPLACES 99d's `recalculate_engagement()`, most recently carried by 118.
-- Read live via pg_get_functiondef immediately before writing this section;
-- every line above the "── Awards ──" divider and the perfect_month block
-- is reproduced exactly as deployed. Only additions below are new.
-- ═══════════════════════════════════════════════════════════════════════════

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
  -- 121: did the most recent attendance follow a real gap (>14 days)? Set
  -- only inside the loop's existing ELSE/EXIT branch, which is reached only
  -- once `prev_date` already holds a more-recent attendance — i.e. this is
  -- never true for someone's very first attendance, only for a return.
  v_gap_return   BOOLEAN := FALSE;
  -- 121: perfect_quarter re-runs perfect_month's held/attended test for each
  -- of the three calendar months ending with the month they most recently
  -- attended in, reusing v_scope_circle/v_scope_pocket below.
  v_q_month      DATE;
  v_q_held       INT;
  v_q_attended   INT;
  v_perfect_q    BOOLEAN := TRUE;
  i              INT;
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
      v_gap_return := TRUE;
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
  -- 121: Hundred Gatherings — one rung past streak_50, same basis (max_streak).
  IF max_streak >= 100 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_100'); END IF;
  -- 121: Back Again — see v_gap_return above. Awarded off the flag, not a
  -- streak length, because the badge is about the return, not its size.
  IF v_gap_return THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'back_again'); END IF;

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

    -- 121: Perfect Quarter — the same held/attended test, run once for each
    -- of the three calendar months ending with the month of v_last. A month
    -- this scope held nothing at all fails outright (v_q_held = 0), so a
    -- quarter cannot be "perfect" by having two real months and one empty one.
    FOR i IN 0..2 LOOP
      v_q_month := (date_trunc('month', v_last) - (i || ' months')::interval)::date;

      SELECT COUNT(*) INTO v_q_held
        FROM programs p
       WHERE date_trunc('month', p.held_on) = v_q_month
         AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
           OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

      SELECT COUNT(*) INTO v_q_attended
        FROM attendance_records ar
        JOIN programs p ON p.id = ar.program_id
       WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id
         AND date_trunc('month', p.held_on) = v_q_month
         AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
           OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

      IF v_q_held = 0 OR v_q_attended <> v_q_held THEN
        v_perfect_q := FALSE;
      END IF;
    END LOOP;

    IF v_perfect_q THEN
      PERFORM award_achievement(p_entity_type, p_entity_id, 'perfect_quarter');
    END IF;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Grants unchanged by CREATE OR REPLACE — 99d already revoked this from
-- every client role, and nothing here reopens it.


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  PRAYER — prayer_fajr_30, prayer_365
--
-- REPLACES 99z's `award_prayer_achievements()`. Read live before writing
-- this; the body up to and including `prayer_fajr_14` is reproduced exactly
-- as deployed, with two new WHERE arms and one new fajr window appended.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_prayer_achievements()
RETURNS VOID AS $$
DECLARE
  v_me     UUID := auth.uid();
  v_streak INT;
  v_any    BOOLEAN;
  v_fajr   INT;
  -- 121: same shape as v_fajr, widened to a 30-day window.
  v_fajr30 INT;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT EXISTS (SELECT 1 FROM prayer_log WHERE user_id = v_me) INTO v_any;
  v_streak := my_prayer_streak();

  -- Consecutive days ending yesterday-or-today with Fajr logged.
  SELECT COUNT(*) INTO v_fajr
  FROM generate_series(0, 13) AS g(n)
  WHERE EXISTS (SELECT 1 FROM prayer_log
                 WHERE user_id = v_me AND prayer = 'fajr'
                   AND prayed_on = CURRENT_DATE - g.n);

  -- 121: the same count, widened to thirty days, for prayer_fajr_30.
  SELECT COUNT(*) INTO v_fajr30
  FROM generate_series(0, 29) AS g(n)
  WHERE EXISTS (SELECT 1 FROM prayer_log
                 WHERE user_id = v_me AND prayer = 'fajr'
                   AND prayed_on = CURRENT_DATE - g.n);

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', v_me, a.id
  FROM achievements a
  WHERE (a.code = 'prayer_first'   AND v_any)
     OR (a.code = 'prayer_7'       AND v_streak >= 7)
     OR (a.code = 'prayer_30'      AND v_streak >= 30)
     OR (a.code = 'prayer_100'     AND v_streak >= 100)
     OR (a.code = 'prayer_fajr_14' AND v_fajr   >= 14)
     -- 121:
     OR (a.code = 'prayer_fajr_30' AND v_fajr30 >= 30)
     OR (a.code = 'prayer_365'     AND v_streak >= 365)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Grants unchanged by CREATE OR REPLACE — already REVOKEd from anon,
-- GRANTed to authenticated (99z), and nothing here changes either.


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  LIBRARY — books_ontime_5, books_never_late
--
-- REPLACES 101's `award_library_achievements()`. Read live before writing
-- this; the body up to and including `books_25` is reproduced exactly as
-- deployed, with two new WHERE arms appended.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_library_achievements()
RETURNS VOID AS $$
DECLARE
  v_me       UUID := auth.uid();
  v_returned INT;
  v_ontime   INT;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT COUNT(*),
         -- A loan with no due date cannot be late, so it counts as on time.
         COUNT(*) FILTER (WHERE due_date IS NULL OR returned_at <= due_date)
    INTO v_returned, v_ontime
    FROM book_loans
   WHERE borrower_type = 'profile'
     AND borrower_id = v_me
     AND is_returned;

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', v_me, a.id
  FROM achievements a
  WHERE (a.code = 'books_1'  AND v_returned >= 1)
     -- Bookworm says "every one of them on time", so it checks that.
     OR (a.code = 'books_10' AND v_returned >= 10 AND v_ontime >= 10)
     OR (a.code = 'books_25' AND v_returned >= 25)
     -- 121: v_ontime already means "returned, and no due date or on/before
     -- it" — exactly "returned on or before due_date".
     OR (a.code = 'books_ontime_5'   AND v_ontime >= 5)
     -- 121: every returned loan on time, not merely five of them.
     OR (a.code = 'books_never_late' AND v_returned >= 10 AND v_ontime = v_returned)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Grants unchanged by CREATE OR REPLACE — already REVOKEd from anon,
-- GRANTed to authenticated (101), and nothing here changes either.


-- ═══════════════════════════════════════════════════════════════════════════
-- §6  RUDAD — rudad_first, rudad_6, rudad_12
--
-- NEW function, called from 99g's `trigger_rudad_streak()` — read live
-- before writing this; its existing body is reproduced exactly, with one
-- new IF block appended. That trigger already fires
-- `AFTER INSERT OR UPDATE OF status ON rudad_reports`, so no new trigger is
-- needed here — only a new call inside the one that exists.
--
-- rudad_first checks ANY submitted report, yearly included: a first report
-- is a first report, and gating it on `NOT is_yearly` (as the streak
-- recalculation is) would make a pocket's first-ever yearly-only filer never
-- earn it. rudad_6 / rudad_12 read `profiles.rudad_streak`, which
-- `recalculate_rudad_streak()` has already brought current earlier in the
-- same trigger invocation for a non-yearly submission.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_rudad_achievements(p_id UUID)
RETURNS VOID AS $$
DECLARE
  v_first  BOOLEAN;
  v_streak INT;
BEGIN
  SELECT EXISTS (SELECT 1 FROM rudad_reports
                  WHERE submitted_by = p_id AND status = 'submitted')
    INTO v_first;
  SELECT rudad_streak INTO v_streak FROM profiles WHERE id = p_id;

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', p_id, a.id
  FROM achievements a
  WHERE (a.code = 'rudad_first' AND v_first)
     OR (a.code = 'rudad_6'     AND COALESCE(v_streak, 0) >= 6)
     OR (a.code = 'rudad_12'    AND COALESCE(v_streak, 0) >= 12)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_rudad_achievements(UUID)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION trigger_rudad_streak() RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'submitted' AND NOT NEW.is_yearly THEN
    PERFORM recalculate_rudad_streak(NEW.submitted_by);
  END IF;
  -- 121: badges check on every submission, monthly or yearly.
  IF NEW.status = 'submitted' THEN
    PERFORM award_rudad_achievements(NEW.submitted_by);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- The trigger itself (`rudad_streak_after_write`) is untouched — only the
-- function it already points to changed, so no DROP/CREATE TRIGGER is
-- needed here.


-- ═══════════════════════════════════════════════════════════════════════════
-- §7  THE WALL — rsvp_10
--
-- NEW function and NEW trigger. `wall_post_responses` has PK
-- (post_id, user_id) (99u), so every INSERT is a genuinely new answer — an
-- edited answer is an UPDATE and does not change the count. AFTER INSERT is
-- therefore exactly "ten times somebody answered", with no double-count risk
-- from someone changing their mind.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_rsvp_achievements() RETURNS TRIGGER AS $$
DECLARE
  v_count INT;
BEGIN
  SELECT COUNT(*) INTO v_count FROM wall_post_responses WHERE user_id = NEW.user_id;
  IF v_count >= 10 THEN
    PERFORM award_achievement('profile', NEW.user_id, 'rsvp_10');
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Trigger functions are invoked by the firing DML, not called as an RPC by
-- any role — REVOKEd anyway, same reasoning as 118/120's stamping triggers:
-- a fresh CREATE FUNCTION grants EXECUTE to PUBLIC by default.
REVOKE EXECUTE ON FUNCTION award_rsvp_achievements()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS wall_post_responses_award_rsvp ON wall_post_responses;
CREATE TRIGGER wall_post_responses_award_rsvp
  AFTER INSERT ON wall_post_responses
  FOR EACH ROW EXECUTE FUNCTION award_rsvp_achievements();


-- ═══════════════════════════════════════════════════════════════════════════
-- §8  CONVENING — programs_10
--
-- NEW function and NEW trigger. `logged_by` is set once, at INSERT, and
-- nothing in this schema updates it afterward, so AFTER INSERT is the whole
-- event.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_convener_achievements() RETURNS TRIGGER AS $$
DECLARE
  v_count INT;
BEGIN
  SELECT COUNT(*) INTO v_count FROM programs WHERE logged_by = NEW.logged_by;
  IF v_count >= 10 THEN
    PERFORM award_achievement('profile', NEW.logged_by, 'programs_10');
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_convener_achievements()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS programs_award_convener ON programs;
CREATE TRIGGER programs_award_convener
  AFTER INSERT ON programs
  FOR EACH ROW EXECUTE FUNCTION award_convener_achievements();


-- ═══════════════════════════════════════════════════════════════════════════
-- §9  THE LEADERBOARD — circle_top3, circle_first
--
-- NEW function, called from 118's `leaderboard_build_snapshot()` — read live
-- before writing this; its existing body is reproduced exactly, with one new
-- PERFORM appended right after the circle standings INSERT and before the
-- final RETURN. That function already runs daily via pg_cron and, self-
-- healingly, from every board read (`leaderboard_current_season()`), so no
-- new trigger is needed — only a new call inside the one that already exists
-- for exactly the moment a period's standings become fixed.
--
-- ⚠️ THE OWNER'S RULING, ENFORCED HERE: the JOIN to `member_engagement`
-- with `e.streak >= 3` means only members whose OWN streak is live at
-- snapshot time are considered — not every profile in a placing circle.
-- Do not loosen this to a bare circle-membership scan.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_circle_leaderboard_achievements(p_season UUID)
RETURNS VOID AS $$
BEGIN
  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', pr.id, a.id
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

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', pr.id, a.id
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
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_circle_leaderboard_achievements(UUID)
  FROM PUBLIC, anon, authenticated;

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

  RETURN v_season;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

-- Grants unchanged by CREATE OR REPLACE — 118 already REVOKEd this from
-- every client role, and nothing here reopens it.


-- ═══════════════════════════════════════════════════════════════════════════
-- §10  circle_year
--
-- NEW function, called from 101's `refresh_my_achievements()` — its existing
-- body is reproduced exactly, with one new PERFORM appended. A year elapsed
-- is a calendar fact with no attendance or write event to ride on, so the
-- closest thing to a trigger this schema has is the one entry point the
-- Honours screen already calls every time it opens.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_circle_year_achievement()
RETURNS VOID AS $$
DECLARE
  v_me     UUID := auth.uid();
  v_joined TIMESTAMPTZ;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT circle_joined_at INTO v_joined FROM profiles WHERE id = v_me;
  IF v_joined IS NOT NULL AND v_joined <= NOW() - INTERVAL '1 year' THEN
    PERFORM award_achievement('profile', v_me, 'circle_year');
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_circle_year_achievement()
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION refresh_my_achievements()
RETURNS VOID AS $$
BEGIN
  PERFORM award_prayer_achievements();
  PERFORM award_library_achievements();
  -- 121: circle_year has no attendance event to ride on — see the header.
  PERFORM award_circle_year_achievement();
  -- Attendance badges are granted by `recalculate_engagement()` on every
  -- attendance insert, so they are already current and nothing is called here.
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Grants unchanged by CREATE OR REPLACE — 101 already REVOKEd this from
-- anon and GRANTed it to authenticated, and nothing here changes either.


-- ═══════════════════════════════════════════════════════════════════════════
-- §11  VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- The catalogue grew by exactly fifteen, and none of the fifteen came in
-- with a NULL phase (the NOT NULL constraint from 101 would already stop
-- that, but this proves the values were actually supplied, not defaulted).
SELECT '§11 catalogue grew by fifteen, all with a phase' AS check,
       COUNT(*) AS new_rows,
       COUNT(*) FILTER (WHERE phase IS NOT NULL) AS with_phase,
       CASE WHEN COUNT(*) = 15 AND COUNT(*) FILTER (WHERE phase IS NOT NULL) = 15
            THEN 'OK' ELSE 'FAIL' END AS status
FROM achievements
WHERE code IN ('rudad_first', 'back_again', 'rsvp_10', 'rudad_6',
               'books_ontime_5', 'perfect_quarter', 'prayer_fajr_30',
               'programs_10', 'circle_top3', 'circle_first', 'rudad_12',
               'books_never_late', 'streak_100', 'prayer_365', 'circle_year');

SELECT '§11 catalogue by phase (fifteen new + fifteen old = thirty)' AS check,
       phase, COUNT(*) AS badges, 'INFO' AS status
FROM achievements GROUP BY phase ORDER BY phase;

-- No finance badge crept back in — 101's ruling holds.
SELECT '§11 still no finance-tied badge' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM achievements
WHERE code ILIKE 'aanat%' OR category = 'aanat';

-- The category taxonomy grew by exactly the two this file adds.
SELECT '§11 category constraint carries rudad and wall' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%''rudad''%'
             AND pg_get_constraintdef(oid) LIKE '%''wall''%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_constraint WHERE conname = 'achievements_category_check';

-- Every badge added by THIS file is mentioned by some award function's
-- source — the same orphan-hunt 101 §4 ran, scoped to the fifteen new codes
-- and the full set of functions that can now award something.
SELECT '§11 every new badge has an award path' AS check,
       COALESCE(string_agg(a.code, ', ' ORDER BY a.code), '(none)') AS orphans,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — these can never be earned' END AS status
FROM achievements a
WHERE a.code IN ('rudad_first', 'back_again', 'rsvp_10', 'rudad_6',
                 'books_ontime_5', 'perfect_quarter', 'prayer_fajr_30',
                 'programs_10', 'circle_top3', 'circle_first', 'rudad_12',
                 'books_never_late', 'streak_100', 'prayer_365', 'circle_year')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
     WHERE p.proname IN ('recalculate_engagement', 'award_prayer_achievements',
                         'award_library_achievements', 'award_rudad_achievements',
                         'award_rsvp_achievements', 'award_convener_achievements',
                         'award_circle_leaderboard_achievements',
                         'award_circle_year_achievement')
       AND p.prosrc LIKE '%' || a.code || '%');

-- No new function is callable by a client role — every award path stays
-- server-side, same rule 99d §2 and 101 established.
SELECT '§11 no new function is callable by anon or authenticated' AS check,
       proname,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed_may_call,
       CASE WHEN has_function_privilege('anon', oid, 'EXECUTE')
             OR has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('award_rudad_achievements', 'award_rsvp_achievements',
                  'award_convener_achievements',
                  'award_circle_leaderboard_achievements',
                  'award_circle_year_achievement')
ORDER BY proname;

-- The four replaced functions must still be exactly as open (or closed) to
-- client roles as they were before this file touched them — a REPLACE must
-- not silently change a grant nobody wrote here.
SELECT '§11 replaced functions kept their existing grants' AS check,
       proname,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed,
       CASE
         WHEN proname = 'recalculate_engagement'
              AND NOT has_function_privilege('authenticated', oid, 'EXECUTE') THEN 'OK'
         WHEN proname = 'leaderboard_build_snapshot'
              AND NOT has_function_privilege('authenticated', oid, 'EXECUTE') THEN 'OK'
         WHEN proname IN ('award_prayer_achievements', 'award_library_achievements',
                          'refresh_my_achievements')
              AND has_function_privilege('authenticated', oid, 'EXECUTE')
              AND NOT has_function_privilege('anon', oid, 'EXECUTE') THEN 'OK'
         WHEN proname = 'trigger_rudad_streak' THEN 'INFO — trigger function'
         ELSE 'FAIL'
       END AS status
FROM pg_proc
WHERE proname IN ('recalculate_engagement', 'leaderboard_build_snapshot',
                  'award_prayer_achievements', 'award_library_achievements',
                  'refresh_my_achievements', 'trigger_rudad_streak')
ORDER BY proname;

-- The two new triggers exist and are enabled.
SELECT '§11 new triggers exist and are enabled' AS check,
       tgname,
       CASE WHEN tgenabled = 'O' THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgname IN ('wall_post_responses_award_rsvp', 'programs_award_convener')
ORDER BY tgname;

-- member_achievements still has no write policy — awards remain server-side
-- only, unchanged by this file.
SELECT '§11 member_achievements still has no write policy' AS check,
       COUNT(*) AS write_policies,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'member_achievements'::regclass AND polcmd <> 'r';

-- ⚠️ INFORMATIONAL, NOT PROOF. The live database at the time this file was
-- written carries 2 profiles, 1 circle, no programmes, no attendance, no
-- Rudad reports and no book loans — so every population-dependent count
-- below passes trivially, by having nothing to award. It is not evidence
-- the award logic is correct; it only proves the statements run without
-- error against real data shapes. The functions were exercised for real,
-- with fixtures, in a separate ROLLBACKed transaction outside this file
-- (121-honours-report.md records what that showed).
SELECT '§11 informational — live award counts' AS check,
       (SELECT COUNT(*) FROM member_achievements) AS total_awards,
       (SELECT COUNT(*) FROM profiles) AS profiles,
       (SELECT COUNT(*) FROM attendance_records) AS attendance_records,
       'INFO — see report for the fixture-backed proof' AS status;
