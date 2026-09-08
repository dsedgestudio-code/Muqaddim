-- 167 — THE SEAL, EXERCISED WITH A SECOND TENANT. Rehearsal: it ROLLS BACK.
--
-- ── WHY THIS EXISTS ─────────────────────────────────────────────────────────
--
-- The live database has exactly one halqa. Every one of the 43 RESTRICTIVE
-- `halqa_seal` policies therefore routes through `can_see_halqa()` having only
-- ever been asked questions whose answer is TRUE. A seal that works and a seal
-- that is accidentally wide open are indistinguishable on that data, and
-- `test/integration/isolation_test.dart` does not close the gap — it signs in
-- as two members of two different CIRCLES and contains the word "halqa" zero
-- times. It proves circle scoping, not tenant scoping.
--
-- Patch 156 §verify already does this for ONE table (`circles`). This is the
-- sweep: every sealed table, both directions, plus the exception the product
-- deliberately makes for the library, plus the Ilaqa tier on top.
--
-- ── ⚠️ IT DISCOVERS THE TABLES THE WAY THE SEAL DOES ───────────────────────
--
-- The table list below is the SAME query 156 uses to decide what to seal: every
-- RLS-enabled public table carrying a `halqa_id`, plus `audit_log`. A
-- hand-written list would pass forever while a 44th table added next year went
-- untested — which is the failure this patch exists to catch, one level up.
--
-- ── ⚠️ AND IT DISTINGUISHES "SEALED" FROM "EMPTY" ──────────────────────────
--
-- Reading zero rows across the boundary proves nothing about a table the other
-- halqa has no rows in. Every table is therefore counted TWICE: once as the
-- owner (RLS bypassed) to learn whether there was anything to hide, and once as
-- the other tenant under RLS. A table with nothing in it is reported NONE, not
-- OK. Only the tables that actually had something to leak count as proof.
--
-- ── HOW TO READ THE RESULT ──────────────────────────────────────────────────
--
--   PROVED — the other halqa has rows here and this tenant saw none of them.
--   NONE   — nothing on the other side; the seal is untested for this table.
--   LEAK   — rows crossed the boundary. This is a security defect.
--   ERROR  — the read itself failed; look at the note.
--
-- Nothing is kept: the whole script runs inside a transaction that rolls back.

BEGIN;

CREATE TEMP TABLE rehearsal_167 (
  seq     SERIAL,
  section TEXT,
  verdict TEXT,
  subject TEXT,
  note    TEXT
) ON COMMIT DROP;

DO $r$
DECLARE
  r          RECORD;
  v_a        UUID;   -- the existing halqa (Paposh)
  v_nazim_a  UUID;
  v_b        UUID;   -- the one this rehearsal creates
  v_nazim_b  UUID := gen_random_uuid();
  v_head     UUID := gen_random_uuid();
  v_ilaqa    UUID;
  v_sql      TEXT;
  v_err      TEXT;
  v_exists   BIGINT;
  v_seen     BIGINT;
  v_back     BIGINT;
  v_proved   INT := 0;
  v_none     INT := 0;
  v_leaked   INT := 0;
