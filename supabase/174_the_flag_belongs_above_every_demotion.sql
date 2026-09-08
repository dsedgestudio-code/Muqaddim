-- 174 — THE FLAG WAS IN THE WRONG PLACE, AND A BAZM COULD NOT CHANGE HANDS.
--
-- ── MY BUG, FROM PATCH 170 ──────────────────────────────────────────────────
--
-- 170 gave `assign_role` the `muqaddim.privileged_op` flag that 159's trigger
-- demands. It put it in the wrong place: AFTER the Bazm demotion and before the
-- circle one. So of the three seats, two could change hands and the third could
-- not — replacing a sitting Bazm In-Charge still raised
--
--     Privilege fields on profiles may only be changed via a role function
--
-- ── WHY 170's OWN VERIFICATION MISSED IT ────────────────────────────────────
--
-- It appointed a Circle In-Charge and a Finance Rufqa. Neither is a Bazm, and
-- neither had a sitting incumbent — and an appointment with nobody to replace
-- never runs a demotion branch at all, which is the only code the misplaced
-- flag left unguarded. The test exercised the paths its author happened to
-- think of and reported OK, which is this project's own recurring failure:
-- a check that passes for the wrong reason.
--
-- §2 below now seats somebody and then replaces them, on every one of the four
-- appointment paths.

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
       AND id <> p_profile_id;
  END IF;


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
-- §2 VERIFICATION — ALL FOUR APPOINTMENT PATHS, not the two 170 happened to
-- think of.
--
-- ⚠️ AND EACH ONE AGAINST A SITTING INCUMBENT. An appointment with nobody to
-- replace never runs the demotion branch at all, so it cannot fail the way the
-- Bazm one did — which is exactly why 170's verification passed while the bug
-- was live. Every case here seats somebody first, then replaces them.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim  UUID;
  v_a      UUID;
  v_b      UUID;
  v_circle UUID;
  v_pocket UUID;
  v_bazm   UUID;

BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_a FROM profiles
   WHERE role='roofka' AND is_active AND id <> COALESCE(v_nazim,id) LIMIT 1;
  SELECT id INTO v_b FROM profiles
   WHERE role='roofka' AND is_active
     AND id NOT IN (COALESCE(v_nazim,id), COALESCE(v_a,id)) LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;
  SELECT id INTO v_pocket FROM pockets LIMIT 1;
  SELECT id INTO v_bazm  FROM bazms WHERE is_active LIMIT 1;

  IF v_nazim IS NULL OR v_a IS NULL OR v_b IS NULL THEN
    RAISE NOTICE 'INFO §2 need a Nazim and two Rufqa to verify against';
    RETURN;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  BEGIN
    -- circle
    IF v_circle IS NOT NULL THEN
      PERFORM assign_role(v_a, 'circle_incharge', v_circle, NULL, NULL);
      PERFORM assign_role(v_b, 'circle_incharge', v_circle, NULL, NULL);
      RAISE NOTICE 'OK   §2 a sitting Circle In-Charge can be replaced';
    END IF;

    -- pocket
    IF v_pocket IS NOT NULL THEN
      PERFORM assign_role(v_a, 'pocket_incharge', NULL, v_pocket, NULL);
      PERFORM assign_role(v_b, 'pocket_incharge', NULL, v_pocket, NULL);
      RAISE NOTICE 'OK   §2 a sitting Pocket In-Charge can be replaced';
    END IF;

    -- bazm — the one that was broken
    IF v_bazm IS NOT NULL THEN
      PERFORM assign_role(v_a, 'bazm_incharge', NULL, NULL, v_bazm);
      PERFORM assign_role(v_b, 'bazm_incharge', NULL, NULL, v_bazm);
      RAISE NOTICE 'OK   §2 a sitting Bazm In-Charge can be replaced';
    END IF;

    -- and the departments, which have no demotion branch at all
    PERFORM assign_role(v_a, 'finance');
    PERFORM assign_role(v_a, 'library');
    RAISE NOTICE 'OK   §2 finance and library still assign';

    RAISE EXCEPTION 'rollback the verification';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'rollback the verification' THEN
      RAISE NOTICE 'FAIL §2 %', SQLERRM;
    END IF;
  END;
END
$v$;

COMMIT;
