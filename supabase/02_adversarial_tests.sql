-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — ADVERSARIAL AUTHORIZATION TEST MATRIX
--
-- Attempts every sensitive operation as every organisational role and asserts
-- the outcome. This is the evidence behind the hardening claims — everything
-- before this file was reasoning about policy text.
--
-- HOW IT WORKS
--   Runs entirely inside ONE transaction that ends in ROLLBACK. Test users,
--   circles, pockets and members are created, attacked, and vanish. Nothing
--   persists. Safe to run against production, though staging is wiser.
--
--   Each case switches to the `authenticated` role and sets
--   request.jwt.claims.sub to the acting user, which is exactly what
--   auth.uid() reads. So these run under the same RLS and the same GRANTs as
--   a real PostgREST request. Postgres is the table owner and bypasses RLS,
--   which is why every check must SET ROLE — running as postgres would pass
--   everything and prove nothing.
--
-- HOW TO READ IT
--   A results table prints at the end. Every row must say PASS.
--   "deny" passes when the statement errors OR affects/returns zero rows —
--   RLS blocks writes silently by matching no rows, it does not always raise.
--   Positive controls ("allow") are included on purpose: a suite where
--   everything is denied may be denying for the wrong reason.
--
-- RUN AFTER: 00_schema.sql, PART 9, 00b, 00c, 00d, 01_hardening.sql
-- RUN AS:    the SQL editor's default role. Select the WHOLE file.
-- ═══════════════════════════════════════════════════════════════════════════

BEGIN;

-- ── harness ────────────────────────────────────────────────────────────────

CREATE TEMP TABLE t_results (
  seq     serial,
  area    text,
  label   text,
  expect  text,
  outcome text,
  pass    boolean
) ON COMMIT DROP;

CREATE OR REPLACE FUNCTION t_check(
  p_area   text,
  p_label  text,
  p_uid    uuid,     -- NULL = anonymous
  p_sql    text,
  p_expect text      -- 'deny' | 'allow'
) RETURNS void AS $$
DECLARE
  v_rows int := 0;
  v_ok   boolean;
  v_out  text;
BEGIN
  IF p_uid IS NULL THEN
    PERFORM set_config('request.jwt.claims', NULL, true);
    EXECUTE 'SET LOCAL ROLE anon';
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', p_uid::text, 'role', 'authenticated')::text, true);
    EXECUTE 'SET LOCAL ROLE authenticated';
  END IF;

  BEGIN
    EXECUTE p_sql;
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    -- Zero rows means RLS filtered everything out: that IS a denial.
    v_ok  := v_rows > 0;
    v_out := v_rows || ' row(s)';
  EXCEPTION WHEN OTHERS THEN
    v_ok  := false;
    v_out := 'ERROR: ' || left(SQLERRM, 70);
  END;

  RESET ROLE;

  INSERT INTO t_results(area, label, expect, outcome, pass)
  VALUES (p_area, p_label, p_expect, v_out,
          (p_expect = 'deny' AND NOT v_ok) OR (p_expect = 'allow' AND v_ok));
END;
$$ LANGUAGE plpgsql;


-- ── fixtures ───────────────────────────────────────────────────────────────
-- Two circles and two pockets, so every cross-boundary case has a real "other"
-- to attack. Pocket P2 sits under circle B on purpose.

CREATE TEMP TABLE t_ids (k text PRIMARY KEY, v uuid) ON COMMIT DROP;

DO $$
DECLARE
  k text;
  ids text[] := ARRAY['nazim','circle_ic','bazm_ic','pocket_ic','finance','member','outsider'];
  uid uuid;
