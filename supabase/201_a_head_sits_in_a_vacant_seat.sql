-- 201 — A HEAD SITS IN A VACANT SEAT.
--
-- ── THE MODEL ─────────────────────────────────────────────────────────────
--
-- Owner: "the Ilaqa is the building, a Halqa is a block. If one block has no
-- manager, the building manager temporarily becomes that block's manager until
-- a permanent one is appointed."
--
-- **He is not a substitute admin. He is the substitute Nazim.** That is why
-- the entire existing Nazim application is reused rather than a second one
-- being built, and why this patch is one COALESCE rather than a role.
--
-- ── ⚠️ SAFETY IS INHERITED, NOT ADDED ─────────────────────────────────────
--
-- Every write in the app is gated on `is_nazim_of()`, which ALREADY reads:
--
--     you are that halqa's active Nazim
--  OR (you are the region head AND that halqa has NO active Nazim)
--
-- So the grant evaporates the instant a Nazim is appointed, by a check that
-- already exists. `take_seat` checks the vacancy ONCE, in advance; every
-- statement afterwards is checked again at the time. That ordering is the
-- whole design, and it is why no new security code is written here.
--
-- ── ⚠️ ACTING NARROWS. §3 IS THE PART THAT MAKES THAT TRUE ────────────────
--
-- `can_see_halqa()` admits a head to every halqa in his ilaqa. If that stayed
-- live while he sat in one halqa's seat, he would be on a screen titled
-- "Acting as Nazim — Golimar" reading the WHOLE REGION's numbers. So
-- `my_ilaqa_id()` and `my_zone_id()` return NULL while a seat is held: the
-- region arms of the seal go dead, and only the seat's halqa remains visible.
-- Leaving the seat restores the region.
--
-- ── ⚠️ THE RACE I DESIGNED AGAINST DOES NOT EXIST ─────────────────────────
--
-- The plan said `settle_seat()` could let a displaced Nazim re-occupy his
-- former halqa underneath an acting head. Reading it: a Nazim who answers "I
-- am still here" becomes a **roofka**, not a Nazim. The halqa does not gain a
-- Nazim, so the vacancy does not end, so there is nothing to race. That
-- function is left alone.
--
-- The only route by which a vacant halqa gains an active Nazim is
-- `assign_nazim_to_halqa()`, and §5 makes it clear the seat and take the same
-- lock.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE COLUMNS
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles ADD COLUMN IF NOT EXISTS assumed_seat_kind text;
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS assumed_seat_id   uuid;

ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_assumed_seat_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_assumed_seat_check CHECK (
     (assumed_seat_kind IS NULL AND assumed_seat_id IS NULL)
  OR (assumed_seat_kind = 'halqa' AND assumed_seat_id IS NOT NULL));

COMMENT ON COLUMN profiles.assumed_seat_id IS
  'The seat this person is standing in, or NULL. ⚠️ NOT a session: REST is '
  'stateless so the claim must live between calls. The app clears it on every '
  'launch, so a crash leaves it set only while the app is closed.';

-- ⚠️ GUARDED, like role and halqa_id, and for the same reason: it decides
-- authority. Only §4's functions may write it.
CREATE OR REPLACE FUNCTION guard_profile_privileges() RETURNS TRIGGER AS $$
BEGIN
  IF COALESCE(current_setting('muqaddim.privileged_op', true), 'off') = 'on' THEN
    RETURN NEW;
  END IF;

  IF NEW.id                 IS DISTINCT FROM OLD.id
  OR NEW.role               IS DISTINCT FROM OLD.role
  OR NEW.is_active          IS DISTINCT FROM OLD.is_active
  OR NEW.is_circle_incharge IS DISTINCT FROM OLD.is_circle_incharge
  OR NEW.is_bazm_incharge   IS DISTINCT FROM OLD.is_bazm_incharge
  OR NEW.is_pocket_incharge IS DISTINCT FROM OLD.is_pocket_incharge
  OR NEW.department         IS DISTINCT FROM OLD.department
  OR NEW.circle_id          IS DISTINCT FROM OLD.circle_id
  OR NEW.pocket_id          IS DISTINCT FROM OLD.pocket_id
  OR NEW.handover_until     IS DISTINCT FROM OLD.handover_until
  OR NEW.halqa_id           IS DISTINCT FROM OLD.halqa_id
  OR NEW.former_halqa_id    IS DISTINCT FROM OLD.former_halqa_id
  OR NEW.assumed_seat_kind  IS DISTINCT FROM OLD.assumed_seat_kind
  OR NEW.assumed_seat_id    IS DISTINCT FROM OLD.assumed_seat_id
  THEN
    RAISE EXCEPTION
      'Privilege fields on profiles may only be changed via a role function';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE HINGE — 35 functions call this
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.my_halqa_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT COALESCE(assumed_seat_id, halqa_id) FROM profiles WHERE id = auth.uid();
$fn$;

