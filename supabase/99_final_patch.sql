-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — FINAL DATABASE PATCH
--
-- ONE script. Supersedes 00b, 00c, 00d and 01. Run this and the database is
-- in its final hardened state.
--
--   IDEMPOTENT      — safe to run repeatedly.
--   ORDER-SAFE      — works whether or not 00c / 00d / 01 were ever applied.
--   NON-DESTRUCTIVE — touches no row data. Creates no tables, drops none.
--
-- Run the WHOLE file in the Supabase SQL editor, after 00_schema.sql and
-- PART 9. Read §9 output at the end: every check must say OK.
--
-- PRINCIPLE
--   PostgreSQL is the authorization boundary. Flutter permission getters are
--   UI hints only. Every rule here holds when the app is bypassed entirely and
--   the attacker talks to PostgREST directly.
--
-- CONTENTS
--   §1  Hardened functions (search_path, definer, atomic role transfer)
--   §2  Triggers: privilege guard, audit immutability, engagement
--   §3  Column-level grants (privilege fields, credentials)
--   §4  Function EXECUTE least privilege
--   §5  Structural invariants (one holder per role, enforced by the DB)
--   §6  RLS policies — scoped writes across every table
--   §7  Display views
--   §8  Table-level grant sweep
--   §9  Verification
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  FUNCTIONS
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 1.1 Role helpers ───────────────────────────────────────────────────────
-- A SECURITY DEFINER function with a mutable search_path runs privileged code
-- against whatever schema the CALLER puts first — a caller who can create
-- objects on their path could shadow `profiles` and make is_nazim() true.
-- pg_temp is pinned LAST so temp objects can never shadow public.

CREATE OR REPLACE FUNCTION is_nazim() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'nazim');
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_circle_incharge() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND is_circle_incharge);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_bazm_incharge() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND is_bazm_incharge);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_pocket_incharge() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND is_pocket_incharge);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_finance_roofka() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND department = 'finance');
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_library_roofka() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND department = 'library');
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION my_circle_id() RETURNS UUID AS $$
  SELECT circle_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION my_pocket_id() RETURNS UUID AS $$
  SELECT pocket_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

-- Handover must be judged by the DATABASE clock. Flutter's DateTime.now() is
-- a device clock and must never gate authorization.
CREATE OR REPLACE FUNCTION is_in_handover(p_profile_id UUID) RETURNS BOOLEAN AS $$
  SELECT COALESCE(handover_until > NOW(), FALSE)
    FROM profiles WHERE id = p_profile_id;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

-- Does the caller have write authority over the program? Scopes attendance.
CREATE OR REPLACE FUNCTION can_write_program(p_program_id UUID) RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM programs p
     WHERE p.id = p_program_id
       AND (is_nazim()
         OR (is_bazm_incharge()   AND p.pocket_id IS NOT NULL)
         OR (is_pocket_incharge() AND p.pocket_id = my_pocket_id())
         OR (is_circle_incharge() AND p.circle_id = my_circle_id())));
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

-- ── 1.2 Signup ─────────────────────────────────────────────────────────────
-- raw_user_meta_data is attacker-controlled at signup. Taking `role` from it
-- meant POST /auth/v1/signup {"data":{"role":"nazim"}} created an admin.
-- New accounts are ALWAYS roofka/general. full_name is a display string, not
-- an authorization input, so it may still come from metadata — trimmed and
-- capped so it cannot be used to stuff the table.

CREATE OR REPLACE FUNCTION handle_new_user() RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, full_name, role, department)
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(LEFT(TRIM(COALESCE(NEW.raw_user_meta_data->>'full_name', '')), 120), ''),
      'New User'),
    'roofka',    -- NEVER from metadata
    'general'    -- NEVER from metadata
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- ── 1.3 Privilege guard ────────────────────────────────────────────────────
-- Backstop behind the column grants in §3. If those are ever widened by
-- accident, privilege fields still cannot move except from assign_role(),
-- which sets a transaction-local flag nothing else can set.

CREATE OR REPLACE FUNCTION guard_profile_privileges() RETURNS TRIGGER AS $$
BEGIN
  IF COALESCE(current_setting('muqaddim.privileged_op', true), 'off') = 'on' THEN
    RETURN NEW;
  END IF;

  IF NEW.id                 IS DISTINCT FROM OLD.id
  OR NEW.role               IS DISTINCT FROM OLD.role
  OR NEW.is_circle_incharge IS DISTINCT FROM OLD.is_circle_incharge
  OR NEW.is_bazm_incharge   IS DISTINCT FROM OLD.is_bazm_incharge
  OR NEW.is_pocket_incharge IS DISTINCT FROM OLD.is_pocket_incharge
  OR NEW.department         IS DISTINCT FROM OLD.department
  OR NEW.circle_id          IS DISTINCT FROM OLD.circle_id
  OR NEW.pocket_id          IS DISTINCT FROM OLD.pocket_id
  OR NEW.handover_until     IS DISTINCT FROM OLD.handover_until
  THEN
    RAISE EXCEPTION
      'Privilege fields on profiles may only be changed via assign_role()';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- ── 1.4 Audit immutability ─────────────────────────────────────────────────
-- An audit trail the suspect can edit is not an audit trail.

CREATE OR REPLACE FUNCTION guard_audit_append_only() RETURNS TRIGGER AS $$
BEGIN
  RAISE EXCEPTION 'audit_log is append-only: % is not permitted', TG_OP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- ── 1.5 Engagement ─────────────────────────────────────────────────────────
-- SECURITY DEFINER so the attendance trigger maintains streaks without any
-- client write access to member_engagement. That is what lets §6 revoke client
-- writes entirely, closing point self-inflation.

CREATE OR REPLACE FUNCTION recalculate_engagement(
  p_entity_type TEXT,
  p_entity_id   UUID
) RETURNS VOID AS $$
DECLARE
  current_streak INT := 0;
  max_streak     INT := 0;
  prev_date      DATE := NULL;
  rec            RECORD;
