-- 168 — THE CORE WRITE PATHS, EXERCISED FOR REAL. Rehearsal: it ROLLS BACK.
--
-- ── WHY THIS EXISTS ─────────────────────────────────────────────────────────
--
-- The audits so far prove that every RPC and table the app calls EXISTS, and
-- that no halqa can read another's rows. Neither answers the question an owner
-- actually asks: can a member log a problem, can an In-Charge mark attendance,
-- can Finance record an expense — and does the data land where the next screen
-- reads it from.
--
-- `test/integration/` is nearly all read-shape checks. It confirms an RPC
-- returns the keys the app parses; it never writes anything, because writing to
-- a live database from a test suite is not something to do casually. A
-- transaction that rolls back removes that objection entirely.
--
-- ── ⚠️ IT WRITES AS THE PEOPLE WHO REALLY DO THESE THINGS ──────────────────
--
-- Every insert runs under RLS as an actual actor from live data — a member, a
-- Circle In-Charge, the Finance Rufqa — never as the table owner. Running as
-- owner would bypass every policy and turn this into a schema check wearing a
-- functional check's clothes.
--
-- ── ⚠️ AND IT CHECKS WHAT MUST BE REFUSED ──────────────────────────────────
--
-- A write path that accepts everything is not working, it is broken open. So
-- half of this asks the opposite question: a plain member must NOT be able to
-- file an expense or post to a circle wall. Those are reported BLOCKED when
-- they fail, which is the passing result.
--
-- ── HOW TO READ THE RESULT ──────────────────────────────────────────────────
--
--   WORKS   — the write succeeded and, where it matters, the derived value moved.
--   BLOCKED — a write that MUST be refused was refused. A pass.
--   OPEN    — a write that must be refused SUCCEEDED. A security defect.
--   BROKEN  — a write that should work was refused. The note carries the reason.
--   NONE    — no actor or no data of the right shape; nothing was proven.
--
-- Nothing is kept: the whole script runs inside a transaction that rolls back.

BEGIN;

CREATE TEMP TABLE rehearsal_168 (
  seq     SERIAL,
  section TEXT,
  verdict TEXT,
  subject TEXT,
  note    TEXT
) ON COMMIT DROP;

DO $r$
DECLARE
  v_member    UUID;
  v_ic        UUID;
  v_ic_circle UUID;
  v_finance   UUID;
  v_program   UUID;
  v_om        UUID;
  v_before    INT;
  v_after     INT;
  v_id        UUID;
  v_err       TEXT;

  -- Runs one guarded write as one person and records the outcome.
  -- (plpgsql has no closures, so each check repeats the shape inline below;
  --  this comment is here so the repetition reads as deliberate.)
