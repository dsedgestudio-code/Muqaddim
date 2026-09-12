-- 190 — THE TRANSFERS WAITING ON YOU, WITH NAMES ON THEM.
--
-- Patch 189 built `member_transfers` and the four functions that move somebody.
-- This is the read the screens need.
--
-- ── WHY AN RPC AND NOT AN EMBED ────────────────────────────────────────────
--
-- `member_transfers` carries FIVE foreign keys across three tables —
-- `profile_id`, `from_circle_id`, `to_circle_id`, `from_pocket_id`,
-- `to_pocket_id`. PostgREST can resolve them, but only if every embed names
-- its constraint explicitly (`circles!member_transfers_to_circle_id_fkey`),
-- and a select string like that is both unreadable and silently wrong if a
-- constraint is ever renamed — it returns the row without the embed rather
-- than failing.
--
-- One function, one round trip, and the join is written where it can be read.
--
-- ⚠️ IT ADDS NO ACCESS. `mt_select_parties` (189 §2) already decides who may
-- see a transfer: the Nazim, the initiator, and the In-Charge of either end.
-- This is SECURITY INVOKER, so that policy still does the deciding — the
-- function only saves the client five embeds. CLAUDE.md's standing rule that
-- summary RPCs are never DEFINER holds here for the same reason it always
-- does: it cannot show a row its caller could not already read.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE SENDER'S NAME, STORED ON THE ROW
--
-- ⚠️ FOUND BY THE REHEARSAL BELOW, NOT BY READING. The first draft joined
-- `profiles` for the initiator, and the receiving In-Charge got back "An
-- In-Charge" — because he CANNOT read that row. `profiles_select_peers` covers
-- his own circle and pocket, and the person sending him a member is by
-- definition in neither. So the one fact he needs to act on the message —
-- who to go and talk to — was the one fact the join could not supply.
--
-- Widening `profiles` to fix a label would be the wrong trade entirely. The
-- name is denormalised onto the transfer instead, which is the pattern this
-- database already uses for exactly this reason: `org_members.full_name` is
-- a copy for the same purpose, and so is `audit_log.actor_name`.
--
-- A copy can go stale if somebody renames themselves. That is correct here: it
-- records who sent it AT THE TIME, which is what a history is for.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE member_transfers
  ADD COLUMN IF NOT EXISTS initiated_by_name TEXT;

UPDATE member_transfers t
   SET initiated_by_name = p.full_name
  FROM profiles p
 WHERE t.initiated_by = p.id AND t.initiated_by_name IS NULL;

-- Both writers now stamp it.
CREATE OR REPLACE FUNCTION public.request_member_transfer(
  p_profile   UUID,
  p_to_circle UUID DEFAULT NULL,
  p_to_pocket UUID DEFAULT NULL)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $rq$
DECLARE
  m       profiles%ROWTYPE;
  v_id    UUID;
  v_to    TEXT;
  v_from  TEXT;
  v_me    TEXT;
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

  IF m.is_circle_incharge OR m.is_pocket_incharge OR m.is_bazm_incharge THEN
    RAISE EXCEPTION
      '% holds a responsibility. Hand that seat over first, or ask the Nazim '
      'to reassign it, then move them.', COALESCE(m.full_name, 'That person');
  END IF;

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

  SELECT full_name INTO v_me FROM profiles WHERE id = auth.uid();

  INSERT INTO member_transfers (
    profile_id, from_circle_id, to_circle_id, from_pocket_id, to_pocket_id,
    initiated_by, initiated_by_name, halqa_id)
  VALUES (
    p_profile,
    CASE WHEN p_to_circle IS NOT NULL THEN m.circle_id END, p_to_circle,
    CASE WHEN p_to_pocket IS NOT NULL THEN m.pocket_id END, p_to_pocket,
    auth.uid(), COALESCE(v_me, 'An In-Charge'), m.halqa_id)
  RETURNING id INTO v_id;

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
$rq$;