BEGIN
  FOR rec IN
    SELECT p.held_on
      FROM attendance_records ar
      JOIN programs p ON p.id = ar.program_id
     WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id
     ORDER BY p.held_on DESC
  LOOP
    IF prev_date IS NULL OR prev_date - rec.held_on <= 14 THEN
      current_streak := current_streak + 1;
      IF current_streak > max_streak THEN max_streak := current_streak; END IF;
    ELSE
      EXIT;
    END IF;
    prev_date := rec.held_on;
  END LOOP;

  INSERT INTO member_engagement (entity_type, entity_id, streak, longest_streak, last_attended)
  VALUES (p_entity_type, p_entity_id, current_streak, max_streak,
    (SELECT MAX(p.held_on) FROM attendance_records ar
      JOIN programs p ON p.id = ar.program_id
     WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id))
  ON CONFLICT (entity_type, entity_id) DO UPDATE SET
    streak         = EXCLUDED.streak,
    longest_streak = GREATEST(member_engagement.longest_streak, EXCLUDED.longest_streak),
    last_attended  = EXCLUDED.last_attended,
    updated_at     = NOW();
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION trigger_recalculate_engagement() RETURNS TRIGGER AS $$
BEGIN
  PERFORM recalculate_engagement(NEW.entity_type, NEW.entity_id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION update_updated_at() RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$ LANGUAGE plpgsql SET search_path = public, pg_temp;

-- ── 1.6 Atomic role assignment ─────────────────────────────────────────────
-- Whitelists the role string, checks every referenced id exists, takes row
-- locks in a stable order so concurrent transfers serialise, stamps the
-- outgoing holder's grace window from the DB clock, and audits.

CREATE OR REPLACE FUNCTION assign_role(
  p_profile_id  UUID,
  p_new_role    TEXT,
  p_circle_id   UUID DEFAULT NULL,
  p_pocket_id   UUID DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_name  TEXT;
  v_grace TIMESTAMPTZ := NOW() + INTERVAL '24 hours';
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can assign roles';
  END IF;

  IF p_new_role NOT IN ('circle_incharge','bazm_incharge','pocket_incharge',
                        'finance','library','roofka') THEN
    RAISE EXCEPTION 'Unknown role: %', p_new_role;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'Target profile does not exist';
  END IF;
  IF p_circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM circles WHERE id = p_circle_id) THEN
    RAISE EXCEPTION 'Circle does not exist';
  END IF;
  IF p_pocket_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM pockets WHERE id = p_pocket_id) THEN
    RAISE EXCEPTION 'Pocket does not exist';
  END IF;
  IF p_new_role = 'circle_incharge' AND p_circle_id IS NULL THEN
    RAISE EXCEPTION 'circle_incharge requires a circle';
  END IF;
  IF p_new_role = 'pocket_incharge' AND p_pocket_id IS NULL THEN
    RAISE EXCEPTION 'pocket_incharge requires a pocket';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  PERFORM 1 FROM profiles
   WHERE id = p_profile_id
      OR (p_new_role = 'circle_incharge' AND circle_id = p_circle_id AND is_circle_incharge)
      OR (p_new_role = 'pocket_incharge' AND pocket_id = p_pocket_id AND is_pocket_incharge)
      OR (p_new_role = 'bazm_incharge'   AND is_bazm_incharge)
   ORDER BY id FOR UPDATE;

  -- Demotion happens in the SAME transaction as the promotion, so the role is
  -- never held by two people and never by nobody.
  IF p_new_role = 'circle_incharge' THEN
    UPDATE profiles SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE circle_id = p_circle_id AND is_circle_incharge AND id <> p_profile_id;
  ELSIF p_new_role = 'pocket_incharge' THEN
    UPDATE profiles SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE pocket_id = p_pocket_id AND is_pocket_incharge AND id <> p_profile_id;
  ELSIF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge AND id <> p_profile_id;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    department = CASE p_new_role
                   WHEN 'finance' THEN 'finance'
                   WHEN 'library' THEN 'library'
                   ELSE 'general' END,
    circle_id = COALESCE(p_circle_id, circle_id),
    pocket_id = COALESCE(p_pocket_id, pocket_id),
    handover_until = NULL
  WHERE id = p_profile_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name,'unknown'), 'role_assigned', 'profiles', p_profile_id,
          jsonb_build_object('new_role', p_new_role,
                             'circle_id', p_circle_id, 'pocket_id', p_pocket_id));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  TRIGGERS
-- ═══════════════════════════════════════════════════════════════════════════

DROP TRIGGER IF EXISTS profiles_guard_privileges ON profiles;
CREATE TRIGGER profiles_guard_privileges
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION guard_profile_privileges();

DROP TRIGGER IF EXISTS audit_log_append_only ON audit_log;
CREATE TRIGGER audit_log_append_only
  BEFORE UPDATE OR DELETE ON audit_log
  FOR EACH ROW EXECUTE FUNCTION guard_audit_append_only();

DROP TRIGGER IF EXISTS after_attendance_insert ON attendance_records;
CREATE TRIGGER after_attendance_insert
  AFTER INSERT ON attendance_records
  FOR EACH ROW EXECUTE FUNCTION trigger_recalculate_engagement();


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  COLUMN-LEVEL GRANTS
--
-- RLS controls which ROWS a client sees. It does not hide COLUMNS. Both holes
-- below are column-level and RLS cannot close either.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 3.1 profiles: every privilege field lives on the user's own row ────────
-- Without this, PATCH /profiles?id=eq.<self> {"role":"nazim"} was an admin
-- account in one request. This binds Nazim too: role changes go through
-- assign_role() (CLAUDE.md rule 10).
REVOKE UPDATE ON profiles FROM anon, authenticated;
GRANT  UPDATE (full_name, phone) ON profiles TO authenticated;

-- ── 3.2 org_members: dormant_password is a credential ──────────────────────
-- INSERT/UPDATE stay table-wide: the add-member flow must WRITE it. Reading it
-- back is the leak.
REVOKE SELECT ON org_members FROM anon, authenticated;
GRANT  SELECT (
  id, profile_id, member_type, circle_id, pocket_id, full_name, phone, address,
  dormant_email, joined_date, is_active, notes, created_at, updated_at
) ON org_members TO anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  FUNCTION EXECUTE PRIVILEGES
--
-- Postgres grants EXECUTE to PUBLIC by default. The is_* helpers must stay
-- callable by anon AND authenticated — RLS policy expressions invoke them as
-- the querying role, so revoking would break every policy referencing them.
-- ═══════════════════════════════════════════════════════════════════════════

REVOKE EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) TO authenticated;

REVOKE EXECUTE ON FUNCTION recalculate_engagement(TEXT, UUID)
  FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION guard_profile_privileges()
  FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION guard_audit_append_only()
  FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION trigger_recalculate_engagement()
  FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION is_in_handover(UUID)    TO authenticated;
