-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — BUILD_08 GAP PATCH
--
-- Run AFTER 99_final_patch.sql. IDEMPOTENT. Creates no tables, drops none,
-- touches no row data.
--
-- ⚠️ ORDER, AGAIN. 99's §8 grant sweep hands `authenticated` UPDATE and DELETE
--    on every table it lists, pocket_to_circle_requests included. §3 below
--    revokes those. Re-running 99 AFTER this file silently puts them back and
--    reopens the status-flip path — so if you ever replay 99, replay this file
--    straight after it. The §4 check at the bottom catches it if you forget.
--
-- Closes the three things BUILD_08 specifies that the database could not
-- support:
--
--   §1  ceremonial_titles and member_title_assignments had RLS ENABLED and
--       ZERO policies. In PostgreSQL that is DENY ALL, silently, for everyone
--       including Nazim — so "assign ceremonial titles" was unreachable.
--       99_final_patch closed four of the six deny-all tables listed in
--       00_schema PART 9 and left these two.
--
--   §2  A pocket → circle promotion could not be ACCEPTED by anybody. Accept
--       is two writes (flip the member, close the request) that must land
--       together, and `om_update_scoped` bars a Circle In-Charge from a row
--       that is still member_type='pocket' — its USING clause requires
--       member_type='circle' AND circle_id=my_circle_id(). So the Circle IC
--       could never write the very row they are accepting. A SECURITY DEFINER
--       RPC is the only correct home for it: one transaction, one gate.
--
--   §3  ptc_select and ptc_update were unscoped — EVERY Circle In-Charge saw
--       and could decide EVERY other circle's promotion requests.
--
-- PRINCIPLE (unchanged from 99): PostgreSQL is the authorization boundary.
-- Every rule here holds when the app is bypassed and PostgREST is called
-- directly.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  CEREMONIAL TITLES — the two deny-all tables
-- ═══════════════════════════════════════════════════════════════════════════

