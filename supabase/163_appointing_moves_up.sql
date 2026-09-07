-- 163 — STAGE 3b: appointing moves up to the Nazim-e-Ilaqa.
--
-- Run AFTER 162. IDEMPOTENT. See HALQA.md.
--
-- ── WHAT MOVES AND WHAT DOES NOT ────────────────────────────────────────────
--
-- HALQA.md: the two actions live "in the Nazim's More section — until the
-- Ilaqa exists, at which point appointing moves up to him".
--
-- ADDING a Nazim is appointing, so it moves. HANDING OVER YOUR OWN SEAT is
-- not — it is a man resigning his own office to a successor he names, and the
-- design keeps it with him. `hand_over_seat()` is untouched.
--
-- ⚠️ "MOVES" MEANS THE NAZIM LOSES IT, not that both can do it. Two people
-- able to found halqas in a region with one head is not a transition, it is
-- two policies. `add_nazim` now asks which world it is in.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · The head acts in a vacant seat
-- ═══════════════════════════════════════════════════════════════════════════
--
-- HALQA.md: "A halqa can be left vacant — removal and displacement do not
-- require a successor, unlike handover. While vacant, the Nazim-e-Ilaqa acts
-- in the seat."
--
-- ⚠️ THIS WIDENS 71 POLICIES AT ONCE, and that is the point of them all asking
-- one predicate. It is also the narrowest possible widening: his own region,
-- and only a halqa that has NO seated Nazim. The moment one is appointed the
-- branch goes false again and the head is back to oversight.
--
-- Without it a vacant halqa is a halqa nobody can run: its members, money and
-- Rudad cycle continue and no account on earth can act on them.
CREATE OR REPLACE FUNCTION public.is_nazim_of(p_halqa uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT p_halqa IS NOT NULL
     AND (
       EXISTS (SELECT 1 FROM profiles
                WHERE id = auth.uid()
                  AND role = 'nazim'
                  AND is_active
                  AND halqa_id = p_halqa)
       -- Acting in a vacancy, in his own region only.
       OR (my_ilaqa_id() IS NOT NULL
           AND EXISTS (SELECT 1 FROM halqas h
                        WHERE h.id = p_halqa
                          AND h.ilaqa_id = my_ilaqa_id())
           AND NOT EXISTS (SELECT 1 FROM profiles p
                            WHERE p.role = 'nazim' AND p.is_active
                              AND p.halqa_id = p_halqa))
     );
$fn$;

COMMENT ON FUNCTION public.is_nazim_of(uuid) IS
  'Do I run THIS halqa. True for its seated Nazim, and for the '
  'Nazim-e-Ilaqa while the seat is VACANT — never while somebody holds it.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · Who may appoint
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ `NOT ilaqa_has_head()` IS WHAT MAKES IT A HANDOVER OF POWER rather than a
-- second copy of it. Before the region has a head, a seated Nazim founds the
-- halqas — he has to, because the head does not exist yet and somebody must
-- create the second halqa that brings him into being. Afterwards it is the
-- head's alone.
CREATE OR REPLACE FUNCTION public.ilaqa_has_head()
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE role = 'nazim_ilaqa' AND is_active);
$fn$;

REVOKE ALL ON FUNCTION public.ilaqa_has_head() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilaqa_has_head() TO authenticated;

CREATE OR REPLACE FUNCTION public.may_appoint_nazims()
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT CASE WHEN ilaqa_has_head()
              THEN is_ilaqa_head()
              ELSE is_nazim_of(my_halqa_id())
         END;
$fn$;

REVOKE ALL ON FUNCTION public.may_appoint_nazims() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.may_appoint_nazims() TO authenticated;

COMMENT ON FUNCTION public.may_appoint_nazims() IS
  'Whether this caller may create a halqa and put a Nazim in it. A seated '
  'Nazim until the region has a head; the head alone afterwards. The app asks '
  'this to decide whether to show the tile.';