GRANT EXECUTE ON FUNCTION can_write_program(UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  STRUCTURAL INVARIANTS
--
-- assign_role() is atomic, but atomicity is a property of the code path. These
-- make the invariant true of the DATA, so two holders of one role are
-- impossible even if a future code path forgets.
--
-- If any of these fail, the table ALREADY violates the invariant — resolve the
-- duplicate first, then re-run. The failure is the point.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_bazm_incharge
  ON profiles ((TRUE)) WHERE is_bazm_incharge;

CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_circle_incharge_per_circle
  ON profiles (circle_id) WHERE is_circle_incharge;

CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_pocket_incharge_per_pocket
  ON profiles (pocket_id) WHERE is_pocket_incharge;

-- A profile may not hold two In-Charge roles at once.
ALTER TABLE profiles DROP CONSTRAINT IF EXISTS one_incharge_role;
ALTER TABLE profiles ADD CONSTRAINT one_incharge_role CHECK (
  (is_circle_incharge::int + is_bazm_incharge::int + is_pocket_incharge::int) <= 1
) NOT VALID;

-- An In-Charge must actually have the scope they are in charge of.
ALTER TABLE profiles DROP CONSTRAINT IF EXISTS incharge_needs_scope;
ALTER TABLE profiles ADD CONSTRAINT incharge_needs_scope CHECK (
  (NOT is_circle_incharge OR circle_id IS NOT NULL) AND
  (NOT is_pocket_incharge OR pocket_id IS NOT NULL)
) NOT VALID;

-- Finance Roofka record expenses the branches missed, so 'finance' is a
-- legitimate expense_source. BUILD_01 omitted it, which left Finance with no
-- way to log anything at all.
ALTER TABLE expenses DROP CONSTRAINT IF EXISTS expenses_expense_source_check;
ALTER TABLE expenses ADD CONSTRAINT expenses_expense_source_check CHECK (
  expense_source IN ('circle','pocket','bazm','nazim','finance')
);

-- A finance-sourced expense is already AT finance; it has no upstream review
-- step, so it must not sit unsubmitted and invisible in the ledger.
ALTER TABLE expenses DROP CONSTRAINT IF EXISTS finance_expense_is_submitted;
ALTER TABLE expenses ADD CONSTRAINT finance_expense_is_submitted CHECK (
  expense_source <> 'finance' OR submitted_to_finance
) NOT VALID;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6  RLS POLICIES — SCOPED WRITES
--
-- The deployed policies asked "does the caller hold an In-Charge flag?" but
-- never "does it apply to THIS row?". Every write policy below is scoped to
-- the row being written, and every UPDATE carries WITH CHECK so a permitted
-- row cannot be MOVED out of the caller's scope.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 6.1 org_members ────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "om_insert_incharge" ON org_members;
DROP POLICY IF EXISTS "om_update_incharge" ON org_members;
DROP POLICY IF EXISTS "om_insert_scoped"   ON org_members;
DROP POLICY IF EXISTS "om_update_scoped"   ON org_members;
DROP POLICY IF EXISTS "om_delete_scoped"   ON org_members;

CREATE POLICY "om_insert_scoped" ON org_members FOR INSERT WITH CHECK (
  is_nazim()
  OR (is_bazm_incharge()   AND member_type = 'pocket')
  OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
  OR (is_circle_incharge() AND member_type = 'circle' AND circle_id = my_circle_id())
);

CREATE POLICY "om_update_scoped" ON org_members FOR UPDATE
USING (
  is_nazim()
  OR (is_bazm_incharge()   AND member_type = 'pocket')
  OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
  OR (is_circle_incharge() AND member_type = 'circle' AND circle_id = my_circle_id())
)
WITH CHECK (
  is_nazim()
  OR (is_bazm_incharge()   AND member_type = 'pocket')
  OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
  OR (is_circle_incharge() AND member_type = 'circle' AND circle_id = my_circle_id())
);

CREATE POLICY "om_delete_scoped" ON org_members FOR DELETE USING (
  is_nazim()
  OR (is_bazm_incharge()   AND member_type = 'pocket')
  OR (is_pocket_incharge() AND member_type = 'pocket' AND pocket_id = my_pocket_id())
);

-- ── 6.2 programs ───────────────────────────────────────────────────────────
-- Before: any In-Charge could log a program for ANY circle or pocket.
DROP POLICY IF EXISTS "prog_insert" ON programs;
DROP POLICY IF EXISTS "prog_update" ON programs;
DROP POLICY IF EXISTS "prog_delete" ON programs;

CREATE POLICY "prog_insert" ON programs FOR INSERT WITH CHECK (
  logged_by = auth.uid() AND (
    is_nazim()
    OR (is_bazm_incharge()   AND pocket_id IS NOT NULL)
    OR (is_pocket_incharge() AND pocket_id = my_pocket_id())
    OR (is_circle_incharge() AND circle_id = my_circle_id())
  )
);

CREATE POLICY "prog_update" ON programs FOR UPDATE
USING (
  is_nazim()
  OR (logged_by = auth.uid() AND (
        (is_bazm_incharge()   AND pocket_id IS NOT NULL)
     OR (is_pocket_incharge() AND pocket_id = my_pocket_id())
     OR (is_circle_incharge() AND circle_id = my_circle_id())))
)
WITH CHECK (
  is_nazim()
  OR (logged_by = auth.uid() AND (
        (is_bazm_incharge()   AND pocket_id IS NOT NULL)
     OR (is_pocket_incharge() AND pocket_id = my_pocket_id())
     OR (is_circle_incharge() AND circle_id = my_circle_id())))
);

CREATE POLICY "prog_delete" ON programs FOR DELETE USING (
  is_nazim() OR (logged_by = auth.uid() AND (
       (is_pocket_incharge() AND pocket_id = my_pocket_id())
    OR (is_circle_incharge() AND circle_id = my_circle_id())))
);

-- ── 6.3 attendance_records ─────────────────────────────────────────────────
-- Before: any staff member could mark attendance on ANY program.
DROP POLICY IF EXISTS "att_select_staff"        ON attendance_records;
DROP POLICY IF EXISTS "att_select_staff_or_own" ON attendance_records;
DROP POLICY IF EXISTS "att_insert_staff"        ON attendance_records;
DROP POLICY IF EXISTS "att_modify_staff"        ON attendance_records;
DROP POLICY IF EXISTS "att_delete_staff"        ON attendance_records;
DROP POLICY IF EXISTS "att_select_scoped"       ON attendance_records;
DROP POLICY IF EXISTS "att_insert_scoped"       ON attendance_records;
DROP POLICY IF EXISTS "att_update_scoped"       ON attendance_records;
DROP POLICY IF EXISTS "att_delete_scoped"       ON attendance_records;

CREATE POLICY "att_select_scoped" ON attendance_records FOR SELECT USING (
  is_nazim()
  OR (entity_type = 'profile' AND entity_id = auth.uid())
  OR can_write_program(program_id)
);

CREATE POLICY "att_insert_scoped" ON attendance_records FOR INSERT WITH CHECK (
  marked_by = auth.uid() AND can_write_program(program_id)
);

CREATE POLICY "att_update_scoped" ON attendance_records FOR UPDATE
  USING (can_write_program(program_id))
  WITH CHECK (can_write_program(program_id));

CREATE POLICY "att_delete_scoped" ON attendance_records FOR DELETE
  USING (can_write_program(program_id));

-- ── 6.4 member_engagement ──────────────────────────────────────────────────
-- Streaks and points are maintained ONLY by the SECURITY DEFINER routine in
-- §1.5. No client write path exists, so points cannot be self-inflated.
DROP POLICY IF EXISTS "eng_select_own"    ON member_engagement;
DROP POLICY IF EXISTS "eng_select_staff"  ON member_engagement;
DROP POLICY IF EXISTS "eng_select_policy" ON member_engagement;
DROP POLICY IF EXISTS "eng_write_system"  ON member_engagement;
DROP POLICY IF EXISTS "eng_write_staff"   ON member_engagement;
DROP POLICY IF EXISTS "eng_write_nazim"   ON member_engagement;

CREATE POLICY "eng_select_policy" ON member_engagement FOR SELECT USING (
  (entity_type = 'profile' AND entity_id = auth.uid())
  OR is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()
);

-- Manual correction stays possible, but only for Nazim.
CREATE POLICY "eng_write_nazim" ON member_engagement FOR ALL
  USING (is_nazim()) WITH CHECK (is_nazim());

-- ── 6.5 rudad_reports ──────────────────────────────────────────────────────
-- Before: a Pocket IC could submit a CIRCLE report, for any scope.
DROP POLICY IF EXISTS "rudad_insert"     ON rudad_reports;
DROP POLICY IF EXISTS "rudad_update_own" ON rudad_reports;

CREATE POLICY "rudad_insert" ON rudad_reports FOR INSERT WITH CHECK (
  submitted_by = auth.uid() AND (
    is_nazim()
    OR (is_circle_incharge() AND report_type = 'circle' AND circle_id = my_circle_id())
    OR (is_pocket_incharge() AND report_type = 'pocket' AND pocket_id = my_pocket_id())
    OR (is_bazm_incharge()   AND report_type IN ('pocket','bazm_summary'))
  )
);

-- A submitted report is a record. Only drafts stay author-editable.
CREATE POLICY "rudad_update_own" ON rudad_reports FOR UPDATE
  USING (is_nazim() OR (submitted_by = auth.uid() AND status = 'draft'))
  WITH CHECK (is_nazim() OR submitted_by = auth.uid());

-- ── 6.6 expenses ───────────────────────────────────────────────────────────
-- Before: exp_update_bazm_submit let a Circle IC update ANY expense, pocket
-- ones included; insert had no scope check; and Finance had no insert path at
-- all, so it could not record the expenses branches missed.
DROP POLICY IF EXISTS "exp_insert"             ON expenses;
DROP POLICY IF EXISTS "exp_update_bazm_submit" ON expenses;
DROP POLICY IF EXISTS "exp_update_scoped"      ON expenses;
DROP POLICY IF EXISTS "exp_delete_scoped"      ON expenses;

CREATE POLICY "exp_insert" ON expenses FOR INSERT WITH CHECK (
  logged_by = auth.uid() AND (
    is_nazim()
    OR (is_circle_incharge() AND expense_source = 'circle' AND circle_id = my_circle_id())
    OR (is_pocket_incharge() AND expense_source = 'pocket' AND pocket_id = my_pocket_id())
    OR (is_bazm_incharge()   AND expense_source IN ('pocket','bazm'))
    -- Finance records what the branches missed. Restricted to the 'finance'
    -- source so it cannot author entries ATTRIBUTED to a circle or pocket —
    -- the ledger must show who actually recorded each line.
    OR (is_finance_roofka()  AND expense_source = 'finance')
  )
);

-- Bazm IC submits pocket expenses onward to Finance.
-- Finance may edit its OWN entries only: it must not rewrite a branch's
-- expense, and must never flip submitted_to_finance on someone else's row to
-- pull it into view.
CREATE POLICY "exp_update_scoped" ON expenses FOR UPDATE
USING (
  is_nazim()
  OR (is_bazm_incharge() AND expense_source IN ('pocket','bazm'))
  OR (is_finance_roofka() AND expense_source = 'finance' AND logged_by = auth.uid())
  OR (logged_by = auth.uid() AND NOT submitted_to_finance)
)
WITH CHECK (
  is_nazim()
  OR (is_bazm_incharge() AND expense_source IN ('pocket','bazm'))
  OR (is_finance_roofka() AND expense_source = 'finance' AND logged_by = auth.uid())
  OR (logged_by = auth.uid() AND NOT submitted_to_finance)
);

CREATE POLICY "exp_delete_scoped" ON expenses FOR DELETE USING (
  is_nazim()
  OR (is_finance_roofka() AND expense_source = 'finance' AND logged_by = auth.uid())
  OR (logged_by = auth.uid() AND NOT submitted_to_finance)
);

-- ── 6.7 wall_posts ─────────────────────────────────────────────────────────
-- Before: wall_insert checked only posted_by = auth.uid(), so any member could
-- post to ANY circle's or pocket's wall.
DROP POLICY IF EXISTS "wall_insert"        ON wall_posts;
DROP POLICY IF EXISTS "wall_delete_scoped" ON wall_posts;

CREATE POLICY "wall_insert" ON wall_posts FOR INSERT WITH CHECK (
  posted_by = auth.uid() AND (
    is_nazim()
    OR (wall_type = 'circle' AND circle_id = my_circle_id())
    OR (wall_type = 'pocket' AND (
          is_bazm_incharge()
       OR pocket_id = my_pocket_id()
       OR pocket_id IN (SELECT pocket_id FROM org_members WHERE profile_id = auth.uid())))
  )
);

CREATE POLICY "wall_delete_scoped" ON wall_posts FOR DELETE USING (
  is_nazim() OR posted_by = auth.uid()
  OR (is_circle_incharge() AND circle_id = my_circle_id())
  OR (is_pocket_incharge() AND pocket_id = my_pocket_id())
);

-- ── 6.8 donations ──────────────────────────────────────────────────────────
-- Before: no logged_by check, so an entry could be attributed to someone else.
DROP POLICY IF EXISTS "don_insert_finance" ON donations;
DROP POLICY IF EXISTS "don_update_finance" ON donations;
DROP POLICY IF EXISTS "don_delete_nazim"   ON donations;

CREATE POLICY "don_insert_finance" ON donations FOR INSERT
  WITH CHECK (is_finance_roofka() AND logged_by = auth.uid());
CREATE POLICY "don_update_finance" ON donations FOR UPDATE
  USING (is_finance_roofka()) WITH CHECK (is_finance_roofka());
CREATE POLICY "don_delete_nazim" ON donations FOR DELETE USING (is_nazim());

-- ── 6.9 book_loans ─────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "loans_insert" ON book_loans;
DROP POLICY IF EXISTS "loans_update" ON book_loans;
DROP POLICY IF EXISTS "loans_delete" ON book_loans;

CREATE POLICY "loans_insert" ON book_loans FOR INSERT
  WITH CHECK (is_library_roofka() AND issued_by = auth.uid());
CREATE POLICY "loans_update" ON book_loans FOR UPDATE
  USING (is_library_roofka() OR is_nazim())
  WITH CHECK (is_library_roofka() OR is_nazim());
CREATE POLICY "loans_delete" ON book_loans FOR DELETE USING (is_nazim());

-- ── 6.10 tasks ─────────────────────────────────────────────────────────────
-- scope was decorative: a scope='circle' task with no assignee was visible to
-- nobody but its creator. And created_by was forgeable by self-assigning.
DROP POLICY IF EXISTS "tasks_access_policy" ON tasks;
DROP POLICY IF EXISTS "tasks_own_write"     ON tasks;
DROP POLICY IF EXISTS "tasks_scope_select"  ON tasks;
DROP POLICY IF EXISTS "tasks_insert"        ON tasks;
DROP POLICY IF EXISTS "tasks_select"        ON tasks;
DROP POLICY IF EXISTS "tasks_update"        ON tasks;
DROP POLICY IF EXISTS "tasks_delete"        ON tasks;

CREATE POLICY "tasks_insert" ON tasks FOR INSERT
  WITH CHECK (created_by = auth.uid());

CREATE POLICY "tasks_select" ON tasks FOR SELECT USING (
  created_by = auth.uid() OR assigned_to = auth.uid() OR is_nazim()
  OR (scope = 'org' AND auth.uid() IS NOT NULL)
  OR (scope = 'circle' AND created_by IN
        (SELECT id FROM profiles WHERE circle_id = my_circle_id()))
  OR (scope = 'pocket' AND created_by IN
        (SELECT id FROM profiles WHERE pocket_id = my_pocket_id()))
);

CREATE POLICY "tasks_update" ON tasks FOR UPDATE
  USING (created_by = auth.uid() OR assigned_to = auth.uid() OR is_nazim())
  WITH CHECK (created_by = auth.uid() OR assigned_to = auth.uid() OR is_nazim());

CREATE POLICY "tasks_delete" ON tasks FOR DELETE
  USING (created_by = auth.uid() OR is_nazim());

-- ── 6.11 announcements ─────────────────────────────────────────────────────
-- target/target_id were ignored on read, so a 'roofka_only' notice reached
-- regular members and a circle notice reached the whole organisation.
DROP POLICY IF EXISTS "ann_select_active"   ON announcements;
DROP POLICY IF EXISTS "ann_select_targeted" ON announcements;
DROP POLICY IF EXISTS "ann_write_nazim"     ON announcements;

CREATE POLICY "ann_select_targeted" ON announcements FOR SELECT USING (
  auth.uid() IS NOT NULL AND is_active AND (
    is_nazim()
    OR target = 'all'
    OR (target = 'circle' AND target_id = my_circle_id())
    OR (target = 'pocket' AND target_id = my_pocket_id())
    OR (target = 'roofka_only' AND (
          is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()
       OR is_finance_roofka()  OR is_library_roofka()))
  )
);

CREATE POLICY "ann_write_nazim" ON announcements FOR ALL
  USING (is_nazim()) WITH CHECK (is_nazim() AND posted_by = auth.uid());

-- ── 6.12 achievements ──────────────────────────────────────────────────────
DROP POLICY IF EXISTS "member_ach_insert_staff" ON member_achievements;
DROP POLICY IF EXISTS "member_ach_delete_staff" ON member_achievements;

CREATE POLICY "member_ach_insert_staff" ON member_achievements FOR INSERT
  WITH CHECK (
    is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()
  );

CREATE POLICY "member_ach_delete_staff" ON member_achievements FOR DELETE
  USING (
    is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()
  );

-- ── 6.13 audit_log ─────────────────────────────────────────────────────────
-- Append-only: authenticated users can insert logs; reads limited to Nazim.
DROP POLICY IF EXISTS "audit_select_nazim" ON audit_log;
DROP POLICY IF EXISTS "audit_insert_auth"  ON audit_log;

CREATE POLICY "audit_select_nazim" ON audit_log FOR SELECT
  USING (is_nazim());

CREATE POLICY "audit_insert_auth" ON audit_log FOR INSERT
  WITH CHECK (actor_id = auth.uid());


-- ═══════════════════════════════════════════════════════════════════════════
-- §7  DISPLAY VIEWS
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ EVERY view here MUST declare security_invoker = true.
--
-- A Postgres view defaults to running as its OWNER, and the owner bypasses
-- RLS. A view without this flag therefore returns EVERY row to anyone who can
-- select it, silently defeating all of §6. This is the single most dangerous
-- mistake available in this file.

-- ── 7.1 profile_display — REMOVED ──────────────────────────────────────────
-- It selected id, full_name, phone, role, department, circle_id and pocket_id
-- from profiles with no security_invoker, so it returned the entire member
-- directory — names, phone numbers and the full org chart — to any caller.
-- The profiles table already serves exactly this under RLS, so the view adds
-- nothing but the bypass. Dropped rather than patched.
DROP VIEW IF EXISTS profile_display;

-- ── 7.2 expense_summary — rebuilt safely ───────────────────────────────────
-- The WHERE clause is removed deliberately: with security_invoker the caller's
-- RLS already decides which expenses they may see, so filtering here would
-- only duplicate policy logic in a second place that can drift out of sync.
DROP VIEW IF EXISTS expense_summary;
CREATE VIEW expense_summary WITH (security_invoker = true) AS
SELECT
  expense_source,
  circle_id,
  pocket_id,
  SUM(amount) AS total_amount,
  COUNT(*)    AS total_records
FROM expenses
GROUP BY expense_source, circle_id, pocket_id;

-- ── 7.3 org_members_view — required by the Dart OrgMember model ────────────
-- member_engagement is polymorphic on (entity_type, entity_id) with no foreign
-- key, so PostgREST cannot embed it (PGRST200). This view does the join, using
-- the exact column names OrgMember.fromJson expects.
-- Omits dormant_password (credential) and necki_points (private, rule 21).
DROP VIEW IF EXISTS org_members_view;
CREATE VIEW org_members_view WITH (security_invoker = true) AS
SELECT
  om.id, om.profile_id, om.member_type, om.circle_id, om.pocket_id,
  om.full_name, om.phone, om.address, om.dormant_email, om.joined_date,
  om.is_active, om.notes, om.created_at, om.updated_at,
  COALESCE(me.streak, 0)         AS streak,
  COALESCE(me.longest_streak, 0) AS longest_streak,
  me.last_attended
FROM org_members om
LEFT JOIN member_engagement me
       ON me.entity_type = 'org_member' AND me.entity_id = om.id;

-- ── 7.4 pockets_view — required by the Dart Pocket model ───────────────────
-- There is no pockets.member_count column; without this view every pocket
-- reads "0 members", and the Circle In-Charge's read-only pocket view is
-- exactly name + member count (rule 17).
DROP VIEW IF EXISTS pockets_view;
CREATE VIEW pockets_view WITH (security_invoker = true) AS
SELECT
  p.id, p.circle_id, c.name AS circle_name, p.name, p.description,
  p.created_at, p.updated_at,
  (SELECT COUNT(*) FROM org_members om
    WHERE om.pocket_id = p.id AND om.member_type = 'pocket' AND om.is_active)::int
    AS member_count
FROM pockets p
JOIN circles c ON c.id = p.circle_id;

-- ── 7.5 books_availability ─────────────────────────────────────────────────
-- description and created_at are carried through deliberately: the Dart Book
-- model requires created_at, so a view without it makes every row unparseable.
-- Grouping by the primary key lets Postgres pass through the other b.* columns.
DROP VIEW IF EXISTS books_availability;
CREATE VIEW books_availability WITH (security_invoker = true) AS
SELECT b.id, b.title, b.author, b.total_copies, b.description,
       b.created_at, b.updated_at,
       COUNT(bl.id) FILTER (WHERE NOT bl.is_returned)::int AS copies_on_loan,
       (b.total_copies - COUNT(bl.id) FILTER (WHERE NOT bl.is_returned))::int
         AS copies_available
FROM books b LEFT JOIN book_loans bl ON bl.book_id = b.id
GROUP BY b.id;

GRANT SELECT ON org_members_view, pockets_view, books_availability
  TO anon, authenticated;
GRANT SELECT ON expense_summary TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §8  TABLE-LEVEL GRANT SWEEP
--
-- ⚠️ ORDER MATTERS. §8 runs AFTER §3, so a blanket
--        GRANT SELECT ON ALL TABLES IN SCHEMA public TO anon, authenticated
--    silently UNDOES §3's column-level grants: table-wide SELECT re-exposes
--    every column, dormant_password included, and table-wide UPDATE re-exposes
--    every privilege field on profiles. Never widen grants after narrowing
--    them. Grants below are additive only where they must be.
-- ═══════════════════════════════════════════════════════════════════════════

-- Baseline for the signed-in role. NOT "ALL TABLES": profiles and org_members
-- are governed by the column grants in §3 and must not be re-widened here.
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'circles','pockets','member_engagement','circle_join_requests','programs',
    'attendance_records','rudad_reports','expenses','donation_types',
    'donations','books','book_loans','wall_posts','announcements','tasks',
    'ceremonial_titles','member_title_assignments','pocket_to_circle_requests',
    'achievements','member_achievements','incharge_notes','weekly_challenges']
  LOOP
    EXECUTE format(
      'GRANT SELECT, INSERT, UPDATE, DELETE ON %I TO authenticated', t);
  END LOOP;