-- Who may pin a title on whom.
--
-- CLAUDE.md: "Circle IC and Bazm IC can assign ceremonial titles to their own
-- members." Own means own — Bazm authority is pocket members, Circle IC is
-- their own circle's members. Nazim is unbounded.
--
-- Titles are DISPLAY ONLY and grant no authority (see the Dart model), so this
-- is not a privilege path — but an unscoped write would still let one
-- In-Charge relabel another's people, which is the bug this prevents.
--
-- entity_type 'profile' is deliberately Nazim-only: a profile is not scoped to
-- a pocket or circle in a way an In-Charge owns.
CREATE OR REPLACE FUNCTION may_title_entity(p_entity_type TEXT, p_entity_id UUID)
RETURNS BOOLEAN AS $$
  SELECT CASE
    WHEN is_nazim() THEN TRUE
    WHEN p_entity_type <> 'org_member' THEN FALSE
    WHEN is_bazm_incharge() THEN EXISTS (
      SELECT 1 FROM org_members m
       WHERE m.id = p_entity_id AND m.member_type = 'pocket')
    WHEN is_circle_incharge() THEN EXISTS (
      SELECT 1 FROM org_members m
       WHERE m.id = p_entity_id
         AND m.member_type = 'circle'
         AND m.circle_id = my_circle_id())
    ELSE FALSE
  END;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION may_title_entity(TEXT, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION may_title_entity(TEXT, UUID) TO authenticated;

-- The title vocabulary is readable by everyone signed in — a title is a label
-- shown next to a name, so hiding the list serves nothing. Only Nazim edits it.
DROP POLICY IF EXISTS "titles_select" ON ceremonial_titles;
DROP POLICY IF EXISTS "titles_write"  ON ceremonial_titles;

CREATE POLICY "titles_select" ON ceremonial_titles FOR SELECT
  USING (auth.uid() IS NOT NULL);
CREATE POLICY "titles_write"  ON ceremonial_titles FOR ALL
  USING (is_nazim()) WITH CHECK (is_nazim());

-- Assignments: readable by anyone signed in (they are public labels), writable
-- only by someone with authority over that specific member.
--
-- `assigned_by = auth.uid()` in WITH CHECK stops the attribution being forged —
-- without it an In-Charge could write a row crediting the Nazim.
DROP POLICY IF EXISTS "mta_select" ON member_title_assignments;
DROP POLICY IF EXISTS "mta_write"  ON member_title_assignments;

CREATE POLICY "mta_select" ON member_title_assignments FOR SELECT
  USING (auth.uid() IS NOT NULL);
CREATE POLICY "mta_write"  ON member_title_assignments FOR ALL
  USING (may_title_entity(entity_type, entity_id))
  WITH CHECK (assigned_by = auth.uid()
              AND may_title_entity(entity_type, entity_id));


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  POCKET → CIRCLE PROMOTION — the decision path
-- ═══════════════════════════════════════════════════════════════════════════

-- Accept a promotion request.
--
-- SECURITY DEFINER on purpose. The member row being moved is still
-- member_type='pocket', which `om_update_scoped` puts out of the accepting
-- Circle In-Charge's reach — correctly, since they have no authority over
-- pockets (rule 17). Authority to move this ONE member comes from the request
-- itself, and that is exactly what the gate below checks. Nothing else opens.
--
-- `one_assignment` on org_members forbids a row holding both a circle_id and a
-- pocket_id, so the flip must be a single UPDATE, not two.
--
-- FOR UPDATE serialises two people racing on the same request; re-reading the
-- status inside that lock is what makes a double-accept impossible.
CREATE OR REPLACE FUNCTION accept_pocket_to_circle(p_request_id UUID)
RETURNS VOID AS $$
DECLARE r pocket_to_circle_requests%ROWTYPE;
BEGIN
  SELECT * INTO r FROM pocket_to_circle_requests
   WHERE id = p_request_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such promotion request';
  END IF;

  IF NOT (is_nazim()
          OR (is_circle_incharge() AND r.to_circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only the receiving Circle In-Charge may decide this request';
  END IF;

  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'This request was already %', r.status;
  END IF;

  UPDATE org_members
     SET member_type = 'circle',
         circle_id   = r.to_circle_id,
         pocket_id   = NULL
   WHERE id = r.org_member_id;

  UPDATE pocket_to_circle_requests
     SET status = 'accepted', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Reject. Same gate, no member write — they stay in their pocket.
CREATE OR REPLACE FUNCTION reject_pocket_to_circle(p_request_id UUID)
RETURNS VOID AS $$
DECLARE r pocket_to_circle_requests%ROWTYPE;
BEGIN
  SELECT * INTO r FROM pocket_to_circle_requests
   WHERE id = p_request_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such promotion request';
  END IF;

  IF NOT (is_nazim()
          OR (is_circle_incharge() AND r.to_circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only the receiving Circle In-Charge may decide this request';
  END IF;

  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'This request was already %', r.status;
  END IF;

  UPDATE pocket_to_circle_requests
     SET status = 'rejected', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION accept_pocket_to_circle(UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION reject_pocket_to_circle(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION accept_pocket_to_circle(UUID) TO authenticated;
GRANT  EXECUTE ON FUNCTION reject_pocket_to_circle(UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  SCOPE THE REQUEST TABLE
-- ═══════════════════════════════════════════════════════════════════════════

-- Was: USING (is_bazm_incharge() OR is_circle_incharge() OR is_nazim()) — any
-- Circle In-Charge read every circle's requests.
DROP POLICY IF EXISTS "ptc_select" ON pocket_to_circle_requests;
CREATE POLICY "ptc_select" ON pocket_to_circle_requests FOR SELECT USING (
  is_nazim()
  OR is_bazm_incharge()                                   -- proposed them all
  OR (is_circle_incharge() AND to_circle_id = my_circle_id())
);

-- Direct UPDATE is removed outright rather than narrowed. Deciding a request
-- means two writes that must land together, and no policy can enforce that —
-- only the RPCs in §2 can. Leaving an UPDATE path open would let a client flip
-- the status without ever moving the member.
DROP POLICY IF EXISTS "ptc_update" ON pocket_to_circle_requests;
REVOKE UPDATE, DELETE ON pocket_to_circle_requests FROM anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- No table may have RLS on with zero policies. weekly_challenges is the one
-- known survivor from 00_schema PART 9 — BUILD_16 territory, not BUILD_08.
SELECT c.relname AS rls_on_but_no_policy,
       CASE WHEN c.relname = 'weekly_challenges'
            THEN 'OK — deferred to BUILD_16' ELSE 'FAIL' END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
  AND NOT EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid = c.oid);

-- Both title tables must now carry exactly two policies each.
SELECT tablename, COUNT(*) AS policies,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('ceremonial_titles', 'member_title_assignments')
GROUP BY tablename ORDER BY tablename;

-- The new functions must exist, be SECURITY DEFINER, and be closed to anon.
SELECT proname,
       prosecdef AS security_definer,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       has_function_privilege('anon', oid, 'EXECUTE')          AS anon_may_call,
       CASE WHEN prosecdef
             AND has_function_privilege('authenticated', oid, 'EXECUTE')
             AND NOT has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('accept_pocket_to_circle', 'reject_pocket_to_circle',
                  'may_title_entity')
ORDER BY proname;

-- No client role may write the request table directly. Expect ZERO rows.
SELECT grantee, privilege_type AS leaked_privilege
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
  AND table_name = 'pocket_to_circle_requests'
  AND privilege_type IN ('UPDATE', 'DELETE')
  AND grantee IN ('anon', 'authenticated');
