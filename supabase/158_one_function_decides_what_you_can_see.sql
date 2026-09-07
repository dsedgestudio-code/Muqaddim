-- 158 — STAGE 1f: the seal asks a FUNCTION, not a literal.
--
-- Run AFTER 157. IDEMPOTENT. See HALQA.md.
--
-- ── WHY, AND WHY NOW RATHER THAN LATER ──────────────────────────────────────
--
-- 156 wrote `halqa_id = my_halqa_id()` inline into 43 RESTRICTIVE policies.
-- That is correct today and it hard-codes an answer that is already known to
-- be changing.
--
-- ⚠️ RESTRICTIVE POLICIES ARE **ANDed** WITH EVERYTHING. So when stage 3 adds
-- the Nazim-e-Ilaqa — who must read every halqa in his region — no permissive
-- policy can let him past them. He is blocked by all 43 regardless of what he
-- is granted. Stage 3 therefore has to rewrite every one of them.
--
-- Naming the question once means stage 3 changes ONE function body instead,
-- and every policy that exists or is ever added inherits the new answer.
--
-- This is not speculative generality. The owner asked whether a further tier —
-- a Zone, a collection of Ilaqas — would be easier this way. It would, and
-- that is a side effect: the change pays for itself on the Ilaqa alone, which
-- is already agreed and already scheduled.
--
-- ── WHAT WAS DELIBERATELY NOT BUILT ─────────────────────────────────────────
--
-- Not a recursive `org_units` table with a `parent_id` and arbitrary depth.
-- The tiers differ in BEHAVIOUR, not merely in depth: a Nazim runs a halqa, a
-- Nazim-e-Ilaqa oversees several and appoints their Nazims, and they have
-- different powers and different screens. Collapsing them into anonymous nodes
-- would lose the names the whole domain is expressed in and buy nothing,
-- because the recursion is not where the difficulty lives — the differing
-- authority is.
--
-- One function, one honest question, and a comment saying where to change it.

BEGIN;

-- ⚠️ THE ONE PLACE "WHOSE DATA MAY I SEE" IS ANSWERED.
--
-- Today: your own halqa, and nothing else.
--
-- Stage 3 widens this and touches nothing else. The Nazim-e-Ilaqa's version is
-- roughly:
--
--     SELECT p_halqa = my_halqa_id()
--         OR EXISTS (SELECT 1 FROM halqas h
--                     WHERE h.id = p_halqa AND h.ilaqa_id = my_ilaqa_id());
--
-- A Zone tier would add one more hop to the same expression. No policy, no
-- table and no column changes for either.
--
-- ⚠️ STABLE, NOT VOLATILE, AND IT MATTERS. This runs per row on every read of
-- every sealed table. STABLE lets the planner evaluate it once per statement
-- instead of once per row; marking it VOLATILE would turn the seal into a
-- per-row function call across the whole app.
CREATE OR REPLACE FUNCTION public.can_see_halqa(p_halqa uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT p_halqa IS NOT NULL AND p_halqa = my_halqa_id();
$fn$;

REVOKE ALL ON FUNCTION public.can_see_halqa(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_see_halqa(uuid) TO authenticated;

COMMENT ON FUNCTION public.can_see_halqa(uuid) IS
  'Whether the caller may see rows belonging to this halqa. The single place '
  'cross-halqa visibility is decided — widen HERE for the Nazim-e-Ilaqa, and '
  'for any tier above it. Every restrictive seal calls this.';

-- ── Re-point all 43 seals at it ─────────────────────────────────────────────
DO $reseal$
DECLARE
  r       RECORD;
  v_using TEXT;
  v_done  INT := 0;
BEGIN
  FOR r IN
    SELECT DISTINCT tablename AS t FROM pg_policies
     WHERE schemaname = 'public' AND policyname = 'halqa_seal'
     ORDER BY tablename
  LOOP
    IF r.t = 'audit_log' THEN
      v_using := 'actor_id IN (SELECT pr.id FROM profiles pr '
              || 'WHERE can_see_halqa(pr.halqa_id))';
    ELSIF r.t = 'profiles' THEN
      -- Your own row, always — an unassigned Nazim has a NULL halqa and could
      -- otherwise not read himself. See 156.
      v_using := '(can_see_halqa(halqa_id) OR id = auth.uid())';
    ELSE
      v_using := 'can_see_halqa(halqa_id)';
    END IF;

    EXECUTE format('DROP POLICY halqa_seal ON %I', r.t);
    EXECUTE format(
      'CREATE POLICY halqa_seal ON %I AS RESTRICTIVE FOR ALL TO authenticated '
      || 'USING (%s)', r.t, v_using);
    v_done := v_done + 1;
  END LOOP;

  RAISE NOTICE 're-pointed % seals at can_see_halqa()', v_done;
END;
$reseal$;

-- ── Proof ───────────────────────────────────────────────────────────────────
--
-- The same test 156 ended on, because the guarantee must be unchanged: this
-- patch is a refactor, and a refactor that quietly widens a security boundary
-- is worse than the duplication it removed.
DO $verify$
DECLARE
  v_other  UUID;
  v_member UUID;
  v_nazim  UUID;
  v_seen   INT;
  v_own    INT;
  v_inline INT;
BEGIN
  -- (a) No seal still carries the literal — otherwise stage 3 would widen the
  --     function and silently leave some tables behind.
  SELECT COUNT(*) INTO v_inline FROM pg_policies
   WHERE schemaname = 'public' AND policyname = 'halqa_seal'
     AND qual NOT LIKE '%can_see_halqa%';
  IF v_inline = 0 THEN
    RAISE NOTICE 'OK   every seal asks can_see_halqa()';
  ELSE
    RAISE NOTICE 'FAIL % seals still hard-code the comparison', v_inline;
  END IF;

  SELECT id INTO v_member FROM profiles
   WHERE role <> 'nazim' AND is_active AND circle_id IS NOT NULL LIMIT 1;
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;

  INSERT INTO halqas (name) VALUES ('__verify_only__') RETURNING id INTO v_other;
  INSERT INTO circles (name, halqa_id) VALUES ('__verify_circle__', v_other);

  -- (b) ⚠️ AS `authenticated`, or RLS does not apply and this proves nothing.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles WHERE halqa_id = v_other;
  SELECT COUNT(*) INTO v_own  FROM circles;
  RESET ROLE;

  IF v_seen = 0 AND v_own = 5 THEN
    RAISE NOTICE 'OK   a member still sees his own five and none of theirs';
  ELSE
    RAISE NOTICE 'FAIL member saw % foreign, % own (expected 0 and 5)', v_seen, v_own;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_seen FROM circles WHERE halqa_id = v_other;
  SELECT COUNT(*) INTO v_own  FROM circles;
  RESET ROLE;

  IF v_seen = 0 AND v_own = 5 THEN
    RAISE NOTICE 'OK   the Nazim still sees his own five and none of theirs';
  ELSE
    RAISE NOTICE 'FAIL Nazim saw % foreign, % own (expected 0 and 5)', v_seen, v_own;
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
  DELETE FROM circles WHERE halqa_id = v_other;
  DELETE FROM halqas  WHERE id = v_other;
  RAISE NOTICE 'OK   verification halqa removed';
END;
$verify$;

COMMIT;