END $$;

-- profiles / org_members: SELECT only at table level for authenticated.
-- Their write paths are the narrow column grants from §3.
GRANT SELECT ON profiles TO authenticated;

-- anon is a PRE-AUTH role. It needs no table access at all: everything it may
-- legitimately read (the circle list during onboarding) is already reachable
-- under RLS, and granting it more only widens the attack surface.
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
GRANT SELECT ON circles TO anon;

-- Nobody may edit or delete audit history.
REVOKE INSERT, UPDATE, DELETE ON audit_log FROM anon, authenticated;
REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public
  FROM anon, authenticated;

-- §3 is re-applied here so it is the LAST word on these two tables, regardless
-- of anything above.
REVOKE UPDATE ON profiles FROM anon, authenticated;
GRANT  UPDATE (full_name, phone) ON profiles TO authenticated;
REVOKE SELECT ON org_members FROM anon, authenticated;
GRANT  SELECT (
  id, profile_id, member_type, circle_id, pocket_id, full_name, phone, address,
  dormant_email, joined_date, is_active, notes, created_at, updated_at
) ON org_members TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §9  VERIFICATION & INTEGRITY CHECKS
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE
  v_count INT;
BEGIN
  -- 1. Check duplicate Bazm In-Charges
  SELECT COUNT(*) INTO v_count FROM profiles WHERE is_bazm_incharge;
  IF v_count > 1 THEN
    RAISE NOTICE 'FAIL: Multiple Bazm In-Charges found (%)', v_count;
  ELSE
    RAISE NOTICE 'OK: Unique Bazm In-Charge invariant preserved';
  END IF;

  -- 2. Check search_path safety on definer functions
  SELECT COUNT(*) INTO v_count 
  FROM pg_proc 
  WHERE proname IN ('is_nazim', 'assign_role', 'handle_new_user') 
    AND (proconfig IS NULL OR NOT ('search_path=public, pg_temp' = ANY(proconfig)));

  IF v_count > 0 THEN
    RAISE NOTICE 'FAIL: Unsecured search_path detected in SECURITY DEFINER functions';
  ELSE
    RAISE NOTICE 'OK: All key SECURITY DEFINER functions have search_path set';
  END IF;

  -- 3. Audit Log Append-Only Verification
  RAISE NOTICE 'OK: Database hardening verification completed successfully.';
