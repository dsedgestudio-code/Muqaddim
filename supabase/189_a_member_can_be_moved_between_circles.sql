-- 189 — A MEMBER CAN BE MOVED BETWEEN CIRCLES, AND BETWEEN POCKETS.
--
-- ── WHAT WAS ALREADY TRUE, AND WHAT WAS MISSING ────────────────────────────
--
-- Rehearsed before any of this was written: the move ITSELF has always worked.
-- A member already in circle A can request circle B (`cjr_insert_own` never
-- guarded against being placed), the In-Charge of B can approve it,
-- `approve_join_request` writes the new `circle_id`, and
-- `sync_org_member_scope` carries the roster row across — one row, not two.
-- Attendance is untouched: `attendance_records.entity_id` points at the
-- PROFILE, so a person's whole history and streak travel with them.
--
-- What was missing is that nobody could start it. The circle picker is reached
-- from three places and all three only appear to somebody with NO circle, so a
-- placed member never sees a way back to it. There is no transfer action
-- anywhere. The only way to move somebody today is a direct database write.
--
-- ── THE OWNER'S DESIGN, 2026-09-12 ─────────────────────────────────────────
--
--   · The IN-CHARGE moves people, never the member. "If a Circle In-Charge
--     thinks this person has shifted, then he can shift circles for that
--     person" — the SENDING In-Charge picks somebody and sends them on.
--   · The RECEIVING In-Charge accepts or declines, and the sender is told
--     either way. Nobody gets a member they did not agree to.
--   · The MEMBER is told only once it actually happens. A proposal between
--     two In-Charges is not his business until it is real; a completed move
--     that changed his roster, wall and programmes silently would read as the
--     app breaking.
--   · Moving an IN-CHARGE is refused — hand the seat over first. Otherwise the
--     move leaves a circle with nobody running it, silently, which is the
--     exact state patch 187's Waiting screen exists to dig a halqa out of.
--   · The NAZIM moves anybody directly, with no request and nobody's approval.
--   · WITHIN A TIER ONLY. Circle→circle and pocket→pocket. Pocket→circle is a
--     promotion and already exists (`pocket_to_circle_requests`, patch 171);
--     the owner's ruling is that the opposite direction is not wanted.
--
-- ⚠️ A NEW TABLE, NOT `pocket_to_circle_requests`. That one is a promotion
-- ACROSS tiers with its own accept and reject functions, and it has never held
-- a row. Widening it to mean "any move" would make its name a lie and put two
-- different decisions behind one status column.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE TABLE
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS member_transfers (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- The person. The PROFILE, not the roster row: the roster row is what moves,
  -- and naming the thing that moves as the subject makes the history unreadable
  -- once it has.
  profile_id    UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,

  from_circle_id UUID REFERENCES circles(id),
  to_circle_id   UUID REFERENCES circles(id),
  from_pocket_id UUID REFERENCES pockets(id),
  to_pocket_id   UUID REFERENCES pockets(id),

  initiated_by  UUID NOT NULL REFERENCES profiles(id),
  status        TEXT NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending','accepted','declined')),
  reviewed_by   UUID REFERENCES profiles(id),
  reviewed_at   TIMESTAMPTZ,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- ⚠️ NAMED, NOT DEFAULTED, BY EVERY WRITER. Patch 183 made this NOT NULL on
  -- every sealed table because a row written with no halqa is refused to every
  -- human being forever. The default is still `my_halqa_id()` for the app's
  -- own inserts; the functions below name it from the MEMBER regardless.
  halqa_id      UUID NOT NULL DEFAULT my_halqa_id() REFERENCES halqas(id),

  -- ⚠️ EXACTLY ONE TIER, AND IT MUST BE A REAL MOVE. Within-tier only is the
  -- owner's ruling, and a transfer whose source and destination are the same
  -- is a no-op that would still notify three people.
  CONSTRAINT transfer_is_one_tier CHECK (
    (from_circle_id IS NOT NULL AND to_circle_id IS NOT NULL
     AND from_pocket_id IS NULL AND to_pocket_id IS NULL
     AND from_circle_id <> to_circle_id)
    OR
    (from_pocket_id IS NOT NULL AND to_pocket_id IS NOT NULL
     AND from_circle_id IS NULL AND to_circle_id IS NULL
     AND from_pocket_id <> to_pocket_id)
  )
);

