-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — SECURITY HARDENING
--
-- Principle: PostgreSQL is the authorization boundary. Flutter's permission
-- getters are UI hints and are never trusted. Every rule below holds even if
-- the app is bypassed entirely and the attacker talks to PostgREST directly.
--
-- Run AFTER 00_schema.sql, PART 9, 00b, 00c, 00d.
-- Order within this file matters. Run top to bottom.
--
-- FINDINGS ADDRESSED (all verified against the deployed schema):
--   A. CRITICAL — any user could set their own role to 'nazim'
--   B. CRITICAL — signup metadata chose the account's role
--   C. CRITICAL — 10 SECURITY DEFINER functions had a mutable search_path
--   D. HIGH     — EXECUTE on privileged functions was granted to PUBLIC
--   E. HIGH     — any authenticated user could forge audit_log entries
--   F. HIGH     — In-Charge insert/update on org_members had no scope check
--   G. MEDIUM   — handover_until was client-writable and client-evaluated
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- PART A — PRIVILEGE ESCALATION VIA profiles UPDATE   [CRITICAL]
--
-- Before: profiles_update_own is USING (auth.uid() = id) with no column
-- restriction and no WITH CHECK. Every privilege field lives on this row, so:
--
--   PATCH /rest/v1/profiles?id=eq.<self>   {"role":"nazim"}
--
-- ...made the caller Nazim. One request, no app involvement.
--
-- Fix has two independent layers. Either alone would stop it; both together
-- mean a mistake in one does not reopen the hole.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── A1. Column-level UPDATE grant ──────────────────────────────────────────
-- Clients may edit their own name and phone. Nothing else. Every privileged
-- field becomes unwritable through PostgREST by any client role.
--
-- This applies to Nazim too, and that is correct: CLAUDE.md rule 10 says role
-- changes go through assign_role(), never a direct flag update.

REVOKE UPDATE ON profiles FROM anon, authenticated;
GRANT  UPDATE (full_name, phone) ON profiles TO authenticated;

-- ── A2. Trigger backstop ───────────────────────────────────────────────────
-- Defence in depth: if the grant above is ever widened by accident, this still
-- refuses privilege changes that did not come from an approved RPC. Approved
-- functions set a transaction-local flag; nothing else can.

CREATE OR REPLACE FUNCTION guard_profile_privileges()
RETURNS TRIGGER AS $$
BEGIN
  IF COALESCE(current_setting('muqaddim.privileged_op', true), 'off') = 'on' THEN
    RETURN NEW;  -- called from assign_role() or another vetted function
  END IF;

  IF NEW.role               IS DISTINCT FROM OLD.role
  OR NEW.is_circle_incharge IS DISTINCT FROM OLD.is_circle_incharge
  OR NEW.is_bazm_incharge   IS DISTINCT FROM OLD.is_bazm_incharge
  OR NEW.is_pocket_incharge IS DISTINCT FROM OLD.is_pocket_incharge
  OR NEW.department         IS DISTINCT FROM OLD.department
  OR NEW.circle_id          IS DISTINCT FROM OLD.circle_id
  OR NEW.pocket_id          IS DISTINCT FROM OLD.pocket_id
  OR NEW.handover_until     IS DISTINCT FROM OLD.handover_until
  OR NEW.id                 IS DISTINCT FROM OLD.id
  THEN
    RAISE EXCEPTION
      'Privilege fields on profiles may only be changed via assign_role()';
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS profiles_guard_privileges ON profiles;
CREATE TRIGGER profiles_guard_privileges
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION guard_profile_privileges();


-- ═══════════════════════════════════════════════════════════════════════════
-- PART B — PRIVILEGE ESCALATION AT SIGNUP   [CRITICAL]
--
-- Before: handle_new_user() took role and department straight from
-- raw_user_meta_data, which is entirely attacker-controlled at sign-up:
--
--   POST /auth/v1/signup
--   {"email":"...","password":"...","data":{"role":"nazim"}}
--
-- ...created a Nazim. Self-service admin.
--
-- Fix: new accounts are ALWAYS roofka/general. Elevation happens only through
-- assign_role(), by an existing Nazim, and is audited. full_name is still
-- taken from metadata — it is a display string, not an authorization input.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, full_name, role, department)
  VALUES (
    NEW.id,
    -- Display name only. Trimmed and length-capped so metadata cannot be used
    -- to stuff the table or break layouts.
    NULLIF(LEFT(TRIM(COALESCE(NEW.raw_user_meta_data->>'full_name', '')), 120), ''),
    'roofka',    -- NEVER from metadata
    'general'    -- NEVER from metadata
  );
  RETURN NEW;