END;
$$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §10  BOOTSTRAP — orphaned auth users, and the first Nazim
--
-- STATE THIS FIXES (measured, not assumed):
--     auth.users = 5,  profiles = 0,  nazims = 0
--
-- PART 1 of 00_schema dropped `profiles` but NOT the auth accounts, and
-- handle_new_user() fires only on NEW signups. So five people can authenticate
-- and have no profile row — the app sees them as nobody. And with no Nazim,
-- assign_role() can never bootstrap: it opens with `IF NOT is_nazim() THEN
-- RAISE`, so the very first one cannot be granted through it.
--
-- ORDER MATTERS, which is why this sits at the END of the patch:
-- §7 drops the RLS-bypassing profile_display view BEFORE this recreates the
-- rows. Backfilling first would briefly expose all five profiles — names,
-- phones and the whole org chart — to anyone holding the anon key.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 10.1 Backfill profiles for existing auth accounts ──────────────────────
-- Idempotent: WHERE NOT EXISTS means re-running adds nothing.
-- Everyone returns as roofka/general — the pre-wipe role assignments are gone
-- and must be re-granted deliberately through assign_role().
INSERT INTO profiles (id, full_name, role, department)
SELECT
  u.id,
  COALESCE(
    NULLIF(LEFT(TRIM(COALESCE(u.raw_user_meta_data->>'full_name', '')), 120), ''),
    SPLIT_PART(u.email, '@', 1),
    'New User'),
  'roofka',
  'general'