BEGIN
  -- ── The cast, all from live data ─────────────────────────────────────────
  SELECT id INTO v_member FROM profiles
   WHERE is_active AND role = 'member' AND NOT is_circle_incharge
     AND circle_id IS NOT NULL LIMIT 1;

  SELECT id, circle_id INTO v_ic, v_ic_circle FROM profiles
   WHERE is_active AND is_circle_incharge AND circle_id IS NOT NULL LIMIT 1;

  SELECT id INTO v_finance FROM profiles
   WHERE is_active AND department = 'finance' LIMIT 1;

  INSERT INTO rehearsal_168(section, verdict, subject, note)
  VALUES ('0 cast', 'NONE', 'actors',
          'member=' || COALESCE(v_member::text,'-') ||
          ' ic=' || COALESCE(v_ic::text,'-') ||
          ' finance=' || COALESCE(v_finance::text,'-'));

  -- ── §1 LOG A PROBLEM ─────────────────────────────────────────────────────
  IF v_member IS NULL THEN
    INSERT INTO rehearsal_168(section, verdict, subject, note)
    VALUES ('1 problem', 'NONE', 'log a problem', 'no plain member to act as');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_member)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO problem_reports (reported_by, message)
      VALUES (v_member, '__rehearsal_168__ the app did something odd')
      RETURNING id INTO v_id;
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('1 problem', 'WORKS', 'a member can log a problem',
              'row ' || v_id::text);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('1 problem', 'BROKEN', 'a member can log a problem', v_err);
    END;
  END IF;

  -- ── §2 ATTENDANCE, AND THE FIGURE IT FEEDS ───────────────────────────────
  -- ⚠️ THE POINT IS THE SECOND HALF. `programs.attendance` is DERIVED by a
  -- trigger from marked rows plus a guest count — never written directly. An
  -- insert that succeeds while the headline figure stays put is exactly the
  -- "built at both ends, connected at neither" failure, and it would look
  -- perfectly healthy from the insert's side.
  -- ⚠️ MARKED AGAINST A PROFILE, NOT AN `org_members` ROW, AND THE SEARCH
  -- PICKS THE WHOLE TRIPLE AT ONCE. The first cut fixed on the first
  -- In-Charge it found and then looked for a programme and a roster row in
  -- his circle — and reported NONE, which reads like "attendance is
  -- untested" when the truth was narrower: every one of the 15 `org_members`
  -- rows is `member_type = 'pocket'` and placed in a POCKET, so no circle
  -- roster row exists for any In-Charge to mark. Attendance takes either an
  -- `org_member` or a `profile` (341 live rows use the profile path), so
  -- this asks for any workable combination rather than insisting on one
  -- actor's.
  SELECT ic.id, ic.circle_id, p.id, m.id
    INTO v_ic, v_ic_circle, v_program, v_om
    FROM profiles ic
    JOIN programs p ON p.circle_id = ic.circle_id
    JOIN profiles m ON m.circle_id = ic.circle_id AND m.is_active
   WHERE ic.is_active AND ic.is_circle_incharge AND ic.circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM attendance_records ar
                      WHERE ar.program_id = p.id
                        AND ar.entity_type = 'profile' AND ar.entity_id = m.id)
   LIMIT 1;

  IF v_ic IS NULL OR v_program IS NULL OR v_om IS NULL THEN
    INSERT INTO rehearsal_168(section, verdict, subject, note)
    VALUES ('2 attendance', 'NONE', 'mark a member present',
            'no In-Charge, programme, or unmarked member to use');
  ELSE
    SELECT attendance INTO v_before FROM programs WHERE id = v_program;

    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_ic)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO attendance_records (entity_type, entity_id, program_id, marked_by)
      VALUES ('profile', v_om, v_program, v_ic);
      RESET ROLE;

      SELECT attendance INTO v_after FROM programs WHERE id = v_program;

      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('2 attendance',
              CASE WHEN v_after = v_before + 1 THEN 'WORKS' ELSE 'BROKEN' END,
              'marking feeds programs.attendance',
              'attendance went ' || v_before || ' -> ' || v_after
              || ' (expected ' || (v_before + 1) || ')');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('2 attendance', 'BROKEN', 'mark a member present', v_err);
    END;
  END IF;

  -- ── §3 FINANCE RECORDS AN EXPENSE ────────────────────────────────────────
  IF v_finance IS NULL THEN
    INSERT INTO rehearsal_168(section, verdict, subject, note)
    VALUES ('3 finance', 'NONE', 'log an expense', 'no Finance Rufqa');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_finance)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO expenses (expense_source, logged_by, amount, description,
                            month, year, submitted_to_finance)
      VALUES ('finance_direct', v_finance, 500, '__rehearsal_168__ stationery',
              EXTRACT(MONTH FROM CURRENT_DATE)::int,
              EXTRACT(YEAR  FROM CURRENT_DATE)::int, TRUE)
      RETURNING id INTO v_id;
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('3 finance', 'WORKS', 'Finance can log an expense',
              'row ' || v_id::text);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('3 finance', 'BROKEN', 'Finance can log an expense', v_err);
    END;
  END IF;

  -- ── §4 A MEMBER LOGS A PRAYER ────────────────────────────────────────────
  IF v_member IS NULL THEN
    INSERT INTO rehearsal_168(section, verdict, subject, note)
    VALUES ('4 prayer', 'NONE', 'log a prayer', 'no member');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_member)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      DELETE FROM prayer_log
       WHERE user_id = v_member AND prayed_on = CURRENT_DATE AND prayer = 'fajr';
      INSERT INTO prayer_log (user_id, prayed_on, prayer)
      VALUES (v_member, CURRENT_DATE, 'fajr');
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('4 prayer', 'WORKS', 'a member can log today''s prayer', 'fajr');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('4 prayer', 'BROKEN', 'a member can log today''s prayer', v_err);
    END;
  END IF;

  -- ── §5 THE IN-CHARGE POSTS TO HIS WALL ───────────────────────────────────
  IF v_ic IS NULL THEN
    INSERT INTO rehearsal_168(section, verdict, subject, note)
    VALUES ('5 wall', 'NONE', 'post to the circle wall', 'no In-Charge');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_ic)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO wall_posts (posted_by, wall_type, circle_id, content)
      VALUES (v_ic, 'circle', v_ic_circle, '__rehearsal_168__ meeting on Friday')
      RETURNING id INTO v_id;
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('5 wall', 'WORKS', 'the In-Charge can post', 'row ' || v_id::text);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('5 wall', 'BROKEN', 'the In-Charge can post', v_err);
    END;
  END IF;

  -- ── §6 AND WHAT MUST BE REFUSED ──────────────────────────────────────────
  -- A green list above proves the doors open. These prove they are doors and
  -- not doorways.
  IF v_member IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_member)::text, true);

    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO expenses (expense_source, logged_by, amount, description,
                            month, year)
      VALUES ('finance_direct', v_member, 999, '__rehearsal_168__ should fail',
              EXTRACT(MONTH FROM CURRENT_DATE)::int,
              EXTRACT(YEAR  FROM CURRENT_DATE)::int);
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('6 refused', 'OPEN', 'a member must not file an expense',
              'the insert SUCCEEDED');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('6 refused', 'BLOCKED', 'a member must not file an expense',
              SQLERRM);
    END;

    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO wall_posts (posted_by, wall_type, circle_id, content)
      VALUES (v_member, 'circle',
              (SELECT circle_id FROM profiles WHERE id = v_member),
              '__rehearsal_168__ should fail');
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('6 refused', 'OPEN', 'a member must not post to the wall',
              'the insert SUCCEEDED');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      INSERT INTO rehearsal_168(section, verdict, subject, note)
      VALUES ('6 refused', 'BLOCKED', 'a member must not post to the wall',
              SQLERRM);
    END;
  END IF;

EXCEPTION WHEN OTHERS THEN
  BEGIN RESET ROLE; EXCEPTION WHEN OTHERS THEN NULL; END;
  INSERT INTO rehearsal_168(section, verdict, subject, note)
  VALUES ('!', 'BROKEN', 'rehearsal aborted', SQLERRM);
END
$r$;

SELECT seq, section, verdict, subject, note
  FROM rehearsal_168
 ORDER BY
   CASE verdict WHEN 'OPEN' THEN 0 WHEN 'BROKEN' THEN 1 ELSE 2 END, seq;

ROLLBACK;