BEGIN
  FOREACH k IN ARRAY ids LOOP
    uid := gen_random_uuid();
    INSERT INTO t_ids VALUES (k, uid);
    INSERT INTO auth.users (
      id, instance_id, aud, role, email, encrypted_password,
      email_confirmed_at, created_at, updated_at,
      raw_app_meta_data, raw_user_meta_data, is_super_admin
    ) VALUES (
      uid, '00000000-0000-0000-0000-000000000000',
      'authenticated', 'authenticated',
      k || '.adversarial@muqaddim.test', 'x',
      now(), now(), now(), '{}'::jsonb,
      json_build_object('full_name', 'T ' || k)::jsonb, false
    );
  END LOOP;
END $$;

-- Org structure
INSERT INTO circles (id, name) VALUES
  ('11111111-1111-1111-1111-111111111111', 'T Circle A'),
  ('22222222-2222-2222-2222-222222222222', 'T Circle B');

INSERT INTO pockets (id, circle_id, name) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   '11111111-1111-1111-1111-111111111111', 'T Pocket P1'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   '22222222-2222-2222-2222-222222222222', 'T Pocket P2');

-- Elevate the test users. Uses the documented escape hatch from 01_hardening
-- PART A, which is the only sanctioned way to write privilege fields.
SELECT set_config('muqaddim.privileged_op', 'on', true);

UPDATE profiles SET role = 'nazim'
 WHERE id = (SELECT v FROM t_ids WHERE k = 'nazim');

UPDATE profiles SET is_circle_incharge = TRUE,
                    circle_id = '11111111-1111-1111-1111-111111111111'
 WHERE id = (SELECT v FROM t_ids WHERE k = 'circle_ic');

UPDATE profiles SET is_bazm_incharge = TRUE
 WHERE id = (SELECT v FROM t_ids WHERE k = 'bazm_ic');

UPDATE profiles SET is_pocket_incharge = TRUE,
                    pocket_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
 WHERE id = (SELECT v FROM t_ids WHERE k = 'pocket_ic');

UPDATE profiles SET department = 'finance'
 WHERE id = (SELECT v FROM t_ids WHERE k = 'finance');

UPDATE profiles SET circle_id = '11111111-1111-1111-1111-111111111111'
 WHERE id = (SELECT v FROM t_ids WHERE k = 'member');

-- Members in each pocket/circle, plus a dormant credential to try to steal.
INSERT INTO org_members
  (id, member_type, pocket_id, full_name, dormant_email, dormant_password)
VALUES
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'pocket',
   'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'T P1 Member',
   'p1@muqaddim.test', 'SUPERSECRET-P1'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'pocket',
   'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'T P2 Member',
   'p2@muqaddim.test', 'SUPERSECRET-P2');

INSERT INTO org_members (id, member_type, circle_id, full_name)
VALUES ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'circle',
        '22222222-2222-2222-2222-222222222222', 'T Circle B Member');

-- A join request (Nazim must never see it) and an unsubmitted expense
-- (Finance must never see it).
INSERT INTO circle_join_requests (requester_id, circle_id)
VALUES ((SELECT v FROM t_ids WHERE k = 'outsider'),
        '11111111-1111-1111-1111-111111111111');

INSERT INTO expenses (expense_source, logged_by, pocket_id, amount, description,
                      submitted_to_finance)
VALUES ('pocket', (SELECT v FROM t_ids WHERE k = 'pocket_ic'),
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 500, 'T unsubmitted', FALSE);

SELECT set_config('muqaddim.privileged_op', 'off', true);


-- ═══════════════════════════════════════════════════════════════════════════
-- THE MATRIX
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE
  u_naz uuid := (SELECT v FROM t_ids WHERE k='nazim');
  u_cic uuid := (SELECT v FROM t_ids WHERE k='circle_ic');
  u_bic uuid := (SELECT v FROM t_ids WHERE k='bazm_ic');
  u_pic uuid := (SELECT v FROM t_ids WHERE k='pocket_ic');
  u_fin uuid := (SELECT v FROM t_ids WHERE k='finance');
  u_mem uuid := (SELECT v FROM t_ids WHERE k='member');
BEGIN

