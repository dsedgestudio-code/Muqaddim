-- 173 — ONE RESPONSIBILITY AT A TIME.
--
-- ── THE RULE ────────────────────────────────────────────────────────────────
--
-- Owner's decision, 2026-09-08: nobody holds two offices. Taking one gives up
-- the last.
--
-- `assign_role` already worked that way for the three In-Charge seats — the
-- final UPDATE sets all three flags from the new role, so exactly one can be
-- true. `department` did not: it preserved itself through every branch except
-- the two that set it. So
--
--     assign_role(<a Finance Rufqa>, 'circle_incharge', <circle>)
--
-- left `department = 'finance'` untouched, and `is_finance_roofka()` is nothing
-- but `department = 'finance' AND is_active` — so he kept the whole finance
-- department along with his new circle. Patch 170 fixed this for the `member`
-- branch only, because clearing it everywhere was a question for the owner
-- rather than a bug to assume. This is the answer.
--
-- After: `department` is set by `finance` and `library` and cleared by every
-- other role, which is the same shape the In-Charge flags already have.
--
-- ⚠️ REBUILT FROM `pg_get_functiondef`, NOT FROM AN EARLIER PATCH FILE. 170
-- records why: its own first draft came from 131, which predates the privilege
-- guard, and would have re-broken every appointment while appearing to fix
-- something else. Everything here except the one CASE is the live definition.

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
END;
$function$

;

REVOKE ALL ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION — real actors, real RLS, rolled back inside a savepoint.
--
-- ⚠️ IT WALKS SOMEBODY THROUGH BOTH OFFICES IN ORDER. Asserting only that
-- `circle_incharge` clears the department would also pass on a function that
-- cleared it unconditionally — which would break the finance appointment
-- itself. Finance is set, then taken away by the next office, then set again.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim  UUID;
  v_who    UUID;
  v_circle UUID;
  v_dept   TEXT;
  v_ic     BOOLEAN;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;
  SELECT id INTO v_who FROM profiles
   WHERE role = 'roofka' AND is_active AND id <> COALESCE(v_nazim, id) LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;

  IF v_nazim IS NULL OR v_who IS NULL OR v_circle IS NULL THEN
    RAISE NOTICE 'INFO §2 not enough live rows to verify against';
    RETURN;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  BEGIN
    PERFORM assign_role(v_who, 'finance');
    SELECT department INTO v_dept FROM profiles WHERE id = v_who;
    IF v_dept = 'finance' THEN
      RAISE NOTICE 'OK   §2 finance still takes the department';
    ELSE
      RAISE NOTICE 'FAIL §2 finance left department as %', COALESCE(v_dept,'null');
    END IF;

    PERFORM assign_role(v_who, 'circle_incharge', v_circle, NULL, NULL);
    SELECT department, is_circle_incharge INTO v_dept, v_ic
      FROM profiles WHERE id = v_who;
    IF v_dept IS NULL AND v_ic THEN
      RAISE NOTICE 'OK   §2 taking the circle gives up finance';
    ELSE
      RAISE NOTICE 'FAIL §2 he holds circle=% and department=%',
        v_ic, COALESCE(v_dept,'null');
    END IF;

    PERFORM assign_role(v_who, 'library');
    SELECT department, is_circle_incharge INTO v_dept, v_ic
      FROM profiles WHERE id = v_who;
    IF v_dept = 'library' AND NOT v_ic THEN
      RAISE NOTICE 'OK   §2 and taking library gives up the circle';
    ELSE
      RAISE NOTICE 'FAIL §2 he holds circle=% and department=%',
        v_ic, COALESCE(v_dept,'null');
    END IF;

    PERFORM assign_role(v_who, 'member');
    SELECT department, is_circle_incharge INTO v_dept, v_ic
      FROM profiles WHERE id = v_who;
    IF v_dept IS NULL AND NOT v_ic THEN
      RAISE NOTICE 'OK   §2 and member still holds nothing at all';
    ELSE
      RAISE NOTICE 'FAIL §2 cleared to member with circle=% department=%',
        v_ic, COALESCE(v_dept,'null');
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