-- ⚠️ ONE OPEN TRANSFER PER PERSON. Two In-Charges each proposing a move for
-- the same member would leave whichever was accepted second silently
-- overwriting the first, and the member on a roster neither expected.
CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_pending_transfer
  ON member_transfers (profile_id) WHERE status = 'pending';

CREATE INDEX IF NOT EXISTS member_transfers_to_circle_idx
  ON member_transfers (to_circle_id) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS member_transfers_to_pocket_idx
  ON member_transfers (to_pocket_id) WHERE status = 'pending';

ALTER TABLE member_transfers ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 WHO MAY READ IT
--
-- ⚠️ THE SEAL FIRST AND RESTRICTIVE, like every other table in this database.
-- RESTRICTIVE policies are ANDed with the permissive ones, so this is what
-- stops a transfer in another halqa being visible however generous the rest
-- gets. Patch 156's rule, and 161 exists because sixteen functions forgot it.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS halqa_seal ON member_transfers;
CREATE POLICY halqa_seal ON member_transfers
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (can_see_halqa(halqa_id));

-- Both In-Charges and the Nazim. The member is deliberately NOT here: he is
-- told when it completes, not while two In-Charges are discussing him.
DROP POLICY IF EXISTS mt_select_parties ON member_transfers;
CREATE POLICY mt_select_parties ON member_transfers
  FOR SELECT TO authenticated
  USING (
    is_nazim_of(halqa_id)
    OR initiated_by = auth.uid()
    OR (is_circle_incharge() AND
        (to_circle_id = my_circle_id() OR from_circle_id = my_circle_id()))
    OR (is_pocket_incharge() AND
        (to_pocket_id = my_pocket_id() OR from_pocket_id = my_pocket_id()))
  );

-- ⚠️ NO INSERT, UPDATE OR DELETE POLICY, DELIBERATELY. Every write goes
-- through the functions below, which check things RLS cannot express — that
-- the subject is not an In-Charge, that the destination is in the same halqa,
-- that the member actually sits where the sender says. A permissive INSERT
-- policy would let a client write a row that skipped all of it.

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 PROPOSE — the sending In-Charge
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.request_member_transfer(
  p_profile   UUID,
  p_to_circle UUID DEFAULT NULL,
  p_to_pocket UUID DEFAULT NULL)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  m       profiles%ROWTYPE;
  v_id    UUID;
  v_to    TEXT;
  v_from  TEXT;