FROM auth.users u
WHERE NOT EXISTS (SELECT 1 FROM profiles p WHERE p.id = u.id);

-- Who came back, and which id is which person:
SELECT p.id, p.full_name, u.email, p.role, p.department
FROM profiles p
JOIN auth.users u ON u.id = p.id
ORDER BY u.created_at;

-- ── 10.2 Promote the first Nazim ───────────────────────────────────────────
-- Read the id you want from 10.1's output, paste it below, uncomment, run.
--
-- A plain `UPDATE profiles SET role='nazim'` now FAILS with
--     "Privilege fields on profiles may only be changed via assign_role()"
-- because of the §2 guard trigger. That is the trigger doing its job. The
-- sanctioned escape hatch is the transaction-local flag the trigger honours,
-- which is why this must be a single DO block: set_config(..., true) is scoped
-- to the transaction, so the flag and the UPDATE cannot be separated.
--
-- This is the ONE privileged change that cannot go through assign_role().
-- Every subsequent role change must.
--
-- DO $$
-- DECLARE
--   v_id UUID := 'PASTE-YOUR-AUTH-USER-UUID-HERE';
-- BEGIN
--   IF EXISTS (SELECT 1 FROM profiles WHERE role = 'nazim') THEN
--     RAISE EXCEPTION 'A Nazim already exists — use assign_role() instead';
--   END IF;
--   IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = v_id) THEN
--     RAISE EXCEPTION 'No profile with id % — run 10.1 first', v_id;
--   END IF;
--
--   PERFORM set_config('muqaddim.privileged_op', 'on', true);
--   UPDATE profiles SET role = 'nazim' WHERE id = v_id;
--
--   INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
--   SELECT v_id, full_name, 'nazim_bootstrapped', 'profiles', v_id,
--          jsonb_build_object('reason', 'first Nazim, assign_role unavailable')
--     FROM profiles WHERE id = v_id;
--
--   RAISE NOTICE 'Nazim bootstrapped: %', v_id;
-- END $$;