COMMENT ON FUNCTION public.my_halqa_id() IS
  'The halqa this caller is operating in — the seat he is standing in if he '
  'holds one, otherwise his own. 35 functions and the seal read this.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  ACTING NARROWS
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ THE FIRST ATTEMPT NULLED `my_ilaqa_id()` WHILE A SEAT WAS HELD, AND THE
-- PROBE CAUGHT IT. That function is also his IDENTITY: `is_ilaqa_head()` is
-- `my_ilaqa_id() IS NOT NULL`, and `is_nazim_of()`'s vacancy arm reads it too.
-- Nulling it stripped him of the authority to write inside the very seat he
-- was holding, and of the right to appoint anyone — the feature disabling
-- itself. **The narrowing belongs in the SEAL, not in the identity.**
--
-- So `my_ilaqa_id()` and `my_zone_id()` are left exactly as they are.

CREATE OR REPLACE FUNCTION public.my_assumed_seat()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT assumed_seat_id FROM profiles WHERE id = auth.uid();
$fn$;

REVOKE ALL ON FUNCTION public.my_assumed_seat() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_assumed_seat() TO authenticated;

-- The seal, with the region arms switched off while a seat is held.
CREATE OR REPLACE FUNCTION public.can_see_halqa(p_halqa uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT COALESCE(
    p_halqa IS NOT NULL
    AND (
      -- The halqa he is operating in: his own, or the seat he holds.
      p_halqa = my_halqa_id()

      -- ⚠️ THE REGION, ONLY WHILE HE IS NOT SITTING IN A SEAT. This is the
      -- narrowing: inside Golimar he is Golimar's Nazim and sees Golimar.
      OR (my_assumed_seat() IS NULL
          AND (
            EXISTS (SELECT 1 FROM halqas h
                     WHERE h.id = p_halqa
                       AND h.ilaqa_id IS NOT NULL
                       AND h.ilaqa_id = my_ilaqa_id())
            OR EXISTS (SELECT 1 FROM halqas h
                        WHERE h.id = p_halqa
                          AND h.zone_id IS NOT NULL
                          AND h.zone_id = my_zone_id())
          ))
    ), FALSE);
$fn$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  TAKING AND LEAVING
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.take_seat(p_kind text, p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
DECLARE
  v_existing uuid;
BEGIN
  IF p_kind <> 'halqa' THEN
    RAISE EXCEPTION 'Only a halqa seat may be taken' USING ERRCODE = '22023';
  END IF;

  -- ⚠️ ONE SEAT AT A TIME. Holding two would leave "Leave" with no single
  -- place to return him to.
  SELECT assumed_seat_id INTO v_existing FROM profiles WHERE id = auth.uid();
  IF v_existing IS NOT NULL THEN
    RAISE EXCEPTION 'Leave the seat you are holding first'
      USING ERRCODE = '55006';
  END IF;

  -- ⚠️ THE LOCK MAKES THE VACANCY CHECK ATOMIC. Without it `take_seat` and
  -- `assign_nazim_to_halqa` can interleave — both read "vacant", one seats a
  -- Nazim and the other seats the head. The halqas row is the shared mutex;
  -- §5 takes it too.
  PERFORM 1 FROM halqas WHERE id = p_id FOR UPDATE;

  -- One hop: a child of the ilaqa I head. `my_ilaqa_id()` is NULL for
  -- everyone who is not a seated ilaqa head, so this refuses them all.
  IF NOT EXISTS (SELECT 1 FROM halqas h
                  WHERE h.id = p_id
                    AND h.ilaqa_id IS NOT NULL
                    AND h.ilaqa_id = my_ilaqa_id()) THEN
    RAISE EXCEPTION 'That halqa is not in your ilaqa' USING ERRCODE = '42501';
  END IF;

  IF EXISTS (SELECT 1 FROM profiles p
              WHERE p.role = 'nazim' AND p.is_active AND p.halqa_id = p_id) THEN
    RAISE EXCEPTION 'That halqa already has a Nazim' USING ERRCODE = '42501';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET assumed_seat_kind = 'halqa', assumed_seat_id = p_id
   WHERE id = auth.uid();
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'take_seat', 'halqas', p_id,
         jsonb_build_object('kind', 'halqa')
    FROM profiles pr WHERE pr.id = auth.uid();
END;
$fn$;

CREATE OR REPLACE FUNCTION public.leave_seat()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
BEGIN
  -- Always allowed, and silent when there is no seat: the app calls this on
  -- every launch, and a launch must never fail because there was nothing to do.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET assumed_seat_kind = NULL, assumed_seat_id = NULL
   WHERE id = auth.uid() AND assumed_seat_id IS NOT NULL;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END;
$fn$;

REVOKE ALL ON FUNCTION public.take_seat(text, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.leave_seat() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.take_seat(text, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.leave_seat() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  APPOINTING ENDS THE SEAT
--
-- Reproduced from the live definition with two additions and nothing else
-- changed: the shared lock, and clearing any seat claim on the halqa being
-- filled. He has finished the job he sat down to do.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.assign_nazim_to_halqa(p_profile_id uuid, p_halqa uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
DECLARE
  v_name TEXT;
BEGIN
  IF NOT is_ilaqa_head() THEN
    RAISE EXCEPTION 'Only the Nazim-e-Ilaqa may place a Nazim'
      USING ERRCODE = '42501';
  END IF;

  -- The same mutex `take_seat` takes.
  PERFORM 1 FROM halqas WHERE id = p_halqa FOR UPDATE;

  IF NOT EXISTS (SELECT 1 FROM halqas
                  WHERE id = p_halqa AND ilaqa_id = my_ilaqa_id()) THEN
    RAISE EXCEPTION 'That halqa is not in your region' USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_name FROM unassigned_nazims() WHERE id = p_profile_id;
  IF v_name IS NULL THEN
    RAISE EXCEPTION 'He is not a Nazim between seats' USING ERRCODE = '42501';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- ⚠️ THE INCUMBENT FIRST. `profiles_one_nazim_per_halqa` allows one, so
  -- placing the newcomer while the old one still holds it raises a unique
  -- violation and rolls the whole assignment back.
  UPDATE profiles SET halqa_id = NULL, former_halqa_id = p_halqa
   WHERE role = 'nazim' AND is_active AND halqa_id = p_halqa;

  UPDATE profiles SET halqa_id = p_halqa, former_halqa_id = NULL
   WHERE id = p_profile_id;

  -- The vacancy is over, so nobody is standing in it.
  UPDATE profiles SET assumed_seat_kind = NULL, assumed_seat_id = NULL
   WHERE assumed_seat_kind = 'halqa' AND assumed_seat_id = p_halqa;

  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'assign_nazim', 'halqas', p_halqa,
         jsonb_build_object('nazim', v_name)
    FROM profiles pr WHERE pr.id = auth.uid();
END;
$fn$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE v_src TEXT;
BEGIN
  -- ⚠️ THE GUARD IS THE WHOLE MODEL. A client that could UPDATE these columns
  -- could become any halqa's Nazim.
  SELECT prosrc INTO v_src FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='guard_profile_privileges';
  IF position('assumed_seat_id' in v_src) = 0
  OR position('assumed_seat_kind' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §6 the seat columns are not in the guarded list';
  END IF;
  RAISE NOTICE 'OK    §6 both seat columns are guarded';

  -- The hinge honours the seat.
  SELECT prosrc INTO v_src FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='my_halqa_id';
  IF position('assumed_seat_id' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §6 my_halqa_id does not honour the seat';
  END IF;
  RAISE NOTICE 'OK    §6 my_halqa_id honours the seat';

  -- ⚠️ THE SEAL NARROWS, AND THE IDENTITY DOES NOT. Narrowing the identity
  -- functions instead disabled the feature; the header records why.
  SELECT prosrc INTO v_src FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='can_see_halqa';
  IF position('my_assumed_seat() IS NULL' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §6 can_see_halqa does not narrow while a seat is held';
  END IF;
  RAISE NOTICE 'OK    §6 the seal narrows while a seat is held';

  SELECT prosrc INTO v_src FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='my_ilaqa_id';
  IF position('assumed_seat' in v_src) <> 0 THEN
    RAISE EXCEPTION 'FAIL  §6 my_ilaqa_id was narrowed — that is identity, not visibility';
  END IF;
  RAISE NOTICE 'OK    §6 my_ilaqa_id is untouched identity';

  IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
                  WHERE n.nspname='public' AND p.proname IN ('take_seat','leave_seat')
                  GROUP BY 1 HAVING count(*) >= 1) THEN
    RAISE EXCEPTION 'FAIL  §6 the seat functions are missing';
  END IF;
  RAISE NOTICE 'OK    §6 take_seat and leave_seat exist';
END;
$verify$;