EXCEPTION WHEN not_null_violation THEN
  -- full_name is NOT NULL; fall back rather than blocking the signup.
  INSERT INTO profiles (id, full_name, role, department)
  VALUES (NEW.id, 'New User', 'roofka', 'general');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- PART C — MUTABLE search_path IN SECURITY DEFINER FUNCTIONS   [CRITICAL]
--
-- A SECURITY DEFINER function without a pinned search_path runs privileged
-- code against whatever schema the CALLER puts first. A caller who can create
-- objects in a schema on their path can shadow `profiles` with their own table
-- and make is_nazim() return true.
--
-- Deployed schema had 10 SECURITY DEFINER functions and 0 pinned paths.
-- pg_temp is pinned LAST so temp objects can never shadow public.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER FUNCTION is_nazim()                      SET search_path = public, pg_temp;
ALTER FUNCTION is_circle_incharge()            SET search_path = public, pg_temp;
ALTER FUNCTION is_bazm_incharge()              SET search_path = public, pg_temp;
ALTER FUNCTION is_pocket_incharge()            SET search_path = public, pg_temp;
ALTER FUNCTION is_finance_roofka()             SET search_path = public, pg_temp;
ALTER FUNCTION is_library_roofka()             SET search_path = public, pg_temp;
ALTER FUNCTION my_circle_id()                  SET search_path = public, pg_temp;
ALTER FUNCTION my_pocket_id()                  SET search_path = public, pg_temp;
ALTER FUNCTION update_updated_at()             SET search_path = public, pg_temp;
ALTER FUNCTION recalculate_engagement(TEXT, UUID)
                                               SET search_path = public, pg_temp;
ALTER FUNCTION trigger_recalculate_engagement() SET search_path = public, pg_temp;
ALTER FUNCTION assign_role(UUID, TEXT, UUID, UUID)
                                               SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- PART D — LEAST PRIVILEGE ON FUNCTION EXECUTION   [HIGH]
--
-- Postgres grants EXECUTE to PUBLIC by default. assign_role() checks is_nazim()
-- internally, but an unauthenticated role should not be able to call it at all.
--
-- The is_* helpers must stay executable by anon AND authenticated: RLS policy
-- expressions call them as the querying role, so revoking would break every
-- policy that references them.
-- ═══════════════════════════════════════════════════════════════════════════

REVOKE EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) TO authenticated;

-- Engagement recalculation is a system routine driven by the attendance
-- trigger. No client should invoke it directly.
REVOKE EXECUTE ON FUNCTION recalculate_engagement(TEXT, UUID) FROM PUBLIC, anon, authenticated;

-- The guard is trigger-only.
REVOKE EXECUTE ON FUNCTION guard_profile_privileges() FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- PART E — AUDIT LOG INTEGRITY   [HIGH]
--
-- Before: audit_insert_any let ANY authenticated user insert arbitrary rows —
-- forging actions by other people, or flooding the log to bury a real event.
-- An audit trail a suspect can write is not an audit trail.
--
-- After: no client may write it. Only SECURITY DEFINER functions do, and they
-- bypass RLS because the function owner owns the table.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "audit_insert_any" ON audit_log;
REVOKE INSERT, UPDATE, DELETE ON audit_log FROM anon, authenticated;

-- Nazim keeps read access via the existing audit_select_nazim policy.
-- Nobody, including Nazim, may edit or delete entries.