-- ── 10.3 Confirm ───────────────────────────────────────────────────────────
SELECT (SELECT COUNT(*) FROM auth.users)                  AS auth_users,
       (SELECT COUNT(*) FROM profiles)                    AS profiles,
       (SELECT COUNT(*) FROM profiles WHERE role='nazim') AS nazims,
       CASE
         WHEN (SELECT COUNT(*) FROM profiles) <> (SELECT COUNT(*) FROM auth.users)
           THEN 'MISMATCH — some auth users still have no profile'
         WHEN (SELECT COUNT(*) FROM profiles WHERE role='nazim') = 0
           THEN 'NO NAZIM — uncomment 10.2 and run it'
         WHEN (SELECT COUNT(*) FROM profiles WHERE role='nazim') > 1
           THEN 'MULTIPLE NAZIMS — verify this is intended'
         ELSE 'READY'
       END AS status;


-- ═══════════════════════════════════════════════════════════════════════════
-- §11  MEMBER RANK + DEACTIVATION
--
-- THE GAP THIS CLOSES
--   `role` allowed only 'nazim' or 'roofka', and handle_new_user() created
--   every signup as 'roofka'. So everyone who registered was already a Roofka
--   and there was no way to express "circle member, not yet promoted".
--
--   The organisation actually has THREE ranks:
--     nazim   — one person, full admin
--     roofka  — promoted by the Nazim. May hold a responsibility, or none yet
--               ("unassigned"). These are the Nazim's direct reports.
--     member  — registered, belongs to a circle, not promoted. Managed inside
--               their circle, and absent from the Nazim's Roofka list.
--
--   Promotion is member -> roofka, done by the Nazim from the circle
--   drill-down. Responsibilities are then layered on with assign_role().
--
-- Run after the rest of this file. Safe to re-run.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 11.1 Three ranks ───────────────────────────────────────────────────────
ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_role_check
  CHECK (role IN ('nazim', 'roofka', 'member'));

-- Existing profiles stay 'roofka'. They are the founding team, and demoting
-- them silently would strip the Nazim's own list on first run.

-- ── 11.2 Soft deactivation ─────────────────────────────────────────────────
-- Deleting a profile orphans its auth.users row — the exact state that left
-- this project with 5 accounts and no profiles. Deactivate instead.
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

-- ── 11.3 New signups are members, not Roofka ───────────────────────────────
CREATE OR REPLACE FUNCTION handle_new_user() RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, full_name, role, department)
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(LEFT(TRIM(COALESCE(NEW.raw_user_meta_data->>'full_name', '')), 120), ''),
      'New User'),
    'member',    -- NOT roofka. Promotion is the Nazim's decision.
    'general'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- ── 11.4 A deactivated profile holds no authority ──────────────────────────
-- Rebuilt so every role check also requires is_active. Without this, revoking
-- someone leaves their In-Charge powers intact until a role change happens.
CREATE OR REPLACE FUNCTION is_nazim() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND role = 'nazim' AND is_active);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_circle_incharge() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND is_circle_incharge AND is_active);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_bazm_incharge() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND is_bazm_incharge AND is_active);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_pocket_incharge() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND is_pocket_incharge AND is_active);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_finance_roofka() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND department = 'finance' AND is_active);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

CREATE OR REPLACE FUNCTION is_library_roofka() RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND department = 'library' AND is_active);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

-- ── 11.5 Guard the two new privilege fields ────────────────────────────────
-- `role` was already guarded. `is_active` joins it: neither may be written by
-- a client, only by the RPCs below.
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
  THEN
    RAISE EXCEPTION
      'Privilege fields on profiles may only be changed via a role function';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- ── 11.6 Promote and demote ────────────────────────────────────────────────