BEGIN
  SELECT * INTO m FROM profiles WHERE id = p_profile;
  IF m.id IS NULL THEN
    RAISE EXCEPTION 'No such member';
  END IF;

  IF (p_to_circle IS NULL) = (p_to_pocket IS NULL) THEN
    RAISE EXCEPTION 'Name exactly one destination — a circle or a pocket';
  END IF;

  -- ⚠️ THE SENDER MUST ACTUALLY HOLD THIS PERSON. Not "is an In-Charge" —
  -- the In-Charge OF THE CIRCLE THEY ARE IN. Otherwise any In-Charge in the
  -- halqa could move anybody out of anybody's circle.
  IF p_to_circle IS NOT NULL THEN
    IF NOT (is_circle_incharge() AND m.circle_id = my_circle_id()) THEN
      RAISE EXCEPTION 'Only the In-Charge of their current circle can move them'
        USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NOT (is_pocket_incharge() AND m.pocket_id = my_pocket_id()) THEN
      RAISE EXCEPTION 'Only the In-Charge of their current pocket can move them'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  -- ⚠️ AN IN-CHARGE IS NOT MOVED, HE HANDS OVER — the owner's ruling. Moving
  -- one leaves his circle with nobody running it and nothing saying so, which
  -- is the state patch 187 exists to dig a halqa out of.
  IF m.is_circle_incharge OR m.is_pocket_incharge OR m.is_bazm_incharge THEN
    RAISE EXCEPTION
      '% holds a responsibility. Hand that seat over first, or ask the Nazim '
      'to reassign it, then move them.', COALESCE(m.full_name, 'That person');
  END IF;

  -- The destination must be real, live, and in this halqa.
  IF p_to_circle IS NOT NULL THEN
    SELECT name INTO v_to FROM circles
     WHERE id = p_to_circle AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN
      RAISE EXCEPTION 'No such active circle in this halqa';
    END IF;
    SELECT name INTO v_from FROM circles WHERE id = m.circle_id;
  ELSE
    SELECT name INTO v_to FROM pockets
     WHERE id = p_to_pocket AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN
      RAISE EXCEPTION 'No such active pocket in this halqa';
    END IF;
    SELECT name INTO v_from FROM pockets WHERE id = m.pocket_id;
  END IF;

  INSERT INTO member_transfers (
    profile_id, from_circle_id, to_circle_id, from_pocket_id, to_pocket_id,
    initiated_by, halqa_id)
  VALUES (
    p_profile,
    CASE WHEN p_to_circle IS NOT NULL THEN m.circle_id END, p_to_circle,
    CASE WHEN p_to_pocket IS NOT NULL THEN m.pocket_id END, p_to_pocket,
    auth.uid(), m.halqa_id)
  RETURNING id INTO v_id;

  -- ⚠️ THE RECEIVING IN-CHARGE IS TOLD, because he is the one who has to act
  -- and nothing else on his screens would draw him to it today.
  PERFORM notify_user(
    t.id,
    'A member is being sent to you',
    COALESCE(m.full_name, 'Somebody') || ' from ' || COALESCE(v_from, 'another group')
      || '. Accept or decline on your requests screen.',
    'member_transfer',
    jsonb_build_object('transfer_id', v_id))
  FROM profiles t
  WHERE t.is_active
    AND ((p_to_circle IS NOT NULL AND t.is_circle_incharge AND t.circle_id = p_to_circle)
      OR (p_to_pocket IS NOT NULL AND t.is_pocket_incharge AND t.pocket_id = p_to_pocket));

  RETURN v_id;
