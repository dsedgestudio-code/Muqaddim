-- 169 — THE EVERYDAY FUNCTIONS, TRACED END TO END. Rehearsal: it ROLLS BACK.
--
-- 168 covered the paths a MEMBER walks: log a problem, mark a prayer, mark
-- attendance. This covers the ones the people who RUN the organisation walk,
-- which are the ones that change who can do what:
--
--   * logging a programme
--   * putting a new person on a roster, circle and pocket
--   * making somebody a Rufqa, and appointing an In-Charge
--
-- Same rules as 168: every write runs under RLS as a real actor from live
-- data, never as the table owner, and the whole thing rolls back.
--
-- ── ⚠️ IT ASSERTS THE AFTER-STATE, NOT THE ABSENCE OF AN ERROR ─────────────
--
-- `assign_role` claims to be atomic: it demotes the outgoing holder and
-- promotes the new one in one transaction, so a seat is never held by two
-- people or by nobody. An RPC that returns quietly while doing half of that
-- looks identical to one that works, from the caller's side. So the seat is
-- read back afterwards and BOTH halves are checked.
--
--   WORKS   — the write succeeded and the state it claims to produce is there.
--   BLOCKED — a write that must be refused was refused. A pass.
--   OPEN    — a write that must be refused SUCCEEDED. A defect.
--   BROKEN  — a write that should work was refused, or half-worked.
--   NONE    — no actor or data of the right shape; nothing proven.

BEGIN;

CREATE TEMP TABLE rehearsal_169 (
  seq     SERIAL,
  section TEXT,
  verdict TEXT,
  subject TEXT,
  note    TEXT
) ON COMMIT DROP;

DO $r$
DECLARE
  v_nazim   UUID;
  v_ic      UUID;
  v_circle  UUID;
  v_pocket  UUID;
  v_member  UUID;
  v_other   UUID;
  v_pic     UUID;
  v_plain   UUID;   -- an untouched member, for §5 only   -- the POCKET In-Charge, kept apart from v_other which
                    -- §1 reuses for another circle
  v_id      UUID;
  v_role    TEXT;
  v_was_ic  BOOLEAN;
  v_now_ic  BOOLEAN;
  v_err     TEXT;
  v_n       INT;
