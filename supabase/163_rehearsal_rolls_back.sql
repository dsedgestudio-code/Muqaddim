-- Appointing, displacing and vacating, against LIVE data. ROLLS BACK.
BEGIN;

DO $r$
DECLARE
  v_paposh UUID;
  v_nazim  UUID;
  v_a      UUID := gen_random_uuid();   -- the second Nazim
  v_b      UUID := gen_random_uuid();   -- the region head
  v_c      UUID := gen_random_uuid();   -- a spare, to be appointed later
  v_h2     UUID;
  v_h3     UUID;
  v_seen   INT;
  v_who    TEXT;
BEGIN
  SELECT id INTO v_paposh FROM halqas ORDER BY created_at LIMIT 1;
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;

  INSERT INTO auth.users (id, instance_id, aud, role, email,
                          encrypted_password, created_at, updated_at,
                          raw_user_meta_data)
  VALUES
    (v_a, '00000000-0000-0000-0000-000000000000', 'authenticated',
     'authenticated', 'r163a@example.invalid', 'x', NOW(), NOW(),
     '{"full_name":"Nazim Two"}'::jsonb),
    (v_b, '00000000-0000-0000-0000-000000000000', 'authenticated',
     'authenticated', 'r163b@example.invalid', 'x', NOW(), NOW(),
     '{"full_name":"Region Head"}'::jsonb),
    (v_c, '00000000-0000-0000-0000-000000000000', 'authenticated',
     'authenticated', 'r163c@example.invalid', 'x', NOW(), NOW(),
     '{"full_name":"Nazim Three"}'::jsonb);

  -- ── The region comes into being, and gets its head ────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  v_h2 := add_nazim(v_a, 'Nazimabad');
  PERFORM seat_ilaqa(v_b);

  -- ⚠️ AND THE NAZIM LOSES THE POWER. "Moves up to him" has to mean the
  --    Nazim stops having it, or it is two policies rather than a transition.
  IF NOT may_appoint_nazims() THEN
    RAISE NOTICE 'OK   §2 the Nazim may no longer appoint';
  ELSE
    RAISE NOTICE 'FAIL §2 both the Nazim and the head can appoint';
  END IF;

  BEGIN
    PERFORM add_nazim(v_c, 'Gulberg');
    RAISE NOTICE 'FAIL §2 the Nazim founded a halqa anyway';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'OK   §2 and add_nazim refuses him';
  END;

  -- ── The head appoints ─────────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_b)::text, true);

  IF may_appoint_nazims() THEN
    RAISE NOTICE 'OK   §2 the head appoints instead';
  ELSE
    RAISE NOTICE 'FAIL §2 nobody in the region can appoint';
  END IF;

  v_h3 := add_nazim(v_c, 'Gulberg');
  SELECT COUNT(*) INTO v_seen FROM halqas WHERE ilaqa_id = my_ilaqa_id();
  IF v_seen = 3 THEN
    RAISE NOTICE 'OK   §2 his new halqa joins the region automatically';
  ELSE
    RAISE NOTICE 'FAIL §2 the region has % halqas', v_seen;
  END IF;

  -- ── Displacement ──────────────────────────────────────────────────────
  PERFORM vacate_halqa(v_h3);
  SELECT COUNT(*) INTO v_seen FROM profiles
   WHERE role = 'nazim' AND is_active AND halqa_id = v_h3;
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   §4 Gulberg is vacant';
  ELSE
    RAISE NOTICE 'FAIL §4 Gulberg still has a Nazim';
  END IF;

  -- ⚠️ THE DISPLACED MAN IS IN THE SAME STATE A HANDOVER LEAVES: rank kept,
  --    halqa gone, remembered where he was. One state, one waiting screen.
  SELECT h.name INTO v_who FROM profiles p
    JOIN halqas h ON h.id = p.former_halqa_id WHERE p.id = v_c;
  IF (SELECT role FROM profiles WHERE id = v_c) = 'nazim'
     AND v_who = 'Gulberg' THEN
    RAISE NOTICE 'OK   §4 he keeps the rank and remembers Gulberg';
  ELSE
    RAISE NOTICE 'FAIL §4 the displaced Nazim is in the wrong state';
  END IF;

  -- ⚠️ AND THE HEAD NOW ACTS IN THE VACANT SEAT — otherwise Gulberg's
  --    members, money and Rudad cycle would carry on with nobody able to
  --    touch them.
  IF is_nazim_of(v_h3) AND NOT is_nazim_of(v_paposh) AND NOT is_nazim_of(v_h2) THEN
    RAISE NOTICE 'OK   §1 he runs the vacant halqa and neither of the others';
  ELSE
    RAISE NOTICE 'FAIL §1 the vacancy branch is wrong';
  END IF;

  SELECT COUNT(*) INTO v_seen FROM unassigned_nazims();
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   §3 one Nazim between seats, and the head can see him';
  ELSE
    RAISE NOTICE 'FAIL §3 % unassigned Nazims listed', v_seen;
  END IF;

  -- ── Putting him back ──────────────────────────────────────────────────
  PERFORM assign_nazim_to_halqa(v_c, v_h3);
  IF NOT is_nazim_of(v_h3) THEN
    RAISE NOTICE 'OK   §1 and stops running it the moment somebody is placed';
  ELSE
    RAISE NOTICE 'FAIL §1 the head still runs a seat that is filled';
  END IF;

  -- ── Displacing a SITTING Nazim ────────────────────────────────────────
  PERFORM vacate_halqa(v_h2);                    -- Nazim Two set adrift
  PERFORM assign_nazim_to_halqa(v_a, v_h3);      -- into Gulberg, over Three
  SELECT p.full_name INTO v_who FROM profiles p
   WHERE p.role = 'nazim' AND p.is_active AND p.halqa_id = v_h3;
  IF v_who = 'Nazim Two' THEN
    RAISE NOTICE 'OK   §4 the newcomer displaced the sitting Nazim';
  ELSE
    RAISE NOTICE 'FAIL §4 Gulberg is run by %', COALESCE(v_who, 'nobody');
  END IF;

  SELECT COUNT(*) INTO v_seen FROM profiles
   WHERE role = 'nazim' AND is_active AND halqa_id = v_h3;
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   §4 and exactly one Nazim sits there';
  ELSE
    RAISE NOTICE 'FAIL §4 % Nazims in one halqa', v_seen;
  END IF;

  -- ── ⚠️ AND PAPOSH NEVER MOVED ─────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 5 THEN
    RAISE NOTICE 'OK   the Paposh Nazim still sees only his own five';
  ELSE
    RAISE NOTICE 'FAIL the Paposh Nazim sees % circles', v_seen;
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
END;
$r$;

ROLLBACK;
