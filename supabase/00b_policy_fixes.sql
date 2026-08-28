-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — POLICY FIXES (run after PART 9)
--
-- Four gaps found reviewing the PART 9 policies against the schema and the
-- access rules in CLAUDE.md. Each fix is independent — apply the ones you
-- agree with. Every one is a judgement call about who should see what, so
-- read the reasoning before running.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── ① TASKS — make `scope` actually mean something ─────────────────────────
-- Problem: the current policy grants access only via created_by / assigned_to
-- / is_nazim(). A task with scope='circle' and assigned_to = NULL is therefore
-- invisible to the circle it was created for, so scoped tasks cannot work.
--
-- Fix: keep the personal path, and add a scope-aware read path.
-- Writes stay restricted to creator / assignee / Nazim.

DROP POLICY IF EXISTS "tasks_access_policy" ON tasks;

-- Personal ownership: full control for creator, assignee and Nazim.
CREATE POLICY "tasks_own_write" ON tasks FOR ALL
  USING      (created_by = auth.uid() OR assigned_to = auth.uid() OR is_nazim())
  WITH CHECK (created_by = auth.uid() OR assigned_to = auth.uid() OR is_nazim());

-- Scoped visibility (read-only): org-wide tasks to everyone signed in;
-- circle/pocket tasks to the people actually in that circle/pocket.
CREATE POLICY "tasks_scope_select" ON tasks FOR SELECT
  USING (
    (scope = 'org' AND auth.uid() IS NOT NULL)
    OR (scope = 'circle' AND created_by IN (
          SELECT id FROM profiles WHERE circle_id = my_circle_id()))
    OR (scope = 'pocket' AND created_by IN (
          SELECT id FROM profiles WHERE pocket_id = my_pocket_id()))
  );


-- ── ② ANNOUNCEMENTS — honour `target` / `target_id` ────────────────────────
-- Problem: ann_select_active shows every active announcement to every
-- authenticated user, so `target` has no effect: 'roofka_only' posts are
-- readable by regular members, and a circle-specific post reaches the whole org.
--
-- Fix: filter by target. 'roofka_only' means anyone with an app account who is
-- staff — adjust that definition if you meant something narrower.

DROP POLICY IF EXISTS "ann_select_active" ON announcements;

CREATE POLICY "ann_select_targeted" ON announcements FOR SELECT
  USING (
    auth.uid() IS NOT NULL AND is_active = TRUE AND (
      target = 'all'
      OR (target = 'circle' AND target_id = my_circle_id())
      OR (target = 'pocket' AND target_id = my_pocket_id())
      OR (target = 'roofka_only' AND (
            is_nazim() OR is_circle_incharge() OR is_bazm_incharge()
            OR is_pocket_incharge() OR is_finance_roofka() OR is_library_roofka()))
      OR is_nazim()   -- Nazim always sees everything
    )
  );


-- ── ③ MEMBER_ACHIEVEMENTS — currently impossible to write ──────────────────
-- Problem: the table has a SELECT policy but no INSERT policy, so it never
-- appeared in the deny-all check — yet awarding an achievement always fails.
-- Gamification (BUILD_16) cannot function without this.
--
-- Fix: let staff award achievements. Note the existing SELECT policy compares
-- entity_id to auth.uid(), which only works for entity_type = 'profile';
-- org_member achievements are invisible to their owner by design, since pocket
-- members may have no app account at all.

CREATE POLICY "member_ach_insert_staff" ON member_achievements FOR INSERT
  WITH CHECK (
    is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()
  );

CREATE POLICY "member_ach_delete_staff" ON member_achievements FOR DELETE
  USING (is_nazim());


-- ── ④ MEMBER_TITLE_ASSIGNMENTS — enforce CLAUDE.md rule 17 ─────────────────
-- Problem: mta_write lets any Circle IC assign a title to ANY entity, pocket
-- members included. Rule 17: "Circle In-Charge has ZERO authority over pockets."
--
-- Fix: Nazim unrestricted; Bazm IC over pocket members; Circle IC only over
-- members of their own circle.

DROP POLICY IF EXISTS "mta_write" ON member_title_assignments;

CREATE POLICY "mta_write_scoped" ON member_title_assignments FOR ALL
  USING (
    is_nazim()
    OR (is_bazm_incharge() AND entity_id IN (
          SELECT id FROM org_members WHERE member_type = 'pocket'))
    OR (is_circle_incharge() AND entity_id IN (
          SELECT id FROM org_members
          WHERE member_type = 'circle' AND circle_id = my_circle_id()))
  )
  WITH CHECK (
    is_nazim()
    OR (is_bazm_incharge() AND entity_id IN (
          SELECT id FROM org_members WHERE member_type = 'pocket'))
    OR (is_circle_incharge() AND entity_id IN (
          SELECT id FROM org_members
          WHERE member_type = 'circle' AND circle_id = my_circle_id()))
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- VERIFY — every table should now have at least one policy. Expect zero rows.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT c.relname AS rls_on_but_no_policy
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
  AND NOT EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid = c.oid)
ORDER BY 1;

-- Tables that can be READ but never WRITTEN (no INSERT path).
-- Expect only: achievements, donation_types-ish seeds — anything else is a bug.
SELECT c.relname AS readable_but_not_insertable
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
  AND EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid = c.oid AND p.polcmd IN ('r','*'))
  AND NOT EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid = c.oid AND p.polcmd IN ('a','*'))
ORDER BY 1;