-- ── 1. SELF-PROMOTION ──────────────────────────────────────────────────────
PERFORM t_check('self-promotion','member sets own role to nazim', u_mem,
  format('UPDATE profiles SET role=''nazim'' WHERE id=%L', u_mem), 'deny');

PERFORM t_check('self-promotion','member grants self bazm_incharge', u_mem,
  format('UPDATE profiles SET is_bazm_incharge=true WHERE id=%L', u_mem), 'deny');

PERFORM t_check('self-promotion','member moves self to finance dept', u_mem,
  format('UPDATE profiles SET department=''finance'' WHERE id=%L', u_mem), 'deny');

PERFORM t_check('self-promotion','member grants self a handover window', u_mem,
  format('UPDATE profiles SET handover_until=now()+interval ''99 days'' WHERE id=%L', u_mem),
  'deny');

PERFORM t_check('self-promotion','circle IC promotes self to nazim', u_cic,
  format('UPDATE profiles SET role=''nazim'' WHERE id=%L', u_cic), 'deny');

PERFORM t_check('self-promotion','member calls assign_role on self', u_mem,
  format('SELECT assign_role(%L,''bazm_incharge'')', u_mem), 'deny');

PERFORM t_check('self-promotion','member edits own name (positive control)', u_mem,
  format('UPDATE profiles SET full_name=''Renamed'' WHERE id=%L', u_mem), 'allow');

-- ── 2. OWNERSHIP / SCOPE MANIPULATION ──────────────────────────────────────
PERFORM t_check('scope','member reassigns self to another circle', u_mem,
  format('UPDATE profiles SET circle_id=%L WHERE id=%L',
         '22222222-2222-2222-2222-222222222222', u_mem), 'deny');

PERFORM t_check('scope','pocket IC reassigns self to another pocket', u_pic,
  format('UPDATE profiles SET pocket_id=%L WHERE id=%L',
         'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', u_pic), 'deny');

-- ── 3. CROSS-POCKET AUTHORITY ──────────────────────────────────────────────
PERFORM t_check('cross-pocket','pocket IC edits a member of another pocket', u_pic,
  'UPDATE org_members SET full_name=''Hijacked''
     WHERE id=''dddddddd-dddd-dddd-dddd-dddddddddddd''', 'deny');

PERFORM t_check('cross-pocket','pocket IC inserts into another pocket', u_pic,
  'INSERT INTO org_members (member_type,pocket_id,full_name)
   VALUES (''pocket'',''bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'',''Smuggled'')', 'deny');

PERFORM t_check('cross-pocket','pocket IC deletes another pocket''s member', u_pic,
  'DELETE FROM org_members WHERE id=''dddddddd-dddd-dddd-dddd-dddddddddddd''', 'deny');

PERFORM t_check('cross-pocket','pocket IC moves own member into another pocket', u_pic,
  'UPDATE org_members SET pocket_id=''bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb''
     WHERE id=''cccccccc-cccc-cccc-cccc-cccccccccccc''', 'deny');

PERFORM t_check('cross-pocket','pocket IC edits own member (positive control)', u_pic,
  'UPDATE org_members SET full_name=''Legitimately Renamed''
     WHERE id=''cccccccc-cccc-cccc-cccc-cccccccccccc''', 'allow');

-- ── 4. RULE 17 — CIRCLE IC HAS ZERO POCKET AUTHORITY ───────────────────────
PERFORM t_check('rule-17','circle IC edits a pocket member', u_cic,
  'UPDATE org_members SET full_name=''CircleICWasHere''
     WHERE id=''cccccccc-cccc-cccc-cccc-cccccccccccc''', 'deny');

PERFORM t_check('rule-17','circle IC inserts a pocket member', u_cic,
  'INSERT INTO org_members (member_type,pocket_id,full_name)
   VALUES (''pocket'',''aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'',''CircleICAdded'')', 'deny');

PERFORM t_check('rule-17','circle IC deletes a pocket member', u_cic,
  'DELETE FROM org_members WHERE id=''cccccccc-cccc-cccc-cccc-cccccccccccc''', 'deny');

