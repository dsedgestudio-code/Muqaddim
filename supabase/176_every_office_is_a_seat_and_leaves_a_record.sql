-- 176 — EVERY OFFICE IS A SEAT, AND EVERY APPOINTMENT LEAVES A RECORD.
--
-- Two rulings and one gap, all in `assign_role`.
--
-- ── 1. FINANCE AND LIBRARY ARE EXCLUSIVE SEATS ─────────────────────────────
--
-- Owner's ruling, 2026-09-08. They were the only two offices with no demotion
-- branch, so appointing a second Finance Rufqa left the first one holding the
-- department as well — and `is_finance_roofka()` is `department = 'finance'
-- AND is_active`, nothing more. Two people with the whole ledger, silently.
--
-- The three In-Charge seats have had both a demotion AND a unique partial index
-- since the beginning. These had neither. §2 adds the indexes, so the rule holds
-- even if some future function forgets — the same reasoning as the seal in 156.
--
-- ── 2. AN AUDIT ROW ────────────────────────────────────────────────────────
--
-- `add_nazim`, `hand_over_seat`, `set_member_rank`, `seat_ilaqa` and eight
-- others write one. The function that hands out every In-Charge seat and both
-- departments wrote none, so the organisation has no record of who was given
-- what, by whom, or when.
--
-- PROBLEMS.md already records this lesson from `promote_user_to_nazim`:
-- "anything that changes a privilege column belongs in a numbered patch from
-- the day it is written". The audit row is the other half of that.
--
-- It also carries the PREDECESSOR, which is what the new-office orientation
-- needs — `handover_until` answers the same question for a week and then
-- forgets, and the orientation has to be able to say "you took over from X"
-- whenever it is opened.
--
-- ⚠️ REBUILT FROM `pg_get_functiondef`, as 170 and 174 record. Everything not
-- named above is the live definition verbatim, including 174's flag placement.

BEGIN;

CREATE OR REPLACE FUNCTION public.assign_role(p_profile_id uuid, p_new_role text, p_circle_id uuid DEFAULT NULL::uuid, p_pocket_id uuid DEFAULT NULL::uuid, p_bazm_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_grace TIMESTAMPTZ := NOW() + INTERVAL '7 days';
  v_out      UUID;   -- whoever is stepping down, if anybody is
  v_out_name TEXT;
  v_actor    TEXT;
BEGIN
  IF NOT is_nazim_of((SELECT halqa_id FROM profiles WHERE id = p_profile_id)) THEN
    RAISE EXCEPTION 'Only the Nazim may assign a role' USING ERRCODE = '42501';
  END IF;

  IF p_new_role NOT IN ('circle_incharge','bazm_incharge','pocket_incharge',
                        'finance','library','member') THEN
    RAISE EXCEPTION 'Unknown role: %', p_new_role;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'No such profile';
  END IF;

  IF p_new_role <> 'member'
     AND NOT EXISTS (SELECT 1 FROM profiles
                      WHERE id = p_profile_id AND role IN ('roofka','nazim')) THEN
    RAISE EXCEPTION 'Promote to Roufka before assigning a responsibility';
  END IF;

  IF p_circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM circles WHERE id = p_circle_id) THEN
    RAISE EXCEPTION 'No such circle';
  END IF;
  IF p_pocket_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM pockets WHERE id = p_pocket_id) THEN
    RAISE EXCEPTION 'No such pocket';
  END IF;
  -- 131: the same existence check the other two scopes have always had.
  IF p_bazm_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM bazms WHERE id = p_bazm_id AND is_active) THEN
    RAISE EXCEPTION 'No such active bazm';
  END IF;

  IF p_new_role = 'circle_incharge' AND p_circle_id IS NULL THEN
    RAISE EXCEPTION 'circle_incharge requires a circle';
  END IF;
  IF p_new_role = 'pocket_incharge' AND p_pocket_id IS NULL THEN
    RAISE EXCEPTION 'pocket_incharge requires a pocket';
  END IF;
  -- 131: and now so does a Bazm In-Charge. Without this the appointment
  -- succeeds and the person sees nothing once 132 lands.
  IF p_new_role = 'bazm_incharge' AND p_bazm_id IS NULL THEN
    RAISE EXCEPTION 'bazm_incharge requires a bazm';
  END IF;

  -- ⚠️ BEFORE THE FIRST DEMOTION, AND THAT WORD MATTERS.
  -- 159 refuses any write to a privilege field unless this flag is set. Patch
  -- 170 added it but placed it after the BAZM demotion and before the circle
  -- one, so replacing a sitting Bazm In-Charge still failed while the other
  -- two worked. 170s own verification only exercised circle and finance, so it
  -- passed. Every write below this line touches a guarded field.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- ⚠️ SCOPED DEMOTION. This used to read
  --   `WHERE is_bazm_incharge AND id <> p_profile_id`
  -- which demoted every Bazm In-Charge in the organisation. With one Bazm that
  -- was a handover; with several it is a coup. Only the outgoing In-Charge OF
  -- THIS BAZM steps down, which is what the circle branch has always done.
  IF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge
       AND bazm_id = p_bazm_id
       AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;


  IF p_new_role = 'circle_incharge' THEN
    UPDATE profiles SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE is_circle_incharge AND circle_id = p_circle_id AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;

  IF p_new_role = 'pocket_incharge' THEN
    UPDATE profiles SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE is_pocket_incharge AND pocket_id = p_pocket_id AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;

  -- ⚠️ THE DEPARTMENTS ARE SEATS TOO — owner's ruling, 2026-09-08. They had
  -- no demotion branch at all, so appointing a second Finance Rufqa left two,
  -- and is_finance_roofka() is `department = 'finance'` and nothing else —
  -- both would have held the money. The three In-Charge seats have had a
  -- demotion since the beginning; these never did.
  IF p_new_role IN ('finance','library') THEN
    UPDATE profiles SET department = NULL, handover_until = v_grace
     WHERE department = p_new_role AND is_active AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    -- ⚠️ ONE RESPONSIBILITY AT A TIME — owner's rule, 2026-09-08. Every role
    -- this function assigns is exclusive, so taking one gives up the last.
    -- The three is_*_incharge flags above already work that way; department
    -- did not, and preserved itself through every branch. A Finance Rufqa made
    -- Circle In-Charge therefore kept finance too, and is_finance_roofka() is
    -- department alone — so he kept the money as well as the circle.
    department         = CASE WHEN p_new_role IN ('finance','library')
                              THEN p_new_role ELSE NULL END,
    circle_id          = COALESCE(p_circle_id, circle_id),
    pocket_id          = COALESCE(p_pocket_id, pocket_id),
    -- 131: the whole reason for the new parameter.
    bazm_id            = COALESCE(p_bazm_id, bazm_id)
  WHERE id = p_profile_id;

  -- ⚠️ AN AUDIT ROW, WHICH THIS FUNCTION HAS NEVER WRITTEN. add_nazim,
  -- hand_over_seat, set_member_rank, seat_ilaqa and eight others all write
  -- one; the function that appoints every In-Charge and both departments did
  -- not, so the organisation had no record of who was given what, by whom, or
  -- when. It also makes the predecessor findable after the handover window
  -- has closed, which is what the new-office orientation needs.
  SELECT full_name INTO v_actor    FROM profiles WHERE id = auth.uid();
  SELECT full_name INTO v_out_name FROM profiles WHERE id = v_out;

  INSERT INTO audit_log (actor_id, actor_name, action, target_table,
                         target_id, details)
  VALUES (
    auth.uid(), COALESCE(v_actor, 'unknown'), 'role_assigned', 'profiles',
    p_profile_id,
    jsonb_build_object(
      'new_role',         p_new_role,
      'circle_id',        p_circle_id,
      'pocket_id',        p_pocket_id,
      'bazm_id',          p_bazm_id,
      'predecessor_id',   v_out,
      'predecessor_name', v_out_name
    )
  );
