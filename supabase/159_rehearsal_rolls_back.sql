-- Full stage-2 rehearsal against LIVE data, inside a transaction that ROLLS
-- BACK. Nothing here survives.
BEGIN;

DO $r$
DECLARE
  v_paposh   UUID;
  v_nazim    UUID;
  v_rufqa    UUID;
  v_new      UUID := gen_random_uuid();
  v_h2       UUID;
  v_seen     INT;
  v_role     TEXT;
  v_halqa    UUID;
  v_ok       BOOLEAN;
BEGIN
  SELECT id INTO v_paposh FROM halqas ORDER BY created_at LIMIT 1;
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;
  SELECT id INTO v_rufqa  FROM profiles
   WHERE role = 'roofka' AND is_active AND halqa_id = v_paposh LIMIT 1;

  -- A brand-new sign-up, exactly as the app's throwaway client would make it.
  INSERT INTO auth.users (id, instance_id, aud, role, email,
                          encrypted_password, created_at, updated_at,
                          raw_user_meta_data)
  VALUES (v_new, '00000000-0000-0000-0000-000000000000', 'authenticated',
          'authenticated', 'rehearsal@example.invalid', 'x', NOW(), NOW(),
          '{"full_name":"Rehearsal Nazim"}'::jsonb);

  SELECT role, halqa_id INTO v_role, v_halqa FROM profiles WHERE id = v_new;
  IF v_role = 'member' AND v_halqa IS NULL THEN
    RAISE NOTICE 'OK   a fresh sign-up is a member belonging to no halqa';
  ELSE
    RAISE NOTICE 'FAIL fresh sign-up is % in %', v_role, v_halqa;
  END IF;

  -- ── §4 · add_nazim ──────────────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  v_h2 := add_nazim(v_new, 'Nazimabad');
  SELECT role, halqa_id INTO v_role, v_halqa FROM profiles WHERE id = v_new;
  IF v_role = 'nazim' AND v_halqa = v_h2 AND v_h2 <> v_paposh THEN
    RAISE NOTICE 'OK   §4 he is the Nazim of a new halqa';
  ELSE
    RAISE NOTICE 'FAIL §4 % in %, halqa2 %', v_role, v_halqa, v_h2;
  END IF;

  -- ⚠️ THE ONE THAT MATTERS: the new halqa is EMPTY and SEALED.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_new)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   §4 the new Nazim sees no circles at all';
  ELSE
    RAISE NOTICE 'FAIL §4 the new Nazim reads % circles', v_seen;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 5 THEN
    RAISE NOTICE 'OK   §4 and Paposh still has its own five';
  ELSE
    RAISE NOTICE 'FAIL §4 Paposh now reads % circles', v_seen;
  END IF;

  -- Nor can either of them read the other halqa's name.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_new)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM halqas;
  RESET ROLE;
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   §8 a seated Nazim sees exactly one halqa — his own';
  ELSE
    RAISE NOTICE 'FAIL §8 a seated Nazim sees % halqas', v_seen;
  END IF;

  -- ── §2 · the insignia follows the seat, per halqa ───────────────────────
  IF (SELECT nazim_id()) = v_new THEN
    RAISE NOTICE 'OK   §2 nazim_id() answers with the halqa''s own Nazim';
  ELSE
    RAISE NOTICE 'FAIL §2 nazim_id() = %, expected %', (SELECT nazim_id()), v_new;
  END IF;

  -- ── §5/§6 · handover, on Paposh ─────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  SELECT EXISTS (SELECT 1 FROM eligible_successors() WHERE id = v_rufqa)
    INTO v_ok;
  IF v_ok THEN
    RAISE NOTICE 'OK   §5 a Rufqa of his own halqa may receive the seat';
  ELSE
    RAISE NOTICE 'FAIL §5 his own Rufqa is not offered';
  END IF;

  SELECT EXISTS (SELECT 1 FROM eligible_successors() WHERE id = v_new)
    INTO v_ok;
  IF NOT v_ok THEN
    RAISE NOTICE 'OK   §5 another halqa''s SEATED Nazim is not offered';
  ELSE
    RAISE NOTICE 'FAIL §5 a seated Nazim elsewhere was offered the seat';
  END IF;

  PERFORM hand_over_seat(v_rufqa);

  SELECT role, halqa_id INTO v_role, v_halqa FROM profiles WHERE id = v_rufqa;
  IF v_role = 'nazim' AND v_halqa = v_paposh THEN
    RAISE NOTICE 'OK   §6 the successor holds the rank and the seat';
  ELSE
    RAISE NOTICE 'FAIL §6 successor is % in %', v_role, v_halqa;
  END IF;

  SELECT role, halqa_id, former_halqa_id INTO v_role, v_halqa, v_paposh
    FROM profiles WHERE id = v_nazim;
  IF v_role = 'nazim' AND v_halqa IS NULL AND v_paposh IS NOT NULL THEN
    RAISE NOTICE 'OK   §6 the outgoing Nazim keeps the rank and no halqa';
  ELSE
    RAISE NOTICE 'FAIL §6 outgoing is % in %, former %', v_role, v_halqa, v_paposh;
  END IF;

  -- He can still read his own row — 156's escape hatch, which only ever
  -- mattered for exactly this person.
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM profiles WHERE id = v_nazim;
  RESET ROLE;
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   §6 and can still read himself with no halqa';
  ELSE
    RAISE NOTICE 'FAIL §6 the unassigned Nazim cannot read his own profile';
  END IF;

  -- And he is sealed out of the halqa he just left.
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   §6 he sees nothing of the halqa he handed over';
  ELSE
    RAISE NOTICE 'FAIL §6 the ex-Nazim still reads % circles', v_seen;
  END IF;

  -- ── §7 · "still here" ───────────────────────────────────────────────────
  -- An EXCEPTION block is plpgsql's only savepoint: run the branch, check it,
  -- then rewind so "shifted" can be tried from the same state.
  BEGIN
  PERFORM settle_seat(TRUE, NULL);
  SELECT role, halqa_id, former_halqa_id INTO v_role, v_halqa, v_paposh
    FROM profiles WHERE id = v_nazim;
  IF v_role = 'roofka' AND v_halqa IS NOT NULL AND v_paposh IS NULL THEN
    RAISE NOTICE 'OK   §7 still here: a Rufqa back in his old halqa';
  ELSE
    RAISE NOTICE 'FAIL §7 still here left him % in %', v_role, v_halqa;
  END IF;
  -- ⚠️ AND HIS FINANCE ROW LANDED IN A HALQA. Becoming a Rufqa creates it
  -- through a trigger whose DEFAULT reads this very profile; in one statement
  -- it would have been born NULL and sealed away from everybody.
  SELECT COUNT(*) INTO v_seen FROM finance_members
   WHERE profile_id = v_nazim AND halqa_id = v_halqa;
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   §7 and his Finance row belongs to that halqa';
  ELSE
    RAISE NOTICE 'FAIL §7 % finance_members rows of his in that halqa', v_seen;
  END IF;
  -- One seat, one holder: the successor is still the only Nazim there.
  SELECT COUNT(*) INTO v_seen FROM profiles
   WHERE role = 'nazim' AND is_active AND halqa_id = v_halqa;
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   §1 exactly one seated Nazim in that halqa';
  ELSE
    RAISE NOTICE 'FAIL §1 % seated Nazims in one halqa', v_seen;
  END IF;
  RAISE EXCEPTION 'rewind';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'rewind' THEN RAISE; END IF;
  END;

  -- ── §7 · "shifted" ──────────────────────────────────────────────────────
  PERFORM settle_seat(FALSE, 'Liaquatabad');
  SELECT role, halqa_id INTO v_role, v_halqa FROM profiles WHERE id = v_nazim;
  IF v_role = 'nazim'
     AND v_halqa = (SELECT id FROM halqas WHERE name = 'Liaquatabad') THEN
    RAISE NOTICE 'OK   §7 shifted: he keeps the rank and founds his own halqa';
  ELSE
    RAISE NOTICE 'FAIL §7 shifted left him % in %', v_role, v_halqa;
  END IF;
  IF (SELECT count(*) FROM halqas) = 3 THEN
    RAISE NOTICE 'OK   §7 three halqas now exist — the Ilaqa is due (stage 3)';
  ELSE
    RAISE NOTICE 'FAIL §7 % halqas', (SELECT count(*) FROM halqas);
  END IF;
END;
$r$;

ROLLBACK;