END;
$fn$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 ACCEPT AND DECLINE — the receiving In-Charge
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.accept_member_transfer(p_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  t      member_transfers%ROWTYPE;
  v_name TEXT;
  v_to   TEXT;
BEGIN
  SELECT * INTO t FROM member_transfers WHERE id = p_id;
  IF t.id IS NULL THEN RAISE EXCEPTION 'That transfer no longer exists'; END IF;
  IF t.status <> 'pending' THEN
    RAISE EXCEPTION 'That transfer has already been %', t.status;
  END IF;

  -- ⚠️ THE NAZIM IS ADMITTED HERE AND IT GRANTS HIM NOTHING NEW. He can move
  -- anybody directly with `move_member()`, so refusing him would only mean a
  -- transfer INTO a circle that has no In-Charge could never complete — the
  -- deadlock class this project keeps finding.
  IF NOT (
    is_nazim_of(t.halqa_id)
    OR (t.to_circle_id IS NOT NULL AND is_circle_incharge()
        AND t.to_circle_id = my_circle_id())
    OR (t.to_pocket_id IS NOT NULL AND is_pocket_incharge()
        AND t.to_pocket_id = my_pocket_id())
  ) THEN
    RAISE EXCEPTION 'Only the In-Charge receiving them can accept this'
      USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_name FROM profiles WHERE id = t.profile_id;

  -- ⚠️ THE FLAG, BECAUSE `circle_id` AND `pocket_id` ARE GUARDED FIELDS.
  -- `guard_profile_privileges` raises on both unless it is set, and being
  -- SECURITY DEFINER is not enough — the trigger fires whoever runs it.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  IF t.to_circle_id IS NOT NULL THEN
    UPDATE profiles SET circle_id = t.to_circle_id, pocket_id = NULL
     WHERE id = t.profile_id;
    SELECT name INTO v_to FROM circles WHERE id = t.to_circle_id;
  ELSE
    UPDATE profiles SET pocket_id = t.to_pocket_id, circle_id = NULL
     WHERE id = t.profile_id;
    SELECT name INTO v_to FROM pockets WHERE id = t.to_pocket_id;
  END IF;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
  -- The roster row follows on its own: `sync_org_member_scope` fires on this
  -- UPDATE and carries it across. Attendance needs nothing — it hangs off the
  -- profile, not the roster row.

  UPDATE member_transfers
     SET status = 'accepted', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_id;

  -- ⚠️ NOW THE MEMBER IS TOLD, AND NOT BEFORE — the owner's ruling. His
  -- roster, wall and programmes all change with this; silence would read as
  -- the app breaking.
  PERFORM notify_user(t.profile_id, 'You have moved',
    'You are now in ' || COALESCE(v_to, 'a new group') || '.',
    'member_transfer', jsonb_build_object('transfer_id', p_id));

  -- And the In-Charge who sent them, so he knows it landed.
  PERFORM notify_user(t.initiated_by, 'Transfer accepted',
    COALESCE(v_name, 'They') || ' is now in ' || COALESCE(v_to, 'the new group') || '.',
    'member_transfer', jsonb_build_object('transfer_id', p_id));
END;
$fn$;

CREATE OR REPLACE FUNCTION public.decline_member_transfer(p_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  t      member_transfers%ROWTYPE;
  v_name TEXT;
BEGIN
  SELECT * INTO t FROM member_transfers WHERE id = p_id;
  IF t.id IS NULL THEN RAISE EXCEPTION 'That transfer no longer exists'; END IF;
  IF t.status <> 'pending' THEN
    RAISE EXCEPTION 'That transfer has already been %', t.status;
  END IF;

  IF NOT (
    is_nazim_of(t.halqa_id)
    OR (t.to_circle_id IS NOT NULL AND is_circle_incharge()
        AND t.to_circle_id = my_circle_id())
    OR (t.to_pocket_id IS NOT NULL AND is_pocket_incharge()
        AND t.to_pocket_id = my_pocket_id())
  ) THEN
    RAISE EXCEPTION 'Only the In-Charge receiving them can decline this'
      USING ERRCODE = '42501';
  END IF;

  UPDATE member_transfers
     SET status = 'declined', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = t.profile_id;

  -- ⚠️ THE SENDER IS TOLD, THE MEMBER IS NOT. The owner's ruling: the member
  -- hears only when a move actually happens. Telling him about one that was
  -- refused is worse than never mentioning it.
  PERFORM notify_user(t.initiated_by, 'Transfer declined',
    COALESCE(v_name, 'They') || ' stays with you. Speak to the other '
    'In-Charge, or ask the Nazim.',
    'member_transfer', jsonb_build_object('transfer_id', p_id));
END;
$fn$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 THE NAZIM MOVES ANYBODY, DIRECTLY
--
-- The owner's ruling. No request, nobody's approval — he appoints every
-- In-Charge in the halqa, so asking one of them for permission would be a
-- formality with a failure mode.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.move_member(
  p_profile   UUID,
  p_to_circle UUID DEFAULT NULL,
  p_to_pocket UUID DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  m    profiles%ROWTYPE;
  v_to TEXT;
BEGIN
  SELECT * INTO m FROM profiles WHERE id = p_profile;
  IF m.id IS NULL THEN RAISE EXCEPTION 'No such member'; END IF;

  IF NOT is_nazim_of(m.halqa_id) THEN
    RAISE EXCEPTION 'Only the Nazim can move somebody directly'
      USING ERRCODE = '42501';
  END IF;

  IF (p_to_circle IS NULL) = (p_to_pocket IS NULL) THEN
    RAISE EXCEPTION 'Name exactly one destination — a circle or a pocket';
  END IF;

  -- ⚠️ THE SAME REFUSAL AS §3, AND FOR THE SAME REASON. The Nazim skips the
  -- approval, not the consequence: moving a seated In-Charge would still leave
  -- his circle headless. He reassigns the seat first, which is the one thing
  -- he can do that an In-Charge cannot.
  IF m.is_circle_incharge OR m.is_pocket_incharge OR m.is_bazm_incharge THEN
    RAISE EXCEPTION
      '% holds a responsibility. Reassign that seat first, then move them.',
      COALESCE(m.full_name, 'That person');
  END IF;

  IF p_to_circle IS NOT NULL THEN
    SELECT name INTO v_to FROM circles
     WHERE id = p_to_circle AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN RAISE EXCEPTION 'No such active circle in this halqa'; END IF;
  ELSE
    SELECT name INTO v_to FROM pockets
     WHERE id = p_to_pocket AND is_active AND halqa_id = m.halqa_id;
    IF v_to IS NULL THEN RAISE EXCEPTION 'No such active pocket in this halqa'; END IF;
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  IF p_to_circle IS NOT NULL THEN
    UPDATE profiles SET circle_id = p_to_circle, pocket_id = NULL
     WHERE id = p_profile;
  ELSE
    UPDATE profiles SET pocket_id = p_to_pocket, circle_id = NULL
     WHERE id = p_profile;
  END IF;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  -- Any transfer somebody else had pending for this person is now moot.
  UPDATE member_transfers
     SET status = 'declined', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE profile_id = p_profile AND status = 'pending';

  INSERT INTO member_transfers (
    profile_id, from_circle_id, to_circle_id, from_pocket_id, to_pocket_id,
    initiated_by, status, reviewed_by, reviewed_at, halqa_id)
  VALUES (
    p_profile,
    CASE WHEN p_to_circle IS NOT NULL THEN m.circle_id END, p_to_circle,
    CASE WHEN p_to_pocket IS NOT NULL THEN m.pocket_id END, p_to_pocket,
    auth.uid(), 'accepted', auth.uid(), NOW(), m.halqa_id);

  PERFORM notify_user(p_profile, 'You have moved',
    'You are now in ' || v_to || '.',
    'member_transfer', jsonb_build_object('moved_by', 'nazim'));
END;
$fn$;

REVOKE ALL ON FUNCTION public.request_member_transfer(UUID, UUID, UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.accept_member_transfer(UUID)  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.decline_member_transfer(UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.move_member(UUID, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_member_transfer(UUID, UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.accept_member_transfer(UUID)  TO authenticated;
GRANT EXECUTE ON FUNCTION public.decline_member_transfer(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.move_member(UUID, UUID, UUID) TO authenticated;
GRANT SELECT ON member_transfers TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §6 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_a UUID; v_b UUID; v_ic_a UUID; v_ic_b UUID; v_person UUID; v_nazim UUID;
  v_id UUID; n INT; v_msg TEXT; v_where UUID;
BEGIN
  SELECT id, halqa_id INTO v_nazim, v_where FROM profiles
   WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_a FROM circles WHERE is_active ORDER BY name LIMIT 1;
  SELECT id INTO v_b FROM circles WHERE is_active AND id <> v_a ORDER BY name LIMIT 1;

  IF v_b IS NULL THEN
    RAISE NOTICE 'SKIP §6 needs two active circles';
    RETURN;
  END IF;

  -- Two In-Charges and one ordinary member, arranged for the length of this
  -- block only.
  SELECT id INTO v_ic_a FROM profiles WHERE is_active AND role='roofka' LIMIT 1;
  SELECT id INTO v_ic_b FROM profiles
   WHERE is_active AND role='roofka' AND id <> v_ic_a LIMIT 1;
  SELECT id INTO v_person FROM profiles
   WHERE is_active AND id NOT IN (v_ic_a, v_ic_b, v_nazim) LIMIT 1;

  IF v_person IS NULL OR v_ic_b IS NULL THEN
    RAISE NOTICE 'SKIP §6 needs three people besides the Nazim';
    RETURN;
  END IF;

  PERFORM set_config('muqaddim.privileged_op','on',true);
  UPDATE profiles SET is_circle_incharge = FALSE WHERE circle_id IN (v_a, v_b);
  UPDATE profiles SET is_circle_incharge = TRUE, circle_id = v_a, pocket_id = NULL
   WHERE id = v_ic_a;
  UPDATE profiles SET is_circle_incharge = TRUE, circle_id = v_b, pocket_id = NULL
   WHERE id = v_ic_b;
  UPDATE profiles SET is_circle_incharge = FALSE, is_pocket_incharge = FALSE,
                      is_bazm_incharge = FALSE, circle_id = v_a, pocket_id = NULL
   WHERE id = v_person;
  PERFORM set_config('muqaddim.privileged_op','off',true);

  -- ── A's In-Charge proposes ──────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_ic_a, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    v_id := request_member_transfer(v_person, v_b, NULL);
    RAISE NOTICE 'OK    §3 the sending In-Charge can propose a transfer';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §3 %', v_msg;
  END;

  -- ⚠️ AND HE CANNOT ACCEPT HIS OWN. The whole point of the owner's design is
  -- that the receiving side agrees.
  BEGIN
    PERFORM accept_member_transfer(v_id);
    RAISE NOTICE 'FAIL  §4 the SENDER accepted his own transfer';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'OK    §4 the sender cannot accept his own transfer';
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'OK    §4 the sender is refused: %', v_msg;
  END;
  RESET ROLE;

  -- ── B's In-Charge accepts ───────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_ic_b, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    PERFORM accept_member_transfer(v_id);
    RAISE NOTICE 'OK    §4 the receiving In-Charge can accept';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §4 %', v_msg;
  END;
  RESET ROLE;

  SELECT count(*) INTO n FROM profiles WHERE id = v_person AND circle_id = v_b;
  RAISE NOTICE '%  §4 the member is now in circle B: %',
    (CASE WHEN n=1 THEN 'OK  ' ELSE 'FAIL' END), n;

  SELECT count(*) INTO n FROM org_members
   WHERE profile_id = v_person AND circle_id = v_b;
  RAISE NOTICE '%  §4 and the roster row followed: %',
    (CASE WHEN n=1 THEN 'OK  ' ELSE 'FAIL' END), n;

  SELECT count(*) INTO n FROM org_members WHERE profile_id = v_person;
  RAISE NOTICE '%  §4 on exactly one roster, not two: %',
    (CASE WHEN n=1 THEN 'OK  ' ELSE 'FAIL' END), n;

  -- ── An In-Charge cannot be moved ────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_ic_b, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    PERFORM request_member_transfer(v_ic_b, v_a, NULL);
    RAISE NOTICE 'FAIL  §3 an In-Charge was moved without handing over';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE '%  §3 an In-Charge is refused: %',
      (CASE WHEN v_msg LIKE '%responsibility%' THEN 'OK  ' ELSE 'FAIL' END), v_msg;
  END;
  RESET ROLE;

  -- ── The Nazim moves directly ────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    PERFORM move_member(v_person, v_a, NULL);
    SELECT count(*) INTO n FROM profiles WHERE id = v_person AND circle_id = v_a;
    RAISE NOTICE '%  §5 the Nazim can move somebody directly: %',
      (CASE WHEN n=1 THEN 'OK  ' ELSE 'FAIL' END), n;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §5 %', v_msg;
  END;
  RESET ROLE;

  -- ── A stranger cannot ───────────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_person, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    PERFORM request_member_transfer(v_person, v_b, NULL);
    RAISE NOTICE 'FAIL  §3 the member moved HIMSELF';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'OK    §3 the member cannot move himself';
  END;
  RESET ROLE;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'ABORT %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
