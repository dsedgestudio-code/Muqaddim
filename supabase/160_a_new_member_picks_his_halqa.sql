-- 160 — the halqa picker, WHICH IS NOT A FEATURE. It repairs registration.
--
-- Run AFTER 159. IDEMPOTENT. See HALQA.md.
--
-- ── WHAT 156 BROKE, AND NOBODY NOTICED ──────────────────────────────────────
--
-- `handle_new_user()` creates a profile with NO HALQA — correctly, because a
-- stranger has not said which one he is joining. Then 156 sealed 43 tables
-- against `can_see_halqa(halqa_id)`, and NULL satisfies that for nothing.
--
-- Measured against the live database, as a real fresh registration:
--
--     circles visible to a fresh registration: 0
--     halqas visible to a fresh registration:  1
--     join request INSERT: REFUSED — new row violates row-level security
--       policy "halqa_seal" for table "circle_join_requests"
--
-- ⚠️ SO REGISTRATION HAS BEEN DEAD END TO END SINCE 156. The circle picker
-- lists nothing, and tapping a circle it could not have listed would be
-- refused anyway. Every existing member still works, every test still passes,
-- and the seven-role walkthrough is green — because all seven of those
-- accounts were backfilled into Paposh by 154. The only person this breaks is
-- one who did not exist when it was written.
--
-- ⚠️ AND THE RESTRICTIVE POLICY IS THE INSERT CHECK TOO. A policy with a
-- USING clause and no WITH CHECK uses USING as the check on INSERT. That is
-- why the row is refused rather than merely invisible, and it is what turns a
-- silent read of zero rows into a hard failure — the only reason this was
-- found at all.
--
-- ── THE FIX IS THE ONE THE DESIGN ALREADY CALLED FOR ────────────────────────
--
-- HALQA.md: "A new member picks his halqa first, then a circle inside it."
-- That was written as a step in a flow. It is actually load-bearing: until he
-- has a halqa he can see no circle to pick.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · Picking one
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ WHO MAY CALL THIS IS THE WHOLE OF ITS SECURITY. `halqa_id` is a privilege
-- field (159 §1), and this is a definer function, so the restriction cannot be
-- a policy — it has to be here.
--
--   * `role IN ('member','guest')` — a Rufqa is already placed, and a NAZIM
--     between seats has `settle_seat()`, which is a different question with
--     different consequences. Letting him through here would let him rejoin a
--     halqa without giving up the rank, which is the exact state 159 §1
--     forbids.
--
--   * `circle_id IS NULL AND pocket_id IS NULL` — before he is placed he may
--     change his mind freely, which matters because picking the wrong halqa
--     otherwise strands him permanently in an organisation he cannot see out
--     of. Once he is in a circle, his halqa is that circle's and not his to
--     change.
CREATE OR REPLACE FUNCTION public.choose_halqa(p_halqa uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_rows INT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Sign in first' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM halqas WHERE id = p_halqa AND is_active) THEN
    RAISE EXCEPTION 'No such halqa' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET halqa_id = p_halqa
   WHERE id = auth.uid()
     AND role IN ('member', 'guest')
     AND circle_id IS NULL
     AND pocket_id IS NULL;

  -- ⚠️ ROW_COUNT, NOT `FOUND`, AND THE DIFFERENCE IS THE WHOLE GUARD.
  --
  -- `FOUND` is reset by the NEXT statement, and the next statement here is the
  -- `PERFORM` that turns the privileged flag off — which always succeeds. The
  -- first draft read `IF NOT FOUND` after it and therefore never raised: a
  -- member already placed in a circle re-picked his halqa and the function
  -- reported success while changing nothing. Caught by §3(e), which only
  -- existed because the restriction was worth testing rather than asserting.
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  IF v_rows = 0 THEN
    RAISE EXCEPTION 'Your halqa is already settled by where you belong'
      USING ERRCODE = '42501';
  END IF;
END;
$fn$;

REVOKE ALL ON FUNCTION public.choose_halqa(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.choose_halqa(uuid) TO authenticated;

COMMENT ON FUNCTION public.choose_halqa(uuid) IS
  'A new member or guest joins a halqa. Only before he is placed in a circle '
  'or pocket; after that his halqa is theirs. A Nazim between seats uses '
  'settle_seat() instead.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · You may only ask to join a circle in your own halqa
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE SEAL CHECKS THE REQUEST ROW, NOT THE CIRCLE IT NAMES. The row's
-- `halqa_id` DEFAULTs to the requester's own, so a client that guessed a
-- circle id from another halqa would write a row that PASSES the seal — his
-- halqa — while naming a circle in somebody else's. `approve_join_request`
-- then asks `is_nazim_of(request.halqa_id)`, so the wrong halqa's Nazim could
-- approve a join into a circle he does not run.
--
-- Nothing in the app can produce that row: the circle picker only ever lists
-- circles the seal already let him read. But "the client would never send it"
-- is not a rule the database enforces, and this is one clause.
DROP POLICY IF EXISTS "cjr_insert_own" ON circle_join_requests;
CREATE POLICY "cjr_insert_own" ON circle_join_requests FOR INSERT
  WITH CHECK (
    requester_id = auth.uid()
    AND EXISTS (SELECT 1 FROM circles c
                 WHERE c.id = circle_id AND c.halqa_id = my_halqa_id())
  );

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · Proof — the probe that found it, expected to pass now
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_new    UUID := gen_random_uuid();
  v_halqa  UUID;
  v_circle UUID;
  v_seen   INT;
  v_ok     BOOLEAN;
  v_msg    TEXT;
BEGIN
  SELECT id INTO v_halqa FROM halqas ORDER BY created_at LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE halqa_id = v_halqa LIMIT 1;

  INSERT INTO auth.users (id, instance_id, aud, role, email,
                          encrypted_password, created_at, updated_at,
                          raw_user_meta_data)
  VALUES (v_new, '00000000-0000-0000-0000-000000000000', 'authenticated',
          'authenticated', 'verify160@example.invalid', 'x', NOW(), NOW(),
          '{"full_name":"Verify 160"}'::jsonb);

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_new)::text, true);

  -- (a) He can see the halqas, which is the one thing he must be able to see.
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM halqas;
  RESET ROLE;
  IF v_seen >= 1 THEN
    RAISE NOTICE 'OK   §1 a fresh registration can read the halqa list (%)', v_seen;
  ELSE
    RAISE NOTICE 'FAIL §1 a fresh registration sees no halqa to pick';
  END IF;

  -- (b) He picks one, and the circles appear.
  PERFORM choose_halqa(v_halqa);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 5 THEN
    RAISE NOTICE 'OK   §1 and then sees that halqa''s five circles';
  ELSE
    RAISE NOTICE 'FAIL §1 he sees % circles after picking', v_seen;
  END IF;

  -- (c) And can now actually ask to join one. This is the statement the live
  --     database refused before this patch.
  SET LOCAL ROLE authenticated;
  BEGIN
    INSERT INTO circle_join_requests (requester_id, circle_id)
    VALUES (v_new, v_circle);
    v_ok := TRUE;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    v_ok := FALSE;
  END;
  RESET ROLE;
  IF v_ok THEN
    RAISE NOTICE 'OK   §2 his join request is accepted';
  ELSE
    RAISE NOTICE 'FAIL §2 join request still refused — %', v_msg;
  END IF;

  -- (d) ⚠️ AND HE STILL CANNOT REACH PAST HIS OWN HALQA. A repair that also
  --     opened a door would be worse than the break it fixed.
  --
  --     Note what is NOT asserted here: that he can read the roster. A member
  --     with no circle sees only himself in `profiles`, by peer visibility
  --     (99y), and that is unchanged and correct. The first draft asserted the
  --     roster, failed, and would have been "fixed" by loosening the seal —
  --     a check that fails for the wrong reason is worse than none.
  IF can_see_halqa(v_halqa) AND NOT can_see_halqa(gen_random_uuid()) THEN
    RAISE NOTICE 'OK   §1 his halqa is his own, and no other is';
  ELSE
    RAISE NOTICE 'FAIL §1 can_see_halqa is answering wrongly for him';
  END IF;

  -- (e) Picking twice, after being placed, is refused.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET circle_id = v_circle WHERE id = v_new;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
  BEGIN
    PERFORM choose_halqa(v_halqa);
    v_ok := FALSE;
  EXCEPTION WHEN OTHERS THEN
    v_ok := TRUE;
  END;
  IF v_ok THEN
    RAISE NOTICE 'OK   §1 a placed member cannot change his halqa';
  ELSE
    RAISE NOTICE 'FAIL §1 a placed member re-picked his halqa';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);

  DELETE FROM circle_join_requests WHERE requester_id = v_new;
  DELETE FROM org_members WHERE profile_id = v_new;
  DELETE FROM finance_members WHERE profile_id = v_new;
  DELETE FROM profiles   WHERE id = v_new;
  DELETE FROM auth.users WHERE id = v_new;
  RAISE NOTICE 'OK   verification account removed';
END;
$verify$;

COMMIT;