BEGIN
  SELECT id INTO v_a FROM halqas ORDER BY created_at LIMIT 1;
  SELECT id INTO v_nazim_a FROM profiles
   WHERE role = 'nazim' AND is_active AND halqa_id = v_a LIMIT 1;

  IF v_a IS NULL OR v_nazim_a IS NULL THEN
    INSERT INTO rehearsal_167(section, verdict, subject, note)
    VALUES ('setup', 'ERROR', 'fixtures',
            'no halqa or no seated nazim to rehearse against');
    RETURN;
  END IF;

  -- ── §1 A SECOND TENANT, BY THE REAL PATH ─────────────────────────────────
  -- `add_nazim` is what the app calls. Founding the halqa by hand would prove
  -- the seal against a shape the product never actually creates.
  INSERT INTO auth.users (id, instance_id, aud, role, email,
                          encrypted_password, created_at, updated_at,
                          raw_user_meta_data)
  VALUES
    (v_nazim_b, '00000000-0000-0000-0000-000000000000', 'authenticated',
     'authenticated', 'r167a@example.invalid', 'x', NOW(), NOW(),
     '{"full_name":"Rehearsal Nazim"}'::jsonb),
    (v_head, '00000000-0000-0000-0000-000000000000', 'authenticated',
     'authenticated', 'r167b@example.invalid', 'x', NOW(), NOW(),
     '{"full_name":"Rehearsal Region Head"}'::jsonb);

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim_a)::text, true);
  v_b := add_nazim(v_nazim_b, 'Rehearsal Halqa');

  INSERT INTO circles (name, halqa_id) VALUES ('Rehearsal Circle', v_b);

  INSERT INTO rehearsal_167(section, verdict, subject, note)
  VALUES ('1 setup', 'INFO', 'second halqa',
          'created ' || v_b::text || ' beside ' || v_a::text);

  -- ── §2 THE SWEEP ─────────────────────────────────────────────────────────
  FOR r IN
    SELECT cls.relname AS t
      FROM pg_class cls JOIN pg_namespace n ON n.oid = cls.relnamespace
     WHERE n.nspname = 'public' AND cls.relkind = 'r' AND cls.relrowsecurity
       AND (EXISTS (SELECT 1 FROM information_schema.columns co
                     WHERE co.table_name = cls.relname
                       AND co.column_name = 'halqa_id')
            OR cls.relname = 'audit_log')
     ORDER BY cls.relname
  LOOP
    -- `audit_log` has no halqa_id of its own; 154 scopes it by whose action was
    -- recorded, so it has to be asked a different question.
    IF r.t = 'audit_log' THEN
      v_sql := 'SELECT count(*) FROM audit_log WHERE actor_id IN '
            || '(SELECT pr.id FROM profiles pr WHERE pr.halqa_id = $1)';
    ELSE
      v_sql := format('SELECT count(*) FROM %I WHERE halqa_id = $1', r.t);
    END IF;

    -- As the owner: was there anything here to hide?
    EXECUTE v_sql INTO v_exists USING v_a;

    -- As the OTHER tenant's Nazim, under RLS. The Nazim deliberately, because
    -- he is the role `is_nazim()` used to wave through before 155.
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_nazim_b)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      EXECUTE v_sql INTO v_seen USING v_a;
      RESET ROLE;
    EXCEPTION
      -- ⚠️ REFUSED OUTRIGHT IS NOT A FAILURE, IT IS A STRONGER PASS.
      -- `authenticated` has no SELECT grant on `org_members` at all (the app
      -- reads `org_members_view`), so the seal never even gets asked. Reporting
      -- that as ERROR invites someone to 'fix' it by granting the table.
      WHEN insufficient_privilege THEN
        RESET ROLE;
        v_seen := -2;
      WHEN OTHERS THEN
        RESET ROLE;
        v_seen := -1;
        v_err  := SQLERRM;
    END;

    IF v_seen = -2 THEN
      v_proved := v_proved + 1;
      INSERT INTO rehearsal_167(section, verdict, subject, note)
      VALUES ('2 sweep', 'DENIED', r.t,
              'authenticated cannot read this table at all');
    ELSIF v_seen < 0 THEN
      INSERT INTO rehearsal_167(section, verdict, subject, note)
      VALUES ('2 sweep', 'ERROR', r.t, v_err);
    ELSIF v_seen > 0 THEN
      v_leaked := v_leaked + 1;
      INSERT INTO rehearsal_167(section, verdict, subject, note)
      VALUES ('2 sweep', 'LEAK', r.t,
              v_seen || ' of ' || v_exists || ' rows crossed the boundary');
    ELSIF v_exists = 0 THEN
      v_none := v_none + 1;
      INSERT INTO rehearsal_167(section, verdict, subject, note)
      VALUES ('2 sweep', 'NONE', r.t, 'nothing on the other side to hide');
    ELSE
      v_proved := v_proved + 1;
      INSERT INTO rehearsal_167(section, verdict, subject, note)
      VALUES ('2 sweep', 'PROVED', r.t, v_exists || ' rows hidden');
    END IF;
  END LOOP;

  INSERT INTO rehearsal_167(section, verdict, subject, note)
  VALUES ('2 sweep',
          CASE WHEN v_leaked > 0 THEN 'LEAK' ELSE 'OK' END,
          'summary',
          v_proved || ' tables proved, ' || v_none || ' untestable (no data), '
          || v_leaked || ' leaked');

  -- ── §3 AND BACK THE OTHER WAY ────────────────────────────────────────────
  -- A seal that only holds in one direction is not a seal. The new halqa has
  -- one circle, so this direction has something real to hide.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim_a)::text, true);
  BEGIN
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO v_back FROM circles WHERE halqa_id = v_b;
    RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    v_back := -1;
  END;

  INSERT INTO rehearsal_167(section, verdict, subject, note)
  VALUES ('3 reverse',
          CASE WHEN v_back = 0 THEN 'PROVED' ELSE 'LEAK' END,
          'circles',
          'the original halqa''s Nazim saw ' || v_back
          || ' of the new halqa''s circles');

  -- ── §4 THE SHELF IS SHARED ON PURPOSE ────────────────────────────────────
  -- ⚠️ THE LIBRARY IS THE ONE DELIBERATE HOLE, AND IT IS NARROWER THAN "THE
  -- LIBRARY". `books` carries no halqa_id and is universal (patch 103), so a
  -- new halqa inherits the whole catalogue. `book_loans` and `book_requests` DO
  -- carry one and are sealed like everything else — who borrowed what is a
  -- tenant's own business. A test asserting "nothing is visible across halqas"
  -- would fail here and get "fixed" by sealing the catalogue, which would
  -- silently undo a product decision.
  -- ⚠️ SEEDED, BECAUSE AN EMPTY SHELF PROVES NOTHING. The live catalogue has
  -- no rows, so 'the new halqa sees 0 of 0 titles' would report NONE forever
  -- and the one deliberate hole in the seal would stay untested. This row rolls
  -- back with everything else.
  INSERT INTO books (title) VALUES ('__rehearsal_167__');
  SELECT count(*) INTO v_exists FROM books;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim_b)::text, true);
  BEGIN
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO v_seen FROM books;
    RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    v_seen := -1;
  END;

  INSERT INTO rehearsal_167(section, verdict, subject, note)
  VALUES ('4 library',
          CASE WHEN v_exists = 0 THEN 'NONE'
               WHEN v_seen = v_exists THEN 'PROVED'
               ELSE 'FAIL' END,
          'books are universal',
          'the new halqa sees ' || v_seen || ' of ' || v_exists || ' titles');

  -- ── §5 THE ILAQA READS ACROSS, AND ONLY IT ───────────────────────────────
  SELECT id INTO v_ilaqa FROM ilaqas ORDER BY created_at LIMIT 1;

  INSERT INTO rehearsal_167(section, verdict, subject, note)
  VALUES ('5 ilaqa',
          CASE WHEN v_ilaqa IS NOT NULL THEN 'PROVED' ELSE 'FAIL' END,
          'a region exists once there are two halqas',
          COALESCE(v_ilaqa::text, 'none'));

  IF v_ilaqa IS NOT NULL THEN
    SELECT count(*) INTO v_seen FROM halqas WHERE ilaqa_id = v_ilaqa;
    INSERT INTO rehearsal_167(section, verdict, subject, note)
    VALUES ('5 ilaqa',
            CASE WHEN v_seen = 2 THEN 'PROVED' ELSE 'FAIL' END,
            'both halqas joined it',
            v_seen || ' of 2');

    -- The region head, seated over the ilaqa, must read BOTH halqas' circles —
    -- the tier is worthless if the seal blinds it too.
    --
    -- ⚠️ `seat_ilaqa`, NOT AN UPDATE. The first cut of this rehearsal wrote
    -- `UPDATE profiles SET role = 'nazim_ilaqa'` directly and the whole script
    -- aborted on `guard_profile_privileges`: "Privilege fields on profiles may
    -- only be changed via a role function". That is the guard working, and it
    -- is the same reason the app has a function for this at all.
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_nazim_a)::text, true);
    PERFORM seat_ilaqa(v_head);

    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_head)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      SELECT count(DISTINCT halqa_id) INTO v_seen FROM circles;
      RESET ROLE;
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      v_seen := -1;
    END;

    INSERT INTO rehearsal_167(section, verdict, subject, note)
    VALUES ('5 ilaqa',
            CASE WHEN v_seen = 2 THEN 'PROVED' ELSE 'FAIL' END,
            'the region head reads across both',
            'he sees circles in ' || v_seen || ' halqas, expected 2');
  END IF;

EXCEPTION WHEN OTHERS THEN
  BEGIN RESET ROLE; EXCEPTION WHEN OTHERS THEN NULL; END;
  INSERT INTO rehearsal_167(section, verdict, subject, note)
  VALUES ('!', 'ERROR', 'rehearsal aborted', SQLERRM);
END
$r$;

SELECT seq, section, verdict, subject, note
  FROM rehearsal_167
 ORDER BY
   -- Anything wrong first, so a long PROVED list cannot bury it.
   CASE verdict WHEN 'LEAK' THEN 0 WHEN 'FAIL' THEN 1 WHEN 'ERROR' THEN 2
                ELSE 3 END,
   seq;

ROLLBACK;