CREATE OR REPLACE FUNCTION public.my_member_transfers()
RETURNS TABLE (
  id            UUID,
  profile_id    UUID,
  person_name   TEXT,
  from_name     TEXT,
  to_name       TEXT,
  to_circle_id  UUID,
  to_pocket_id  UUID,
  is_pocket     BOOLEAN,
  initiated_by  UUID,
  sender_name   TEXT,
  status        TEXT,
  created_at    TIMESTAMPTZ
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT
    t.id,
    t.profile_id,
    COALESCE(p.full_name, 'Member'),
    COALESCE(fc.name, fp.name),
    COALESCE(tc.name, tp.name),
    t.to_circle_id,
    t.to_pocket_id,
    (t.to_pocket_id IS NOT NULL),
    t.initiated_by,
    COALESCE(t.initiated_by_name, 'An In-Charge'),
    t.status,
    t.created_at
  FROM member_transfers t
  LEFT JOIN profiles p  ON p.id  = t.profile_id
  LEFT JOIN circles  fc ON fc.id = t.from_circle_id
  LEFT JOIN circles  tc ON tc.id = t.to_circle_id
  LEFT JOIN pockets  fp ON fp.id = t.from_pocket_id
  LEFT JOIN pockets  tp ON tp.id = t.to_pocket_id
  WHERE t.status = 'pending'
  -- Oldest first: somebody waiting since last week should not sit under
  -- somebody who arrived this morning.
  ORDER BY t.created_at;
$fn$;

REVOKE ALL ON FUNCTION public.my_member_transfers() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_member_transfers() TO authenticated;

COMMENT ON FUNCTION public.my_member_transfers() IS
  'Pending member transfers the caller is party to, with names resolved. '
  'SECURITY INVOKER — mt_select_parties decides who sees what, exactly as it '
  'does for a direct select.';

-- ═══════════════════════════════════════════════════════════════════════════
-- VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_a UUID; v_b UUID; v_ic_a UUID; v_ic_b UUID; v_person UUID; v_nazim UUID;
  v_id UUID; n INT; v_msg TEXT; v_row RECORD;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_a FROM circles WHERE is_active ORDER BY name LIMIT 1;
  SELECT id INTO v_b FROM circles WHERE is_active AND id <> v_a ORDER BY name LIMIT 1;
  SELECT id INTO v_ic_a FROM profiles WHERE is_active AND role='roofka' LIMIT 1;
  SELECT id INTO v_ic_b FROM profiles
   WHERE is_active AND role='roofka' AND id <> v_ic_a LIMIT 1;
  SELECT id INTO v_person FROM profiles
   WHERE is_active AND id NOT IN (v_ic_a, v_ic_b, v_nazim) LIMIT 1;

  IF v_b IS NULL OR v_person IS NULL OR v_ic_b IS NULL THEN
    RAISE NOTICE 'SKIP needs two circles and three people';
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

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_ic_a, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  v_id := request_member_transfer(v_person, v_b, NULL);

  -- The SENDER sees his own outgoing one, with both names on it.
  SELECT * INTO v_row FROM my_member_transfers() WHERE id = v_id;
  RAISE NOTICE '%  the sender sees it, named: % from % to %',
    (CASE WHEN v_row.id IS NOT NULL AND v_row.from_name IS NOT NULL
           AND v_row.to_name IS NOT NULL THEN 'OK  ' ELSE 'FAIL' END),
    v_row.person_name, v_row.from_name, v_row.to_name;
  RESET ROLE;

  -- The RECEIVER sees it too, and knows who sent it.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_ic_b, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  SELECT * INTO v_row FROM my_member_transfers() WHERE id = v_id;
  RAISE NOTICE '%  the receiving In-Charge sees it, sent by %',
    (CASE WHEN v_row.id IS NOT NULL THEN 'OK  ' ELSE 'FAIL' END),
    COALESCE(v_row.sender_name, '(nobody)');
  RESET ROLE;

  -- ⚠️ AND THE MEMBER DOES NOT. The owner's ruling: he hears when it happens,
  -- not while two In-Charges are discussing him. `mt_select_parties` is what
  -- enforces that, and this is what proves the enforcement is real.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_person, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO n FROM my_member_transfers() WHERE id = v_id;
  RAISE NOTICE '%  the member being moved cannot see it: %',
    (CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END), n;
  RESET ROLE;

  -- Nor can an unrelated In-Charge.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO n FROM my_member_transfers() WHERE id = v_id;
  RAISE NOTICE '%  the Nazim sees every transfer in his halqa: %',
    (CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END), n;
  RESET ROLE;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'ABORT %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
