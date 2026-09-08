-- 170 — `assign_role` COULD NOT ASSIGN A ROLE.
--
-- ── THE OUTAGE ──────────────────────────────────────────────────────────────
--
-- Patch 159 put a BEFORE UPDATE trigger on `profiles` that refuses any change
-- to a privilege field unless `muqaddim.privileged_op` is set, and hardened the
-- functions it found so they set it. Twelve do. `assign_role` does not — and it
-- is the one the Nazim uses for every appointment there is.
--
-- So since 159 shipped, appointing a Circle In-Charge, a Pocket In-Charge, a
-- Bazm In-Charge, a Finance Rufqa or a Library Rufqa has raised:
--
--     Privilege fields on profiles may only be changed via a role function
--
-- Proven against the live database, not reasoned: both an In-Charge
-- appointment and a Finance appointment were attempted as the real Nazim under
-- RLS and both were refused.
--
-- ⚠️ THE SAME CLASS AS PATCH 161. 159 hardened what it could find by looking
-- for the functions it already knew about; 161 later found sixteen definer
-- functions it had missed the same way. A guard added in one place and honoured
-- in twelve out of thirteen is a guard that has quietly disabled the thirteenth.
--
-- ── AND THE SECOND DEFECT, WHILE THE FUNCTION IS OPEN ──────────────────────
--
-- The Nazim's members screen offers "Clear responsibility", subtitled "Stays a
-- Rufqa, holds nothing", confirming that the person "loses every In-Charge role
-- and department". The function preserved the department, and
-- `is_finance_roofka()` is nothing but `department = 'finance' AND is_active` —
-- so a cleared Finance Rufqa kept every finance power while the screen said
-- otherwise. The screen is right about what should happen, so the function
-- moves.
--
-- ⚠️ ONLY THE `member` BRANCH CHANGES. Appointing someone `circle_incharge`
-- also preserves their department today. That may equally be wrong — the model
-- is one responsibility at a time — but it is a separate question, and
-- answering it here would silently strip finance access from whoever is next
-- appointed to a circle.
--
-- ── HOW THIS WAS BUILT ──────────────────────────────────────────────────────
--
-- From the LIVE definition, with two edits, rather than retyped from patch 131.
-- The first draft was rebuilt from 131 and would have SHIPPED THE OUTAGE
-- FORWARD while appearing to fix it, because 131 predates the guard entirely.
-- The dry run caught that; the patch below is 131 + everything since + the fix.

BEGIN;

CREATE OR REPLACE FUNCTION public.assign_role(p_profile_id uuid, p_new_role text, p_circle_id uuid DEFAULT NULL::uuid, p_pocket_id uuid DEFAULT NULL::uuid, p_bazm_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_grace TIMESTAMPTZ := NOW() + INTERVAL '7 days';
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

  -- ⚠️ SCOPED DEMOTION. This used to read
  --   `WHERE is_bazm_incharge AND id <> p_profile_id`
  -- which demoted every Bazm In-Charge in the organisation. With one Bazm that
  -- was a handover; with several it is a coup. Only the outgoing In-Charge OF
  -- THIS BAZM steps down, which is what the circle branch has always done.
  IF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge
       AND bazm_id = p_bazm_id
       AND id <> p_profile_id;
  END IF;


  -- ⚠️ THE LINE THIS FUNCTION HAS BEEN MISSING SINCE PATCH 159.
  -- 159 put a BEFORE UPDATE trigger on profiles that refuses any change to a
  -- privilege field unless this flag is set, and hardened twelve functions to
  -- set it. assign_role was not one of them — so every appointment this
  -- function has attempted since has raised
  --   Privilege fields on profiles may only be changed via a role function
  -- and the Nazim could not appoint anybody at all. Transaction-local, so it
  -- clears itself; nothing else in the session inherits it.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  IF p_new_role = 'circle_incharge' THEN
    UPDATE profiles SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE is_circle_incharge AND circle_id = p_circle_id AND id <> p_profile_id;
  END IF;

  IF p_new_role = 'pocket_incharge' THEN
    UPDATE profiles SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE is_pocket_incharge AND pocket_id = p_pocket_id AND id <> p_profile_id;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    -- 'member' now CLEARS the department instead of preserving it, so the
    -- screen's promise that a cleared Rufqa 'holds nothing' is true of finance
    -- and library too. is_finance_roofka() is department alone.
    department         = CASE
                           WHEN p_new_role IN ('finance','library')
                             THEN p_new_role
                           WHEN p_new_role = 'member' THEN NULL
                           ELSE department
                         END,
    circle_id          = COALESCE(p_circle_id, circle_id),
    pocket_id          = COALESCE(p_pocket_id, pocket_id),
    -- 131: the whole reason for the new parameter.
    bazm_id            = COALESCE(p_bazm_id, bazm_id)
  WHERE id = p_profile_id;
END;
$function$
;

REVOKE ALL ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION — real actors, real RLS, rolled back inside a savepoint.
--
-- ⚠️ IT ASSERTS THE CLEAR AND THE NON-CLEAR. A patch that cleared the
-- department on every branch would satisfy "member clears it" and would also
-- have disarmed the finance appointment path.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim UUID;
  v_who   UUID;
  v_circle UUID;
  v_dept  TEXT;
  v_ic    BOOLEAN;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;
  SELECT id INTO v_who   FROM profiles
   WHERE role = 'roofka' AND is_active AND id <> COALESCE(v_nazim, id) LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;

  IF v_nazim IS NULL OR v_who IS NULL OR v_circle IS NULL THEN
    RAISE NOTICE 'INFO §2 not enough live rows to verify against';
    RETURN;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  BEGIN
    PERFORM assign_role(v_who, 'circle_incharge', v_circle, NULL, NULL);
    SELECT is_circle_incharge INTO v_ic FROM profiles WHERE id = v_who;
    IF v_ic THEN
      RAISE NOTICE 'OK   §2 an appointment now succeeds at all';
    ELSE
      RAISE NOTICE 'FAIL §2 appointment returned but the seat did not move';
    END IF;

    PERFORM assign_role(v_who, 'finance');
    SELECT department INTO v_dept FROM profiles WHERE id = v_who;
    IF v_dept = 'finance' THEN
      RAISE NOTICE 'OK   §2 finance still sets the department';
    ELSE
      RAISE NOTICE 'FAIL §2 finance left department as %', COALESCE(v_dept,'null');
    END IF;

    PERFORM assign_role(v_who, 'member');
    SELECT department, is_circle_incharge INTO v_dept, v_ic
      FROM profiles WHERE id = v_who;
    IF v_dept IS NULL AND NOT v_ic THEN
      RAISE NOTICE 'OK   §2 member clears the department and the flags';
    ELSE
      RAISE NOTICE 'FAIL §2 member left department=% incharge=%',
        COALESCE(v_dept,'null'), v_ic;
    END IF;

    RAISE EXCEPTION 'rollback the verification';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'rollback the verification' THEN
      RAISE NOTICE 'FAIL §2 %', SQLERRM;
    END IF;
  END;
END
$v$;

COMMIT;