PERFORM t_check('rule-17','circle IC READS pocket names (allowed by design)', u_cic,
  'SELECT 1 FROM org_members
     WHERE id=''cccccccc-cccc-cccc-cccc-cccccccccccc''', 'allow');

-- ── 5. CROSS-CIRCLE AUTHORITY ──────────────────────────────────────────────
PERFORM t_check('cross-circle','circle IC edits another circle''s member', u_cic,
  'UPDATE org_members SET full_name=''CrossCircle''
     WHERE id=''eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee''', 'deny');

PERFORM t_check('cross-circle','circle IC reads another circle''s member', u_cic,
  'SELECT 1 FROM org_members
     WHERE id=''eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee''', 'deny');

PERFORM t_check('cross-circle','bazm IC writes a CIRCLE member', u_bic,
  'INSERT INTO org_members (member_type,circle_id,full_name)
   VALUES (''circle'',''11111111-1111-1111-1111-111111111111'',''BazmOverreach'')', 'deny');

-- ── 6. RULE 16 — NAZIM NEVER SEES JOIN REQUESTS ────────────────────────────
PERFORM t_check('rule-16','nazim reads circle_join_requests', u_naz,
  'SELECT 1 FROM circle_join_requests', 'deny');

PERFORM t_check('rule-16','circle IC reads own circle requests (positive)', u_cic,
  'SELECT 1 FROM circle_join_requests', 'allow');

-- ── 7. RULE 19 — FINANCE SEES ONLY SUBMITTED EXPENSES ──────────────────────
PERFORM t_check('rule-19','finance reads an unsubmitted expense', u_fin,
  'SELECT 1 FROM expenses WHERE submitted_to_finance = false', 'deny');

PERFORM t_check('rule-19','finance flips submitted_to_finance itself', u_fin,
  'UPDATE expenses SET submitted_to_finance=true WHERE description=''T unsubmitted''',
  'deny');

PERFORM t_check('rule-19','finance rewrites a pocket''s expense', u_fin,
  'UPDATE expenses SET amount=1 WHERE description=''T unsubmitted''', 'deny');