END;
$function$

;

REVOKE ALL ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE DATABASE ENFORCES IT, NOT ONLY THE FUNCTION
--
-- Partial unique indexes, exactly as the three seats already have. A function
-- can be replaced by one that forgets; an index cannot.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_finance_roofka
  ON profiles ((department)) WHERE department = 'finance' AND is_active;

CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_library_roofka
  ON profiles ((department)) WHERE department = 'library' AND is_active;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION — rolled back inside a savepoint, against live rows.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim UUID;
  v_a     UUID;
  v_b     UUID;
  v_n     INT;
  v_row   RECORD;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_a FROM profiles
   WHERE role='roofka' AND is_active AND id <> COALESCE(v_nazim,id) LIMIT 1;
  SELECT id INTO v_b FROM profiles
   WHERE role='roofka' AND is_active
     AND id NOT IN (COALESCE(v_nazim,id), COALESCE(v_a,id)) LIMIT 1;

  IF v_nazim IS NULL OR v_a IS NULL OR v_b IS NULL THEN
    RAISE NOTICE 'INFO §3 need a Nazim and two Rufqa to verify against';
    RETURN;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  BEGIN
    PERFORM assign_role(v_a, 'finance');
    PERFORM assign_role(v_b, 'finance');

    SELECT count(*) INTO v_n FROM profiles
     WHERE department = 'finance' AND is_active;
    IF v_n = 1 THEN
      RAISE NOTICE 'OK   §3 appointing a Finance Rufqa demotes the last one';
    ELSE
      RAISE NOTICE 'FAIL §3 % people hold finance, expected 1', v_n;
    END IF;

    -- ⚠️ AND THE RECORD NAMES WHO STEPPED DOWN. An audit row that logged the
    -- appointment but not the predecessor would satisfy "a row was written"
    -- and still leave the orientation with nobody to name.
    SELECT * INTO v_row FROM audit_log
     WHERE action = 'role_assigned' AND target_id = v_b
     ORDER BY created_at DESC LIMIT 1;

    IF v_row IS NULL THEN
      RAISE NOTICE 'FAIL §3 no audit row was written';
    ELSIF (v_row.details->>'predecessor_id')::uuid = v_a THEN
      RAISE NOTICE 'OK   §3 and the row names the predecessor';
    ELSE
      RAISE NOTICE 'FAIL §3 audit row predecessor is %',
        COALESCE(v_row.details->>'predecessor_id', 'null');
    END IF;

    -- A first appointment has no predecessor, and must still be logged.
    PERFORM assign_role(v_a, 'library');
    -- ⚠️ MATCHED ON THE ROLE, NOT ON 'the most recent row'. NOW() is fixed
    -- for the whole transaction, so both of this person's audit rows carry the
    -- SAME created_at and ORDER BY picks between them arbitrarily. The first
    -- draft of this check failed against a function that had logged perfectly.
    SELECT * INTO v_row FROM audit_log
     WHERE action = 'role_assigned' AND target_id = v_a
       AND details->>'new_role' = 'library'
     LIMIT 1;
    IF v_row IS NOT NULL THEN
      RAISE NOTICE 'OK   §3 a first appointment is logged too';
    ELSE
      RAISE NOTICE 'FAIL §3 the library appointment was not logged';
    END IF;

    RAISE EXCEPTION 'rollback the verification';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'rollback the verification' THEN
      RAISE NOTICE 'FAIL §3 %', SQLERRM;
    END IF;
  END;
END
$v$;

COMMIT;