-- ═══════════════════════════════════════════════════════════════════════════
-- PART F — CROSS-POCKET / CROSS-CIRCLE WRITES ON org_members   [HIGH]
--
-- Before: om_insert_incharge / om_update_incharge checked only WHETHER the
-- caller held an In-Charge flag, never WHICH scope it applied to. A Pocket
-- In-Charge could insert or edit members of ANY other pocket, and a Bazm IC
-- could write circle members.
--
-- After: authority is scoped to the row being written. Circle IC remains
-- entirely unable to touch pocket members — CLAUDE.md rule 17.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "om_insert_incharge" ON org_members;
DROP POLICY IF EXISTS "om_update_incharge" ON org_members;

CREATE POLICY "om_insert_scoped" ON org_members FOR INSERT
  WITH CHECK (
    is_nazim()
    -- Bazm IC: any pocket member, never a circle member.
    OR (is_bazm_incharge()   AND member_type = 'pocket')
    -- Pocket IC: their own pocket only.
    OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
    -- Circle IC: their own circle only, and never a pocket member.
    OR (is_circle_incharge() AND member_type = 'circle' AND circle_id = my_circle_id())
  );

CREATE POLICY "om_update_scoped" ON org_members FOR UPDATE
  USING (
    is_nazim()
    OR (is_bazm_incharge()   AND member_type = 'pocket')
    OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
    OR (is_circle_incharge() AND member_type = 'circle' AND circle_id = my_circle_id())
  )
  -- WITH CHECK stops a permitted row being MOVED out of the caller's scope,
  -- e.g. a Pocket IC reassigning a member into another pocket.
  WITH CHECK (
    is_nazim()
    OR (is_bazm_incharge()   AND member_type = 'pocket')
    OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
    OR (is_circle_incharge() AND member_type = 'circle' AND circle_id = my_circle_id())
  );

-- Deletion was never granted a policy, so it is already denied. Make it
-- explicit and narrow rather than leaving it to inference.
CREATE POLICY "om_delete_scoped" ON org_members FOR DELETE
  USING (
    is_nazim()
    OR (is_bazm_incharge()   AND member_type = 'pocket')
    OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- PART G — SERVER-SIDE HANDOVER + ATOMIC ROLE TRANSFER   [MEDIUM]
--
-- Two problems:
--   1. handover_until was client-writable (fixed in PART A) and evaluated with
--      Flutter's DateTime.now() — a device clock. Authorization must never
--      depend on the client's clock.
--   2. assign_role() read the current holder and then updated, with nothing
--      preventing two concurrent transfers from both "winning".
--
-- After: the outgoing holder's grace window is stamped by the DATABASE clock,
-- the transfer is serialised with row locks, and the flag that PART A's
-- trigger looks for is set for exactly this transaction.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION assign_role(
  p_profile_id  UUID,
  p_new_role    TEXT,
  p_circle_id   UUID DEFAULT NULL,
  p_pocket_id   UUID DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  v_actor   UUID := auth.uid();
  v_name    TEXT;
  v_grace   TIMESTAMPTZ := NOW() + INTERVAL '24 hours';
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can assign roles';
  END IF;

  -- Whitelist. Prevents an arbitrary string reaching the department CHECK or
  -- silently matching nothing and leaving the target in a half-changed state.
  IF p_new_role NOT IN ('circle_incharge','bazm_incharge','pocket_incharge',
                        'finance','library','roofka') THEN
    RAISE EXCEPTION 'Unknown role: %', p_new_role;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'Target profile does not exist';
  END IF;

  -- Scope arguments must be real, or a role could be pinned to a dangling id.
  IF p_circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM circles WHERE id = p_circle_id) THEN
    RAISE EXCEPTION 'Circle does not exist';
  END IF;
  IF p_pocket_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM pockets WHERE id = p_pocket_id) THEN
    RAISE EXCEPTION 'Pocket does not exist';
  END IF;

  -- Authorise PART A's trigger for this transaction only (third arg = local).
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- Lock every row this transfer touches, in a stable order, so two concurrent
  -- transfers serialise instead of interleaving.
  PERFORM 1 FROM profiles
   WHERE id = p_profile_id
      OR (p_new_role = 'circle_incharge' AND circle_id = p_circle_id AND is_circle_incharge)
      OR (p_new_role = 'pocket_incharge' AND pocket_id = p_pocket_id AND is_pocket_incharge)
      OR (p_new_role = 'bazm_incharge'   AND is_bazm_incharge)
   ORDER BY id
     FOR UPDATE;

  -- Demote the outgoing holder and stamp the grace window from the DB clock.
  IF p_new_role = 'circle_incharge' AND p_circle_id IS NOT NULL THEN
    UPDATE profiles
       SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE circle_id = p_circle_id AND is_circle_incharge AND id <> p_profile_id;
  END IF;

  IF p_new_role = 'pocket_incharge' AND p_pocket_id IS NOT NULL THEN
    UPDATE profiles
       SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE pocket_id = p_pocket_id AND is_pocket_incharge AND id <> p_profile_id;
  END IF;

  IF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles
       SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge AND id <> p_profile_id;
  END IF;

  -- Promote the incoming holder. Same statement as the demotion above, same
  -- transaction, so the role is never held by two people or by nobody.
  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    department = CASE
      WHEN p_new_role = 'finance' THEN 'finance'
      WHEN p_new_role = 'library' THEN 'library'
      ELSE 'general'
    END,
    circle_id = COALESCE(p_circle_id, circle_id),
    pocket_id = COALESCE(p_pocket_id, pocket_id),
    handover_until = NULL   -- the incoming holder is not in handover
  WHERE id = p_profile_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'role_assigned', 'profiles', p_profile_id,
          jsonb_build_object('new_role', p_new_role,
                             'circle_id', p_circle_id,
                             'pocket_id', p_pocket_id));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) TO authenticated;

