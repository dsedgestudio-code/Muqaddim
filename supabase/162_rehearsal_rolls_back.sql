-- The Ilaqa, exercised against LIVE data inside a transaction that ROLLS BACK.
--
-- 162's own §6 proves the invariant that matters today — with one halqa,
-- nothing changed. This proves the part that cannot be tested without a second
-- one: that the tier works, and that it does not leak sideways.
BEGIN;

DO $r$
DECLARE
  v_paposh UUID;
  v_nazim  UUID;
  v_new    UUID := gen_random_uuid();
  v_head   UUID := gen_random_uuid();
  v_h2     UUID;
  v_ilaqa  UUID;
  v_seen   INT;
  v_rows   INT;
  v_top    TEXT;
BEGIN
  SELECT id INTO v_paposh FROM halqas ORDER BY created_at LIMIT 1;
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;

  INSERT INTO auth.users (id, instance_id, aud, role, email,
                          encrypted_password, created_at, updated_at,
                          raw_user_meta_data)
  VALUES
    (v_new,  '00000000-0000-0000-0000-000000000000', 'authenticated',
     'authenticated', 'r162a@example.invalid', 'x', NOW(), NOW(),
     '{"full_name":"Second Nazim"}'::jsonb),
    (v_head, '00000000-0000-0000-0000-000000000000', 'authenticated',
     'authenticated', 'r162b@example.invalid', 'x', NOW(), NOW(),
     '{"full_name":"Region Head"}'::jsonb);

  -- ── The second halqa, and with it the region ──────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  v_h2 := add_nazim(v_new, 'Nazimabad');

  -- A circle in the new halqa, so 'he reads across' is provable. add_nazim
  -- founds an EMPTY halqa, and against an empty one the region head reading
  -- five circles is indistinguishable from him reading only Paposh.
  INSERT INTO circles (name, halqa_id) VALUES ('Nazimabad Circle', v_h2);

  SELECT id INTO v_ilaqa FROM ilaqas ORDER BY created_at LIMIT 1;
  IF v_ilaqa IS NOT NULL THEN
    RAISE NOTICE 'OK   §4 the region was born with the second halqa';
  ELSE
    RAISE NOTICE 'FAIL §4 two halqas and no region';
  END IF;

  SELECT COUNT(*) INTO v_seen FROM halqas WHERE ilaqa_id = v_ilaqa;
  IF v_seen = 2 THEN
    RAISE NOTICE 'OK   §4 BOTH halqas joined it, not just the new one';
  ELSE
    RAISE NOTICE 'FAIL §4 % of 2 halqas are in the region', v_seen;
  END IF;

  IF ilaqa_needs_head() THEN
    RAISE NOTICE 'OK   §4 and the app is told to create its head';
  ELSE
    RAISE NOTICE 'FAIL §4 the region has no head and does not say so';
  END IF;

  -- ── Seating him ───────────────────────────────────────────────────────
  PERFORM seat_ilaqa(v_head);
  IF NOT ilaqa_needs_head() THEN
    RAISE NOTICE 'OK   §4 the offer is withdrawn once he exists';
  ELSE
    RAISE NOTICE 'FAIL §4 the app would offer a second head';
  END IF;

  -- ⚠️ A SECOND ONE IS REFUSED. "Shown once" is only meaningful if the
  --    office cannot quietly be re-created.
  BEGIN
    PERFORM seat_ilaqa(v_new);
    RAISE NOTICE 'FAIL §4 a second region head was seated';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'OK   §4 a second head is refused';
  END;

  -- ── What he can see ───────────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_head)::text, true);

  IF is_ilaqa_head() AND NOT is_nazim_of(v_paposh) AND NOT is_nazim_of(v_h2) THEN
    RAISE NOTICE 'OK   §2 he heads the region and RUNS neither halqa';
  ELSE
    RAISE NOTICE 'FAIL §2 he reads as running a halqa';
  END IF;

  IF can_see_halqa(v_paposh) AND can_see_halqa(v_h2)
     AND NOT can_see_halqa(gen_random_uuid()) THEN
    RAISE NOTICE 'OK   §3 the seal admits him to both, and to nothing else';
  ELSE
    RAISE NOTICE 'FAIL §3 can_see_halqa is wrong for the region head';
  END IF;

  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 6 THEN
    RAISE NOTICE 'OK   §3 he reads every circle in the region (5 + 1)';
  ELSE
    RAISE NOTICE 'FAIL §3 the region head reads % circles, expected 6', v_seen;
  END IF;

  -- ── The board ─────────────────────────────────────────────────────────
  SELECT COUNT(*) INTO v_rows FROM ilaqa_halqa_board();
  SELECT b.name INTO v_top FROM ilaqa_halqa_board() b WHERE b.rank_position = 1;
  IF v_rows = 2 THEN
    RAISE NOTICE 'OK   §5 his board has both halqas, led by %', v_top;
  ELSE
    RAISE NOTICE 'FAIL §5 the board has % rows', v_rows;
  END IF;

  -- ⚠️ AVERAGE, NOT SUM: the empty halqa has no ranked circle at all, so its
  --    score is NULL and it places last rather than at nought.
  SELECT COUNT(*) INTO v_seen FROM ilaqa_halqa_board() b
   WHERE b.name = 'Nazimabad' AND b.score IS NULL AND b.rank_position = 2;
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   §5 the empty halqa scores NULL and places last';
  ELSE
    RAISE NOTICE 'FAIL §5 the empty halqa is not placed as expected';
  END IF;

  -- ── ⚠️ AND THE SEAL BETWEEN THE TWO NAZIMS IS UNTOUCHED ───────────────
  --    The tier above must not become a hole between the tiers below.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 5 THEN
    RAISE NOTICE 'OK   the Paposh Nazim still sees only his own five';
  ELSE
    RAISE NOTICE 'FAIL the Paposh Nazim now sees % circles', v_seen;
  END IF;

  SELECT COUNT(*) INTO v_seen FROM ilaqa_halqa_board();
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   and the halqa board is empty for him';
  ELSE
    RAISE NOTICE 'FAIL a Nazim reads % rows of the halqa board', v_seen;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_new)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  -- His own one, and none of Paposh's five.
  IF v_seen = 1 THEN
    RAISE NOTICE 'OK   the new Nazim sees his own circle and nothing of Paposh';
  ELSE
    RAISE NOTICE 'FAIL the new Nazim sees % circles, expected his own 1', v_seen;
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
END;
$r$;

ROLLBACK;