BEGIN
  SELECT id INTO v_nazim FROM profiles
   WHERE is_active AND role = 'nazim' LIMIT 1;

  SELECT id, circle_id INTO v_ic, v_circle FROM profiles
   WHERE is_active AND is_circle_incharge AND circle_id IS NOT NULL LIMIT 1;

  SELECT id INTO v_member FROM profiles
   WHERE is_active AND role = 'member' AND NOT is_circle_incharge
     AND circle_id IS NOT NULL AND id <> COALESCE(v_ic, id) LIMIT 1;

  -- ⚠️ A SECOND MEMBER, NEVER PROMOTED, RESERVED FOR THE NEGATIVE CONTROLS.
  -- §3 and §4 deliberately promote v_member to Rufqa and then to In-Charge, so
  -- by §5 he can add to a roster — correctly. Reusing him there reported OPEN
  -- and looked exactly like a privilege hole.
  SELECT id INTO v_plain FROM profiles
   WHERE is_active AND role = 'member' AND NOT is_circle_incharge
     AND circle_id IS NOT NULL
     AND id NOT IN (COALESCE(v_member, id), COALESCE(v_ic, id)) LIMIT 1;

  SELECT id INTO v_pocket FROM pockets WHERE circle_id = v_circle LIMIT 1;
  -- ⚠️ THE POCKET'S OWN IN-CHARGE. The first run used the circle In-Charge and
  -- reported BROKEN — which was this rehearsal being wrong, not the app: a
  -- circle In-Charge has no business writing a pocket roster, and the policy
  -- said so correctly.
  SELECT id INTO v_pic FROM profiles
   WHERE is_active AND is_pocket_incharge AND pocket_id = v_pocket LIMIT 1;


  -- ── §1 LOG A PROGRAMME ───────────────────────────────────────────────────
  -- ⚠️ INCLUDING `scope`. Patch 129 forbids scope 'org' beside a circle id, and
  -- the Dart side derives the scope from whichever id it was handed. Omitting
  -- it here would test a row the app never sends, and would pass while the
  -- real insert raised 23514 — which is exactly what happened for real once.
  IF v_ic IS NULL OR v_circle IS NULL THEN
    INSERT INTO rehearsal_169(section, verdict, subject, note)
    VALUES ('1 programme', 'NONE', 'log a programme', 'no In-Charge with a circle');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_ic)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO programs (name, held_on, logged_by, circle_id, scope, notes)
      VALUES ('__rehearsal_169__ study circle', CURRENT_DATE, v_ic, v_circle,
              'circle', 'rehearsal')
      RETURNING id INTO v_id;
      RESET ROLE;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('1 programme', 'WORKS', 'the In-Charge can log a programme',
              'row ' || v_id::text);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('1 programme', 'BROKEN', 'the In-Charge can log a programme', v_err);
    END;

    -- A programme for somebody else's circle must not be accepted.
    SELECT id INTO v_other FROM circles
     WHERE id <> v_circle AND is_active LIMIT 1;
    IF v_other IS NOT NULL THEN
      PERFORM set_config('request.jwt.claims',
        json_build_object('sub', v_ic)::text, true);
      BEGIN
        SET LOCAL ROLE authenticated;
        INSERT INTO programs (name, held_on, logged_by, circle_id, scope)
        VALUES ('__rehearsal_169__ not mine', CURRENT_DATE, v_ic, v_other,
                'circle');
        RESET ROLE;
        INSERT INTO rehearsal_169(section, verdict, subject, note)
        VALUES ('1 programme', 'OPEN',
                'an In-Charge must not log into another circle',
                'the insert SUCCEEDED');
      EXCEPTION WHEN OTHERS THEN
        RESET ROLE;
        INSERT INTO rehearsal_169(section, verdict, subject, note)
        VALUES ('1 programme', 'BLOCKED',
                'an In-Charge must not log into another circle', SQLERRM);
      END;
    END IF;
  END IF;

  -- ── §2 PUT A NEW PERSON ON A ROSTER ──────────────────────────────────────
  -- ⚠️ `authenticated` HAS NO SELECT ON `org_members` (the app reads
  -- `org_members_view`). Insert is a separate grant, so "can he read it back"
  -- and "can he add one" are different questions and only the second is asked
  -- here.
  IF v_ic IS NULL THEN
    INSERT INTO rehearsal_169(section, verdict, subject, note)
    VALUES ('2 roster', 'NONE', 'add a circle member', 'no In-Charge');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_ic)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO org_members (circle_id, member_type, rank, full_name)
      VALUES (v_circle, 'circle', 'karkunan', '__rehearsal_169__ New Karkun');
      RESET ROLE;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('2 roster', 'WORKS', 'the In-Charge can add a circle member', '');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('2 roster', 'BROKEN', 'the In-Charge can add a circle member', v_err);
    END;
  END IF;

  IF v_pocket IS NULL OR v_pic IS NULL THEN
    INSERT INTO rehearsal_169(section, verdict, subject, note)
    VALUES ('2 roster', 'NONE', 'add a pocket member',
            'no pocket, or no In-Charge seated on it');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_pic)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO org_members (pocket_id, member_type, rank, full_name)
      VALUES (v_pocket, 'pocket', 'karkunan', '__rehearsal_169__ New Pocket Member');
      RESET ROLE;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('2 roster', 'WORKS', 'a pocket member can be added', '');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('2 roster', 'BROKEN', 'a pocket member can be added', v_err);
    END;
  END IF;

  -- ── §3 MAKE SOMEBODY A RUFQA ─────────────────────────────────────────────
  IF v_nazim IS NULL OR v_member IS NULL THEN
    INSERT INTO rehearsal_169(section, verdict, subject, note)
    VALUES ('3 rufqa', 'NONE', 'promote to Rufqa', 'no Nazim or no member');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_nazim)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      -- Four named arguments, exactly as `NazimActions.clearRole` sends them.
      -- The fifth has a DEFAULT, so this resolves — asserted here because the
      -- Dart doc says the four-argument RPC "no longer exists", which would
      -- make this call fail if it were true.
      -- Rank goes through set_member_rank; assign_role does responsibility.
      -- Sending it 'roofka' is what NazimActions.clearRole did, and it raised
      -- 'Unknown role: roofka' every time the button was pressed.
      PERFORM set_member_rank(v_member, 'roofka');
      RESET ROLE;

      SELECT role INTO v_role FROM profiles WHERE id = v_member;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('3 rufqa',
              CASE WHEN v_role = 'roofka' THEN 'WORKS' ELSE 'BROKEN' END,
              'the Nazim can make a Rufqa',
              'role is now ' || COALESCE(v_role, 'null'));
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('3 rufqa', 'BROKEN', 'the Nazim can make a Rufqa', v_err);
    END;
  END IF;

  -- ── §4 APPOINTING AN IN-CHARGE MOVES THE SEAT ────────────────────────────
  -- The atomicity claim, checked from both ends: the newcomer gains the seat
  -- AND the incumbent loses it.
  IF v_nazim IS NULL OR v_member IS NULL OR v_ic IS NULL THEN
    INSERT INTO rehearsal_169(section, verdict, subject, note)
    VALUES ('4 seat', 'NONE', 'appointing moves the seat', 'not enough actors');
  ELSE
    SELECT is_circle_incharge INTO v_was_ic FROM profiles WHERE id = v_ic;

    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_nazim)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      PERFORM assign_role(v_member, 'circle_incharge', v_circle, NULL, NULL);
      RESET ROLE;

      SELECT is_circle_incharge INTO v_now_ic FROM profiles WHERE id = v_member;
      SELECT count(*) INTO v_n FROM profiles
       WHERE circle_id = v_circle AND is_circle_incharge AND is_active;

      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('4 seat',
              CASE WHEN v_now_ic AND v_n = 1 THEN 'WORKS' ELSE 'BROKEN' END,
              'one seat, and it changed hands',
              'newcomer holds it: ' || COALESCE(v_now_ic::text, 'null')
              || '; in-charges on that circle now: ' || v_n
              || ' (was ' || COALESCE(v_was_ic::text, '?') || ' for the old one)');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE; v_err := SQLERRM;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('4 seat', 'BROKEN', 'appointing moves the seat', v_err);
    END;
  END IF;

  -- ── §5 AND WHAT A MEMBER MUST NOT DO ─────────────────────────────────────
  IF v_plain IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_plain)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      PERFORM assign_role(v_plain, 'circle_incharge', v_circle, NULL, NULL);
      RESET ROLE;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('5 refused', 'OPEN', 'a member must not appoint himself',
              'the call SUCCEEDED');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('5 refused', 'BLOCKED', 'a member must not appoint himself',
              SQLERRM);
    END;

    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_plain)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      INSERT INTO org_members (circle_id, member_type, rank, full_name)
      VALUES (v_circle, 'circle', 'karkunan', '__rehearsal_169__ should fail');
      RESET ROLE;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('5 refused', 'OPEN', 'a member must not add to the roster',
              'the insert SUCCEEDED');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      INSERT INTO rehearsal_169(section, verdict, subject, note)
      VALUES ('5 refused', 'BLOCKED', 'a member must not add to the roster',
              SQLERRM);
    END;
  END IF;

EXCEPTION WHEN OTHERS THEN
  BEGIN RESET ROLE; EXCEPTION WHEN OTHERS THEN NULL; END;
  INSERT INTO rehearsal_169(section, verdict, subject, note)
  VALUES ('!', 'BROKEN', 'rehearsal aborted', SQLERRM);
END
$r$;

SELECT seq, section, verdict, subject, note
  FROM rehearsal_169
 ORDER BY
   CASE verdict WHEN 'OPEN' THEN 0 WHEN 'BROKEN' THEN 1 ELSE 2 END, seq;

ROLLBACK;