-- Server-side handover check. Any policy needing handover semantics must call
-- THIS, never a timestamp computed on a phone.
CREATE OR REPLACE FUNCTION is_in_handover(p_profile_id UUID)
RETURNS BOOLEAN AS $$
  SELECT COALESCE(handover_until > NOW(), FALSE)
    FROM profiles WHERE id = p_profile_id;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

GRANT EXECUTE ON FUNCTION is_in_handover(UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- VERIFY — every query below should return the stated result
-- ═══════════════════════════════════════════════════════════════════════════

-- 1. Clients may update ONLY full_name and phone. Expect exactly those two.
SELECT grantee, column_name
FROM information_schema.column_privileges
WHERE table_name = 'profiles' AND privilege_type = 'UPDATE'
  AND grantee IN ('anon', 'authenticated')
ORDER BY grantee, column_name;

-- 2. No SECURITY DEFINER function may have an unpinned search_path.
--    Expect ZERO rows.
SELECT p.proname AS unpinned_security_definer
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.prosecdef
  AND (p.proconfig IS NULL
       OR NOT EXISTS (SELECT 1 FROM unnest(p.proconfig) c
                       WHERE c LIKE 'search_path=%'))
ORDER BY 1;

-- 3. Signup must never read role from metadata. Expect ZERO rows.
SELECT 'handle_new_user still trusts metadata' AS finding
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'handle_new_user'
  AND pg_get_functiondef(p.oid) LIKE '%raw_user_meta_data%role%';

-- 4. No client role may write the audit log. Expect ZERO rows.
SELECT grantee, privilege_type
FROM information_schema.table_privileges
WHERE table_name = 'audit_log'
  AND grantee IN ('anon', 'authenticated')
  AND privilege_type IN ('INSERT', 'UPDATE', 'DELETE');

-- 5. org_members write policies must be the scoped ones.
--    Expect om_insert_scoped, om_update_scoped, om_delete_scoped.
SELECT polname, CASE polcmd
         WHEN 'a' THEN 'INSERT' WHEN 'w' THEN 'UPDATE'
         WHEN 'd' THEN 'DELETE' WHEN 'r' THEN 'SELECT' ELSE polcmd::text END AS cmd
FROM pg_policy
WHERE polrelid = 'org_members'::regclass AND polcmd <> 'r'
ORDER BY 1;

-- 6. The privilege guard trigger must be attached. Expect one row.
SELECT tgname FROM pg_trigger
WHERE tgrelid = 'profiles'::regclass AND tgname = 'profiles_guard_privileges';
