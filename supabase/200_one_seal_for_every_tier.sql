-- 200 — ONE SEAL, EVERY TIER.
--
-- ── ⚠️ THE NAME AND SIGNATURE DO NOT CHANGE ───────────────────────────────
--
-- All 46 restrictive seals call `can_see_halqa(uuid)`. Not one of them is
-- edited here: only the FUNCTION BODY widens, from "my halqa" to "my halqa,
-- or one in my ilaqa, or one in my zone". This is exactly what patch 158 made
-- it a single function for, and this is the change it was made for.
--
-- ── ⚠️ VISIBILITY IS NOT AUTHORITY, AND §4 PROVES IT ──────────────────────
--
-- Measured before writing this patch:
--
--     policies calling can_see_halqa:  46 RESTRICTIVE (ALL)
--                                       1 PERMISSIVE  (SELECT, halqas)
--
-- Restrictive policies are ANDed — they can only NARROW. Widening this
-- function widens what the restriction permits, but a write still needs a
-- PERMISSIVE policy to allow it, and the only permissive policy using it
-- grants reads of halqa names. Write authority stays entirely on
-- `is_nazim_of()`, which carries its own vacancy rule.
--
-- So a head who can SEE every halqa in his region still cannot WRITE in any of
-- them. §4 asserts that and refuses to apply if it ever stops being true.
--
-- ── ⚠️ FLAT, NOT RECURSIVE, AND STABLE ────────────────────────────────────
--
-- It runs behind the seal on every read of 46 tables. `STABLE` lets the
-- planner evaluate it once per statement instead of once per row; the
-- comparisons are against the indexed columns 199 added. Depth is fixed, so
-- there is nothing to walk.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE ZONE SEAT
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles ADD COLUMN IF NOT EXISTS zone_id uuid REFERENCES zones(id);

ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_role_check
  CHECK (role = ANY (ARRAY['nazim_zone'::text, 'nazim_ilaqa'::text,
                           'nazim'::text, 'roofka'::text,
                           'member'::text, 'guest'::text]));

CREATE OR REPLACE FUNCTION public.my_zone_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT zone_id FROM profiles
   WHERE id = auth.uid() AND role = 'nazim_zone' AND is_active;
$fn$;

REVOKE ALL ON FUNCTION public.my_zone_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_zone_id() TO authenticated;

COMMENT ON FUNCTION public.my_zone_id() IS
  'The zone whose head this caller is, or NULL. Mirrors my_ilaqa_id(): the '
  'role is checked here so holding a zone_id without the seat grants nothing.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE SEAL, WIDENED
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.can_see_halqa(p_halqa uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $fn$
  SELECT COALESCE(
    p_halqa IS NOT NULL
    AND (
      -- Unchanged for everybody below the ilaqa: your own halqa.
      p_halqa = my_halqa_id()

      -- A halqa in the ilaqa I head. `my_ilaqa_id()` is NULL for everyone
      -- who is not a seated ilaqa head, so this arm is dead for them.
      OR EXISTS (SELECT 1 FROM halqas h
                  WHERE h.id = p_halqa
                    AND h.ilaqa_id IS NOT NULL
                    AND h.ilaqa_id = my_ilaqa_id())

      -- A halqa in the zone I head, through 199's denormalised column.
      OR EXISTS (SELECT 1 FROM halqas h
                  WHERE h.id = p_halqa
                    AND h.zone_id IS NOT NULL
                    AND h.zone_id = my_zone_id())
    ), FALSE);
$fn$;

COMMENT ON FUNCTION public.can_see_halqa(uuid) IS
  'Whether the caller may SEE rows belonging to this halqa — the single place '
  'cross-tenant visibility is decided, called by all 46 restrictive seals. '
  'Widened in 200 to admit the ilaqa and zone tiers. It grants no authority: '
  'the seals are RESTRICTIVE and can only narrow, so writes still require a '
  'permissive policy, and those route through is_nazim_of().';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE HALQA LIST FOLLOWS
-- ═══════════════════════════════════════════════════════════════════════════

-- The one permissive policy that uses the function. A head must be able to
-- list the halqas he oversees, which is what this already says — it simply
-- means more now.
DROP POLICY IF EXISTS halqas_select ON halqas;
CREATE POLICY halqas_select ON halqas FOR SELECT TO authenticated
  USING (can_see_halqa(id));


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION — including the owner's hard gate
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_bad   INT;
  v_names TEXT;
BEGIN
  -- ⚠️ THE GATE: visibility must never become management authority.
  --
  -- A PERMISSIVE policy GRANTS. If one ever used can_see_halqa for anything
  -- but SELECT, an ilaqa head's READ access would silently become WRITE
  -- access across every halqa in his region. Restrictive policies cannot do
  -- that — they only narrow — which is why 46 of them are safe to widen.
  SELECT count(*), string_agg(tablename || '.' || policyname, ', ')
    INTO v_bad, v_names
    FROM pg_policies
   WHERE schemaname = 'public'
     AND permissive = 'PERMISSIVE'
     AND cmd <> 'SELECT'
     AND (coalesce(qual,'') || coalesce(with_check,'')) LIKE '%can_see_halqa%';

  IF v_bad <> 0 THEN
    RAISE EXCEPTION
      'FAIL  §4 % permissive non-SELECT policy(s) use can_see_halqa: % — '
      'widening it would turn visibility into write authority', v_bad, v_names;
  END IF;
  RAISE NOTICE 'OK    §4 no permissive write policy uses can_see_halqa';

  -- The seals themselves are untouched and still restrictive.
  SELECT count(*) INTO v_bad
    FROM pg_policies
   WHERE schemaname='public' AND policyname='halqa_seal'
     AND permissive <> 'RESTRICTIVE';
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'FAIL  §4 % halqa_seal(s) are no longer restrictive', v_bad;
  END IF;
  RAISE NOTICE 'OK    §4 every halqa_seal is still RESTRICTIVE';

  -- The function is STABLE. VOLATILE would turn the seal into a per-row call
  -- across the whole app — 158 says so and it is still true.
  IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
                  WHERE n.nspname='public' AND p.proname='can_see_halqa'
                    AND p.provolatile = 's') THEN
    RAISE EXCEPTION 'FAIL  §4 can_see_halqa is not STABLE';
  END IF;
  RAISE NOTICE 'OK    §4 can_see_halqa is STABLE';

  -- And it still refuses a NULL, which is what keeps unseated rows invisible.
  IF can_see_halqa(NULL) IS NOT FALSE THEN
    RAISE EXCEPTION 'FAIL  §4 can_see_halqa(NULL) must be false';
  END IF;
  RAISE NOTICE 'OK    §4 can_see_halqa(NULL) is false';
END;
$verify$;