-- ── add_nazim: one clause changes, the rest is 159's ─────────────────────
CREATE OR REPLACE FUNCTION public.add_nazim(p_profile_id uuid, p_halqa_name text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_halqa UUID;
  v_name  TEXT;
BEGIN
  IF NOT may_appoint_nazims() THEN
    RAISE EXCEPTION 'Appointing Nazims is not yours to do' USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_name FROM profiles
   WHERE id = p_profile_id AND halqa_id IS NULL AND is_active;
  IF v_name IS NULL THEN
    RAISE EXCEPTION 'That account is not free to be given a halqa'
      USING ERRCODE = '42501';
  END IF;

  v_halqa := found_halqa(p_halqa_name);

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET
    role               = 'nazim',
    halqa_id           = v_halqa,
    former_halqa_id    = NULL,
    is_circle_incharge = FALSE,
    is_bazm_incharge   = FALSE,
    is_pocket_incharge = FALSE,
    department         = 'general',
    circle_id          = NULL,
    pocket_id          = NULL,
    bazm_id            = NULL
   WHERE id = p_profile_id;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'add_nazim', 'halqas', v_halqa,
         jsonb_build_object('halqa', p_halqa_name, 'nazim', v_name)
    FROM profiles pr WHERE pr.id = auth.uid();

  RETURN v_halqa;
END;
$fn$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · Who he may put in a halqa
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ SAME REASON `eligible_successors()` IS AN RPC (159 §5): a Nazim between
-- seats has `halqa_id IS NULL`, and the profiles seal admits
-- `can_see_halqa(halqa_id) OR id = auth.uid()`, which NULL satisfies neither
-- of. A plain query from the head's screen would return an empty list and look
-- entirely healthy.
CREATE OR REPLACE FUNCTION public.unassigned_nazims()
RETURNS TABLE (id uuid, full_name text, avatar_url text, former_halqa text)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT p.id, p.full_name, p.avatar_url,
         (SELECT h.name FROM halqas h WHERE h.id = p.former_halqa_id)
    FROM profiles p
   WHERE is_ilaqa_head()
     AND p.role = 'nazim' AND p.is_active AND p.halqa_id IS NULL
   ORDER BY p.full_name;
$fn$;

REVOKE ALL ON FUNCTION public.unassigned_nazims() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.unassigned_nazims() TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 · Assigning, and removing
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE SITTING NAZIM IS DISPLACED, NOT DELETED. He keeps the rank, loses the
-- halqa, and is remembered where he was — exactly the state `hand_over_seat()`
-- leaves the outgoing man in, so he meets the SAME waiting screen and the same
-- question. One state, one screen, whichever way he got there.
CREATE OR REPLACE FUNCTION public.assign_nazim_to_halqa(
  p_profile_id uuid, p_halqa uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_name TEXT;
BEGIN
  IF NOT is_ilaqa_head() THEN
    RAISE EXCEPTION 'Only the Nazim-e-Ilaqa may place a Nazim'
      USING ERRCODE = '42501';
  END IF;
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
  -- violation and rolls the whole assignment back — correct, and it would read
  -- as a mysterious failure rather than as a displacement. Same ordering rule
  -- as `hand_over_seat()`, for the same reason.
  UPDATE profiles SET halqa_id = NULL, former_halqa_id = p_halqa
   WHERE role = 'nazim' AND is_active AND halqa_id = p_halqa;

  UPDATE profiles SET halqa_id = p_halqa, former_halqa_id = NULL
   WHERE id = p_profile_id;

  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'assign_nazim', 'halqas', p_halqa,
         jsonb_build_object('nazim', v_name)
    FROM profiles pr WHERE pr.id = auth.uid();
END;
$fn$;

REVOKE ALL ON FUNCTION public.assign_nazim_to_halqa(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_nazim_to_halqa(uuid, uuid) TO authenticated;

-- Leave a halqa vacant. The head acts in the seat until somebody is placed —
-- see §1, which is what stops this being a way to orphan an organisation.
CREATE OR REPLACE FUNCTION public.vacate_halqa(p_halqa uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_rows INT;
BEGIN
  IF NOT is_ilaqa_head() THEN
    RAISE EXCEPTION 'Only the Nazim-e-Ilaqa may remove a Nazim'
      USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM halqas
                  WHERE id = p_halqa AND ilaqa_id = my_ilaqa_id()) THEN
    RAISE EXCEPTION 'That halqa is not in your region' USING ERRCODE = '42501';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET halqa_id = NULL, former_halqa_id = p_halqa
   WHERE role = 'nazim' AND is_active AND halqa_id = p_halqa;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  IF v_rows = 0 THEN
    RAISE EXCEPTION 'That halqa is already vacant' USING ERRCODE = '42501';
  END IF;

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id,
                         details)
  SELECT auth.uid(), pr.full_name, 'vacate_halqa', 'halqas', p_halqa, '{}'::jsonb
    FROM profiles pr WHERE pr.id = auth.uid();
END;
$fn$;

REVOKE ALL ON FUNCTION public.vacate_halqa(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vacate_halqa(uuid) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 · Proof — nothing changed with one halqa and no head
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_nazim UUID;
  v_seen  INT;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  IF NOT ilaqa_has_head() AND may_appoint_nazims() THEN
    RAISE NOTICE 'OK   §2 with no region head, the Nazim still appoints';
  ELSE
    RAISE NOTICE 'FAIL §2 the Nazim lost the power with nobody to inherit it';
  END IF;

  -- ⚠️ §1's new branch must be DEAD for him: he is not a region head, so the
  --    vacancy clause cannot hand him anybody else's halqa.
  IF is_nazim_of(my_halqa_id()) AND NOT is_nazim_of(gen_random_uuid()) THEN
    RAISE NOTICE 'OK   §1 he runs his own halqa and no invented one';
  ELSE
    RAISE NOTICE 'FAIL §1 is_nazim_of() widened for a plain Nazim';
  END IF;

  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles;
  RESET ROLE;
  IF v_seen = 5 THEN
    RAISE NOTICE 'OK   §1 and still reads exactly his own five circles';
  ELSE
    RAISE NOTICE 'FAIL §1 the Nazim now reads % circles', v_seen;
  END IF;

  SELECT COUNT(*) INTO v_seen FROM unassigned_nazims();
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   §3 the unassigned list is empty for a Nazim';
  ELSE
    RAISE NOTICE 'FAIL §3 a Nazim reads % unassigned Nazims', v_seen;
  END IF;

  BEGIN
    PERFORM vacate_halqa(my_halqa_id());
    RAISE NOTICE 'FAIL §4 a Nazim vacated his own halqa';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'OK   §4 removal is refused to anyone but the region head';
  END;

  PERFORM set_config('request.jwt.claims', NULL, true);
END;
$verify$;

COMMIT;