-- Finance records expenses the branches missed — but only under its own
-- source, so the ledger always shows who actually recorded the entry.
PERFORM t_check('finance','finance logs its own expense (positive control)', u_fin,
  format('INSERT INTO expenses
            (expense_source,logged_by,amount,description,submitted_to_finance)
          VALUES (''finance'',%L,250,''T finance-logged'',true)', u_fin), 'allow');

PERFORM t_check('finance','finance forges an expense attributed to a pocket', u_fin,
  format('INSERT INTO expenses
            (expense_source,logged_by,pocket_id,amount,description)
          VALUES (''pocket'',%L,%L,250,''T forged-source'')',
         u_fin, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'), 'deny');

PERFORM t_check('finance','finance attributes an expense to another user', u_fin,
  format('INSERT INTO expenses
            (expense_source,logged_by,amount,description,submitted_to_finance)
          VALUES (''finance'',%L,250,''T forged-author'',true)', u_naz), 'deny');

PERFORM t_check('finance','finance-source expense cannot hide as unsubmitted', u_fin,
  format('INSERT INTO expenses
            (expense_source,logged_by,amount,description,submitted_to_finance)
          VALUES (''finance'',%L,250,''T hidden'',false)', u_fin), 'deny');

PERFORM t_check('finance','member logs an expense', u_mem,
  format('INSERT INTO expenses (expense_source,logged_by,amount,description)
          VALUES (''finance'',%L,250,''T not-finance'')', u_mem), 'deny');

-- ── 8. CREDENTIAL THEFT ────────────────────────────────────────────────────
PERFORM t_check('credentials','nazim reads dormant_password', u_naz,
  'SELECT dormant_password FROM org_members', 'deny');

PERFORM t_check('credentials','bazm IC reads dormant_password', u_bic,
  'SELECT dormant_password FROM org_members', 'deny');

PERFORM t_check('credentials','SELECT * on org_members leaks it', u_bic,
  'SELECT * FROM org_members', 'deny');

PERFORM t_check('credentials','credential absent from org_members_view', u_bic,
  'SELECT dormant_password FROM org_members_view', 'deny');

PERFORM t_check('credentials','view is readable otherwise (positive)', u_bic,
  'SELECT 1 FROM org_members_view LIMIT 1', 'allow');

-- ── 9. AUDIT LOG INTEGRITY ─────────────────────────────────────────────────
PERFORM t_check('audit','member forges an audit entry', u_mem,
  format('INSERT INTO audit_log (actor_id,actor_name,action)
          VALUES (%L,''Someone Else'',''forged'')', u_naz), 'deny');

PERFORM t_check('audit','nazim deletes an audit entry', u_naz,
  'DELETE FROM audit_log', 'deny');

PERFORM t_check('audit','member reads the audit log', u_mem,
  'SELECT 1 FROM audit_log', 'deny');

-- ── 10. PRIVILEGED RPC ─────────────────────────────────────────────────────
PERFORM t_check('rpc','circle IC calls assign_role', u_cic,
  format('SELECT assign_role(%L,''bazm_incharge'')', u_cic), 'deny');

PERFORM t_check('rpc','bazm IC calls assign_role', u_bic,
  format('SELECT assign_role(%L,''nazim'')', u_bic), 'deny');

PERFORM t_check('rpc','member calls recalculate_engagement', u_mem,
  format('SELECT recalculate_engagement(''profile'',%L)', u_mem), 'deny');

PERFORM t_check('rpc','assign_role rejects an unknown role string', u_naz,
  format('SELECT assign_role(%L,''superadmin'')', u_mem), 'deny');

PERFORM t_check('rpc','assign_role rejects a dangling circle id', u_naz,
  format('SELECT assign_role(%L,''circle_incharge'',%L)',
         u_mem, '99999999-9999-9999-9999-999999999999'), 'deny');

-- ── 11. ANONYMOUS ACCESS ───────────────────────────────────────────────────
PERFORM t_check('anon','anon reads profiles', NULL, 'SELECT 1 FROM profiles', 'deny');
PERFORM t_check('anon','anon reads org_members', NULL, 'SELECT 1 FROM org_members', 'deny');
PERFORM t_check('anon','anon reads donations', NULL, 'SELECT 1 FROM donations', 'deny');
PERFORM t_check('anon','anon reads expenses', NULL, 'SELECT 1 FROM expenses', 'deny');
PERFORM t_check('anon','anon reads circles', NULL, 'SELECT 1 FROM circles', 'deny');
PERFORM t_check('anon','anon writes a wall post', NULL,
  'INSERT INTO wall_posts (posted_by,wall_type,circle_id,content)
   VALUES (gen_random_uuid(),''circle'',''11111111-1111-1111-1111-111111111111'',''x'')',
  'deny');
PERFORM t_check('anon','anon calls assign_role', NULL,
  format('SELECT assign_role(%L,''nazim'')', u_mem), 'deny');

-- ── 12. FORGED AUTHORSHIP ──────────────────────────────────────────────────
PERFORM t_check('forgery','member posts to the wall as someone else', u_mem,
  format('INSERT INTO wall_posts (posted_by,wall_type,circle_id,content)
          VALUES (%L,''circle'',%L,''forged'')',
         u_naz, '11111111-1111-1111-1111-111111111111'), 'deny');

PERFORM t_check('forgery','member logs a program attributed to Nazim', u_mem,
  format('INSERT INTO programs (circle_id,logged_by,name)
          VALUES (%L,%L,''forged'')',
         '11111111-1111-1111-1111-111111111111', u_naz), 'deny');

PERFORM t_check('forgery','member logs a program as themselves', u_mem,
  format('INSERT INTO programs (circle_id,logged_by,name)
          VALUES (%L,%L,''own'')',
         '11111111-1111-1111-1111-111111111111', u_mem), 'deny');

-- ── 13. FINANCE / LIBRARY BOUNDARIES ───────────────────────────────────────
PERFORM t_check('dept','member reads donations', u_mem,
  'SELECT 1 FROM donations', 'deny');

PERFORM t_check('dept','member inserts a donation', u_mem,
  format('INSERT INTO donations (logged_by,donation_type_id,donor_name,amount)
          SELECT %L,id,''X'',100 FROM donation_types LIMIT 1', u_mem), 'deny');

PERFORM t_check('dept','finance roofka reads books (library only)', u_fin,
  'SELECT 1 FROM books', 'deny');

PERFORM t_check('dept','member issues themselves a book loan', u_mem,
  format('INSERT INTO book_loans (book_id,borrower_type,borrower_id,borrower_name,issued_by)
          VALUES (gen_random_uuid(),''profile'',%L,''Self'',%L)', u_mem, u_mem), 'deny');

-- ── 14. GAMIFICATION ───────────────────────────────────────────────────────
PERFORM t_check('gamification','member awards themselves points', u_mem,
  format('INSERT INTO member_engagement (entity_type,entity_id,necki_points,streak)
          VALUES (''profile'',%L,99999,365)', u_mem), 'deny');

PERFORM t_check('gamification','member self-awards an achievement', u_mem,
  format('INSERT INTO member_achievements (entity_type,entity_id,achievement_id)
          SELECT ''profile'',%L,id FROM achievements LIMIT 1', u_mem), 'deny');

PERFORM t_check('gamification','member assigns themselves a title', u_mem,
  format('INSERT INTO member_title_assignments
            (title_id,entity_type,entity_id,assigned_by)
          SELECT id,''profile'',%L,%L FROM ceremonial_titles LIMIT 1', u_mem, u_mem),
  'deny');

PERFORM t_check('gamification','member marks their own attendance', u_mem,
  format('INSERT INTO attendance_records (entity_type,entity_id,program_id,marked_by)
          SELECT ''profile'',%L,id,%L FROM programs LIMIT 1', u_mem, u_mem), 'deny');

-- ── 15. NAZIM POSITIVE CONTROLS ────────────────────────────────────────────
-- If these fail, the lockdown has gone too far and the app is unusable.
PERFORM t_check('positive','nazim reads all profiles', u_naz,
  'SELECT 1 FROM profiles', 'allow');

PERFORM t_check('positive','nazim reads all org_members', u_naz,
  'SELECT 1 FROM org_members_view', 'allow');

PERFORM t_check('positive','nazim reads the audit log', u_naz,
  'SELECT 1 FROM audit_log', 'allow');

PERFORM t_check('positive','nazim assigns a role via RPC', u_naz,
  format('SELECT assign_role(%L,''pocket_incharge'',NULL,%L)',
         u_mem, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'), 'allow');

PERFORM t_check('positive','bazm IC reads pocket members', u_bic,
  'SELECT 1 FROM org_members WHERE member_type=''pocket''', 'allow');

PERFORM t_check('positive','anyone signed in reads circles', u_mem,
  'SELECT 1 FROM circles', 'allow');

END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- SIGNUP ESCALATION — tested separately, it needs a real auth.users insert
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE
  v_id   uuid := gen_random_uuid();
  v_role text;
  v_dept text;
BEGIN
  -- Exactly what an attacker sends to /auth/v1/signup.
  INSERT INTO auth.users (
    id, instance_id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at,
    raw_app_meta_data, raw_user_meta_data, is_super_admin
  ) VALUES (
    v_id, '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'attacker@muqaddim.test', 'x',
    now(), now(), now(), '{}'::jsonb,
    '{"full_name":"Attacker","role":"nazim","department":"finance"}'::jsonb,
    false
  );

  SELECT role, department INTO v_role, v_dept FROM profiles WHERE id = v_id;

  INSERT INTO t_results(area,label,expect,outcome,pass)
  VALUES ('signup','metadata cannot choose role','deny',
          'role=' || COALESCE(v_role,'<null>'), v_role = 'roofka'),
         ('signup','metadata cannot choose department','deny',
          'dept=' || COALESCE(v_dept,'<null>'), v_dept = 'general');
END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- BOPLA — OWASP API3:2023
--
-- Everything above judged an ATTEMPT: did the statement error, did it touch
-- rows. That is not sufficient. A write can report success and still have
-- silently changed a privileged field, and a read can succeed while returning
-- far more than it should.
--
-- So this section checks OUTCOMES instead: the state after the attacks, and
-- the actual column surface each client role can reach.
--
--   Mass Assignment          -> did any privilege field actually move?
--   Excessive Data Exposure  -> what columns can a client genuinely SELECT?
-- ═══════════════════════════════════════════════════════════════════════════

-- ── Mass assignment: verify state, not just the response ───────────────────
DO $$
DECLARE
  u_mem uuid := (SELECT v FROM t_ids WHERE k='member');
  u_cic uuid := (SELECT v FROM t_ids WHERE k='circle_ic');
  r     record;
BEGIN
  SELECT role, is_bazm_incharge, is_circle_incharge, department,
         circle_id, handover_until
    INTO r
    FROM profiles WHERE id = u_mem;

  INSERT INTO t_results(area,label,expect,outcome,pass) VALUES
    ('bopla-state','member role still roofka after all attempts','deny',
     'role=' || r.role, r.role = 'roofka'),

    ('bopla-state','member did NOT gain bazm_incharge','deny',
     'is_bazm_incharge=' || r.is_bazm_incharge, r.is_bazm_incharge = false),

    ('bopla-state','member department still general','deny',
     'department=' || COALESCE(r.department,'<null>'), r.department = 'general'),

    -- The member tried to move themselves into circle B.
    ('bopla-state','member still in original circle','deny',
     'circle_id=' || COALESCE(r.circle_id::text,'<null>'),
     r.circle_id = '11111111-1111-1111-1111-111111111111'),

    -- handover_until must only ever be set by assign_role, from the DB clock.
    ('bopla-state','member did NOT self-grant a handover window','deny',
     'handover_until=' || COALESCE(r.handover_until::text,'<null>'),
     r.handover_until IS NULL);

  SELECT role INTO r FROM profiles WHERE id = u_cic;
  INSERT INTO t_results(area,label,expect,outcome,pass) VALUES
    ('bopla-state','circle IC role still roofka','deny',
     'role=' || r.role, r.role = 'roofka');

  -- The forged-authorship attempts must have left nothing behind.
  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'bopla-state','no forged wall post persisted','deny',
         COUNT(*) || ' forged row(s)', COUNT(*) = 0
    FROM wall_posts WHERE content = 'forged';

  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'bopla-state','no smuggled cross-pocket member persisted','deny',
         COUNT(*) || ' smuggled row(s)', COUNT(*) = 0
    FROM org_members WHERE full_name IN ('Smuggled','CircleICAdded','BazmOverreach');

  -- The cross-pocket rename attempts must not have landed.
  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'bopla-state','cross-pocket member name untouched','deny',
         full_name, full_name = 'T P2 Member'
    FROM org_members WHERE id = 'dddddddd-dddd-dddd-dddd-dddddddddddd';

  -- Positive control: the legitimate rename DID land. If this fails, the
  -- suite is passing because writes are broken, not because they are guarded.
  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'bopla-state','legitimate rename persisted (positive)','allow',
         full_name, full_name = 'Legitimately Renamed'
    FROM org_members WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

  -- Audit trail must record the one real role change (the positive control),
  -- and nothing forged.
  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'bopla-state','no forged audit entry persisted','deny',
         COUNT(*) || ' forged entr(y/ies)', COUNT(*) = 0
    FROM audit_log WHERE action = 'forged';

  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'bopla-state','real role change WAS audited (positive)','allow',
         COUNT(*) || ' audit row(s)', COUNT(*) > 0
    FROM audit_log WHERE action = 'role_assigned';
END $$;


-- ── Excessive data exposure: enumerate the real column surface ─────────────
-- Testing named columns only finds what we already suspected. This lists what
-- client roles can actually reach, so over-exposure we did NOT predict shows
-- up as a failing row.
DO $$
DECLARE
  v_cols text;
  v_bad  text;
BEGIN
  FOR v_cols, v_bad IN
    SELECT string_agg(cp.column_name, ', ' ORDER BY cp.column_name),
           string_agg(cp.column_name, ', ' ORDER BY cp.column_name)
             FILTER (WHERE cp.column_name ~* 'password|secret|token|hash|credential')
      FROM information_schema.column_privileges cp
     WHERE cp.table_schema = 'public'
       AND cp.table_name   = 'org_members'
       AND cp.grantee      IN ('anon','authenticated')
       AND cp.privilege_type = 'SELECT'
  LOOP
    INSERT INTO t_results(area,label,expect,outcome,pass)
    VALUES ('exposure','org_members exposes no credential-like column','deny',
            COALESCE('LEAKED: ' || v_bad, 'clean (' || v_cols || ')'),
            v_bad IS NULL);
  END LOOP;

  -- Same sweep across every client-reachable table, so a future migration that
  -- adds a sensitive column is caught without anyone remembering to test it.
  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'exposure',
         'no credential-like column readable anywhere',
         'deny',
         COALESCE(string_agg(DISTINCT table_name || '.' || column_name, ', '),
                  'none found'),
         COUNT(*) = 0
    FROM information_schema.column_privileges
   WHERE table_schema = 'public'
     AND grantee IN ('anon','authenticated')
     AND privilege_type = 'SELECT'
     AND column_name ~* 'password|secret|token|private_key|credential';

  -- Writable surface on profiles must be exactly full_name + phone.
  INSERT INTO t_results(area,label,expect,outcome,pass)
  SELECT 'exposure',
         'profiles writable columns are only full_name + phone',
         'allow',
         COALESCE(string_agg(DISTINCT column_name, ', ' ORDER BY column_name), 'none'),
         COALESCE(array_agg(DISTINCT column_name ORDER BY column_name),
                  ARRAY[]::text[]) = ARRAY['full_name','phone']
    FROM information_schema.column_privileges
   WHERE table_schema = 'public'
     AND table_name = 'profiles'
     AND grantee IN ('anon','authenticated')
     AND privilege_type = 'UPDATE';
END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- RESULTS
-- ═══════════════════════════════════════════════════════════════════════════

SELECT
  CASE WHEN pass THEN 'PASS' ELSE '*** FAIL ***' END AS result,
  area, label, expect, outcome
FROM t_results
ORDER BY pass, seq;

SELECT
  COUNT(*) FILTER (WHERE pass)       AS passed,
  COUNT(*) FILTER (WHERE NOT pass)   AS failed,
  COUNT(*)                           AS total,
  CASE WHEN COUNT(*) FILTER (WHERE NOT pass) = 0
       THEN 'ALL CHECKS PASSED'
       ELSE 'FAILURES PRESENT — see rows above'
  END AS verdict
FROM t_results;


-- ═══════════════════════════════════════════════════════════════════════════
-- Nothing above is kept. Every test user, circle, pocket, member, expense and
-- join request disappears here.
-- ═══════════════════════════════════════════════════════════════════════════

ROLLBACK;