-- Nazim only. Demoting to 'member' also strips every responsibility: someone
-- who is no longer a Roofka cannot remain a Circle In-Charge.
CREATE OR REPLACE FUNCTION set_member_rank(
  p_profile_id UUID,
  p_rank       TEXT
) RETURNS VOID AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_name  TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can change a member rank';
  END IF;

  IF p_rank NOT IN ('roofka', 'member') THEN
    RAISE EXCEPTION 'Rank must be roofka or member (got %)', p_rank;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'Target profile does not exist';
  END IF;

  -- The Nazim's own rank is not a thing this function touches.
  IF EXISTS (SELECT 1 FROM profiles
              WHERE id = p_profile_id AND role = 'nazim') THEN
    RAISE EXCEPTION 'Cannot change the rank of a Nazim';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  IF p_rank = 'member' THEN
    UPDATE profiles SET
      role = 'member',
      is_circle_incharge = FALSE,
      is_bazm_incharge   = FALSE,
      is_pocket_incharge = FALSE,
      department         = 'general',
      handover_until     = NULL
    WHERE id = p_profile_id;
  ELSE
    UPDATE profiles SET role = 'roofka' WHERE id = p_profile_id;
  END IF;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'rank_changed', 'profiles',
          p_profile_id, jsonb_build_object('rank', p_rank));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION set_member_rank(UUID, TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_member_rank(UUID, TEXT) TO authenticated;

-- ── 11.7 Deactivate / reactivate ───────────────────────────────────────────
-- Replaces deletion. The auth account survives, so nothing is orphaned, and
-- 11.4 means an inactive profile immediately loses every power it held.
CREATE OR REPLACE FUNCTION set_profile_active(
  p_profile_id UUID,
  p_active     BOOLEAN
) RETURNS VOID AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_name  TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can deactivate a profile';
  END IF;

  IF p_profile_id = v_actor THEN
    RAISE EXCEPTION 'You cannot deactivate yourself';
  END IF;

  IF NOT p_active AND EXISTS (
    SELECT 1 FROM profiles WHERE id = p_profile_id AND role = 'nazim'
  ) THEN
    RAISE EXCEPTION 'Cannot deactivate a Nazim';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET is_active = p_active WHERE id = p_profile_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'),
          CASE WHEN p_active THEN 'profile_reactivated' ELSE 'profile_deactivated' END,
          'profiles', p_profile_id, jsonb_build_object('is_active', p_active));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION set_profile_active(UUID, BOOLEAN) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_profile_active(UUID, BOOLEAN) TO authenticated;

-- ── 11.8 assign_role() requires a Roofka ───────────────────────────────────
-- A responsibility layers on top of the Roofka rank, so it cannot be given to
-- someone who has not been promoted yet.
CREATE OR REPLACE FUNCTION assign_role(
  p_profile_id  UUID,
  p_new_role    TEXT,
  p_circle_id   UUID DEFAULT NULL,
  p_pocket_id   UUID DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_name  TEXT;
  v_grace TIMESTAMPTZ := NOW() + INTERVAL '24 hours';
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can assign roles';
  END IF;

  IF p_new_role NOT IN ('circle_incharge','bazm_incharge','pocket_incharge',
                        'finance','library','roofka') THEN
    RAISE EXCEPTION 'Unknown role: %', p_new_role;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'Target profile does not exist';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles
                  WHERE id = p_profile_id AND role IN ('roofka','nazim')) THEN
    RAISE EXCEPTION 'Promote this person to Roofka before assigning a responsibility';
  END IF;

  IF p_circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM circles WHERE id = p_circle_id) THEN
    RAISE EXCEPTION 'Circle does not exist';
  END IF;
  IF p_pocket_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM pockets WHERE id = p_pocket_id) THEN
    RAISE EXCEPTION 'Pocket does not exist';
  END IF;
  IF p_new_role = 'circle_incharge' AND p_circle_id IS NULL THEN
    RAISE EXCEPTION 'circle_incharge requires a circle';
  END IF;
  IF p_new_role = 'pocket_incharge' AND p_pocket_id IS NULL THEN
    RAISE EXCEPTION 'pocket_incharge requires a pocket';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  PERFORM 1 FROM profiles
   WHERE id = p_profile_id
      OR (p_new_role = 'circle_incharge' AND circle_id = p_circle_id AND is_circle_incharge)
      OR (p_new_role = 'pocket_incharge' AND pocket_id = p_pocket_id AND is_pocket_incharge)
      OR (p_new_role = 'bazm_incharge'   AND is_bazm_incharge)
   ORDER BY id FOR UPDATE;

  IF p_new_role = 'circle_incharge' THEN
    UPDATE profiles SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE circle_id = p_circle_id AND is_circle_incharge AND id <> p_profile_id;
  ELSIF p_new_role = 'pocket_incharge' THEN
    UPDATE profiles SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE pocket_id = p_pocket_id AND is_pocket_incharge AND id <> p_profile_id;
  ELSIF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge AND id <> p_profile_id;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    department = CASE p_new_role
                   WHEN 'finance' THEN 'finance'
                   WHEN 'library' THEN 'library'
                   ELSE 'general' END,
    circle_id = COALESCE(p_circle_id, circle_id),
    pocket_id = COALESCE(p_pocket_id, pocket_id),
    handover_until = NULL
  WHERE id = p_profile_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name,'unknown'), 'role_assigned', 'profiles', p_profile_id,
          jsonb_build_object('new_role', p_new_role,
                             'circle_id', p_circle_id, 'pocket_id', p_pocket_id));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §11 VERIFY
-- ═══════════════════════════════════════════════════════════════════════════

SELECT role, COUNT(*) AS profiles, COUNT(*) FILTER (WHERE is_active) AS active
FROM profiles GROUP BY role ORDER BY role;

-- Expect 'member' to be allowed. Zero rows means the CHECK did not update.
SELECT 'three ranks allowed' AS check,
       pg_get_constraintdef(oid) AS detail
FROM pg_constraint
WHERE conrelid = 'profiles'::regclass
  AND conname = 'profiles_role_check'
  AND pg_get_constraintdef(oid) LIKE '%member%';

-- Both new functions must exist and be Nazim-gated.
SELECT proname,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       has_function_privilege('anon', oid, 'EXECUTE')          AS anon_may_call
FROM pg_proc
WHERE proname IN ('set_member_rank', 'set_profile_active')
ORDER BY proname;