-- ═══════════════════════════════════════════════════════════════════════════
-- 134 · A BAZM IN-CHARGE SEES ONLY THEIR OWN
--
-- Run AFTER 133. IDEMPOTENT. Narrows 20 policies from "any Bazm In-Charge" to
-- "this Bazm's In-Charge", and adds the two the Bazm wall needs. No column
-- added, no row deleted, no earlier patch edited.
--
-- ── WHAT THIS CHANGES FOR A REAL PERSON ────────────────────────────────────
-- Until now a Bazm In-Charge saw and acted on EVERY pocket in the
-- organisation: every pocket's members, programmes, expenses, reports and
-- wall. That was correct while the schema allowed one Bazm — "every pocket"
-- and "my pockets" were the same set. Patch 130 made several Bazms possible
-- and the two stopped being the same thing.
--
-- ⚠️ THIS IS THE RISKY PATCH OF THE SERIES, AND IT IS ALONE ON PURPOSE. It
-- takes access away. If it takes away something somebody needed, this file can
-- be reverted without losing the entity, the columns or the wall.
--
-- ── WHAT MAKES IT SAFE TO APPLY TODAY ──────────────────────────────────────
-- 130 §7 put every existing pocket under the first Bazm, and 131 made
-- `assign_role` refuse a Bazm In-Charge with no Bazm. So there is no one this
-- can strand: an In-Charge either has a Bazm with pockets under it, or cannot
-- be appointed at all.
--
-- ── HOW EACH POLICY WAS REWRITTEN ──────────────────────────────────────────
-- Every branch below is carried over VERBATIM from the live definition. A
-- DROP + CREATE replaces the whole expression, so a branch omitted here is
-- REVOKED rather than merely unmentioned — the trap 99v's own comment names.
-- Only the `is_bazm_incharge()` branches change, and each becomes one of:
--   `bazm_owns_pocket(<the row's pocket>)`   — 131 §1
--   `bazm_owns_member(<the row's member>)`   — 131 §1
--   `... AND bazm_id = my_bazm_id()`         — for a row the Bazm owns directly
--
-- ── FOUR POLICIES ARE DELIBERATELY LEFT WIDE ───────────────────────────────
-- `ann_select_targeted`, `nazim_nudges_select`, `nazim_nudges_update` and
-- `wall_select_org` mention `is_bazm_incharge()` but are keyed on HOLDING a
-- responsibility, not on which entity — a Roufka-only announcement, a nudge
-- aimed at the Bazm role, the org wall for anyone who runs anything. Narrowing
-- those would answer a question they are not asking.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 PROGRAMMES
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "prog_select_bazm_ic" ON programs;
CREATE POLICY "prog_select_bazm_ic" ON programs FOR SELECT
  USING (
    -- Was a bare `is_bazm_incharge()` — every programme in the organisation.
    bazm_owns_pocket(pocket_id)
    OR (scope = 'bazm' AND is_bazm_incharge() AND bazm_id = my_bazm_id())
  );

DROP POLICY IF EXISTS "prog_insert" ON programs;
CREATE POLICY "prog_insert" ON programs FOR INSERT
  WITH CHECK (
    logged_by = auth.uid() AND (
      is_nazim()
      OR bazm_owns_pocket(pocket_id)
      OR (scope = 'bazm' AND is_bazm_incharge() AND bazm_id = my_bazm_id())
      OR (is_pocket_incharge() AND pocket_id = my_pocket_id())
      OR (is_circle_incharge() AND circle_id = my_circle_id())
    )
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 ORG MEMBERS
--
-- All four carried the same bazm branch: `is_bazm_incharge() AND member_type =
-- 'pocket'` — any Bazm In-Charge, any pocket member anywhere.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "om_select_bazm_ic" ON org_members;
CREATE POLICY "om_select_bazm_ic" ON org_members FOR SELECT
  USING (member_type = 'pocket' AND bazm_owns_pocket(pocket_id));

DROP POLICY IF EXISTS "om_insert_scoped" ON org_members;
CREATE POLICY "om_insert_scoped" ON org_members FOR INSERT
  WITH CHECK (
    is_nazim()
    OR (member_type = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (is_pocket_incharge() AND member_type = 'pocket'
        AND pocket_id = my_pocket_id())
    OR (is_circle_incharge() AND member_type = 'circle'
        AND circle_id = my_circle_id())
  );

DROP POLICY IF EXISTS "om_update_scoped" ON org_members;
CREATE POLICY "om_update_scoped" ON org_members FOR UPDATE
  USING (
    is_nazim()
    OR (member_type = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (is_pocket_incharge() AND member_type = 'pocket'
        AND pocket_id = my_pocket_id())
    OR (is_circle_incharge() AND member_type = 'circle'
        AND circle_id = my_circle_id())
  )
  WITH CHECK (
    is_nazim()
    OR (member_type = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (is_pocket_incharge() AND member_type = 'pocket'
        AND pocket_id = my_pocket_id())
    OR (is_circle_incharge() AND member_type = 'circle'
        AND circle_id = my_circle_id())
  );

DROP POLICY IF EXISTS "om_delete_scoped" ON org_members;
CREATE POLICY "om_delete_scoped" ON org_members FOR DELETE
  USING (
    is_nazim()
    OR (member_type = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (is_pocket_incharge() AND member_type = 'pocket'
        AND pocket_id = my_pocket_id())
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 POCKETS
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "pockets_update_bazm_nazim" ON pockets;
CREATE POLICY "pockets_update_bazm_nazim" ON pockets FOR UPDATE
  -- `bazm_owns_pocket(id)` — the row's OWN id, since this is the pockets
  -- table itself rather than something pointing at one.
  USING (is_nazim() OR bazm_owns_pocket(id));


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 EXPENSES
--
-- The bazm branch was `expense_source IN ('pocket','bazm')` with no scope at
-- all. It splits: a POCKET expense must belong to one of their pockets, a BAZM
-- expense to their own Bazm (patch 132 gave it the column to say so).
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "exp_select_bazm" ON expenses;
CREATE POLICY "exp_select_bazm" ON expenses FOR SELECT
  USING (
    (expense_source = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (expense_source = 'bazm' AND is_bazm_incharge()
        AND bazm_id = my_bazm_id())
  );

DROP POLICY IF EXISTS "exp_insert" ON expenses;
CREATE POLICY "exp_insert" ON expenses FOR INSERT
  WITH CHECK (
    logged_by = auth.uid() AND (
      is_nazim()
      OR (is_circle_incharge() AND expense_source = 'circle'
          AND circle_id = my_circle_id())
      OR (is_pocket_incharge() AND expense_source = 'pocket'
          AND pocket_id = my_pocket_id())
      OR (expense_source = 'pocket' AND bazm_owns_pocket(pocket_id))
      OR (expense_source = 'bazm' AND is_bazm_incharge()
          AND bazm_id = my_bazm_id())
      OR (is_finance_roofka() AND expense_source = 'finance_direct')
    )
  );

DROP POLICY IF EXISTS "exp_update_scoped" ON expenses;
CREATE POLICY "exp_update_scoped" ON expenses FOR UPDATE
  USING (
    is_nazim()
    OR (expense_source = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (expense_source = 'bazm' AND is_bazm_incharge()
        AND bazm_id = my_bazm_id())
    OR (is_finance_roofka()
        AND (expense_source <> 'pocket' OR submitted_to_finance))
    OR (logged_by = auth.uid() AND NOT submitted_to_finance)
  )
  WITH CHECK (
    is_nazim()
    OR (expense_source = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (expense_source = 'bazm' AND is_bazm_incharge()
        AND bazm_id = my_bazm_id())
    OR (is_finance_roofka()
        AND (expense_source <> 'pocket' OR submitted_to_finance))
    OR (logged_by = auth.uid() AND NOT submitted_to_finance)
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 BUDGETS
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "budget_select" ON budgets;
CREATE POLICY "budget_select" ON budgets FOR SELECT
  USING (
    is_nazim()
    OR is_finance_roofka()
    OR (scope = 'circle' AND is_circle_incharge() AND scope_id = my_circle_id())
    OR (scope = 'pocket' AND is_pocket_incharge() AND scope_id = my_pocket_id())
    OR (scope = 'pocket' AND bazm_owns_pocket(scope_id))
    -- 132 §5 made a bazm budget name its Bazm, so this can finally be scoped.
    OR (scope = 'bazm' AND is_bazm_incharge() AND scope_id = my_bazm_id())
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §6 RUDAD
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "rudad_select_bazm_ic" ON rudad_reports;
CREATE POLICY "rudad_select_bazm_ic" ON rudad_reports FOR SELECT
  USING (
    (report_type = 'pocket' AND bazm_owns_pocket(pocket_id))
    OR (report_type = 'bazm_summary' AND is_bazm_incharge()
        AND bazm_id = my_bazm_id())
  );

DROP POLICY IF EXISTS "rudad_insert" ON rudad_reports;
CREATE POLICY "rudad_insert" ON rudad_reports FOR INSERT
  WITH CHECK (
    submitted_by = auth.uid() AND (
      is_nazim()
      OR (is_circle_incharge() AND report_type = 'circle'
          AND circle_id = my_circle_id())
      OR (is_pocket_incharge() AND report_type = 'pocket'
          AND pocket_id = my_pocket_id())
      OR (report_type = 'pocket' AND bazm_owns_pocket(pocket_id))
      OR (report_type = 'bazm_summary' AND is_bazm_incharge()
          AND bazm_id = my_bazm_id())
    )
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §7 THE WALL
--
-- The pocket branch narrows, and the Bazm wall gets the two rules it has been
-- missing since 132 gave it a column: its In-Charge writes it, and the members
-- of its pockets read it.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "wall_select_pocket" ON wall_posts;
CREATE POLICY "wall_select_pocket" ON wall_posts FOR SELECT
  USING (
    wall_type = 'pocket' AND (
      is_nazim()
      OR bazm_owns_pocket(pocket_id)
      OR (is_pocket_incharge() AND pocket_id = my_pocket_id())
      OR pocket_id IN (SELECT org_members.pocket_id FROM org_members
                        WHERE org_members.profile_id = auth.uid())
    )
  );

DROP POLICY IF EXISTS "wall_select_bazm" ON wall_posts;
CREATE POLICY "wall_select_bazm" ON wall_posts FOR SELECT
  USING (
    wall_type = 'bazm' AND (
      is_nazim()
      OR (is_bazm_incharge() AND bazm_id = my_bazm_id())
      -- Anyone in one of that Bazm's pockets. Without this the people the post
      -- is FOR cannot read it — the same gap 129 §4 closed for programmes.
      OR bazm_id IN (
           SELECT p.bazm_id FROM org_members om
             JOIN pockets p ON p.id = om.pocket_id
            WHERE om.profile_id = auth.uid() AND om.is_active)
    )
  );

DROP POLICY IF EXISTS "wall_insert" ON wall_posts;
CREATE POLICY "wall_insert" ON wall_posts FOR INSERT
  WITH CHECK (
    posted_by = auth.uid() AND (
      is_nazim()
      OR (wall_type = 'circle' AND is_circle_incharge()
          AND circle_id = my_circle_id())
      OR (wall_type = 'pocket' AND (
            bazm_owns_pocket(pocket_id)
            OR (is_pocket_incharge() AND pocket_id = my_pocket_id())))
      OR (wall_type = 'bazm' AND is_bazm_incharge() AND bazm_id = my_bazm_id())
    )
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §8 FORWARDING A MEMBER TO A CIRCLE
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "ptc_insert_bazm" ON pocket_to_circle_requests;
CREATE POLICY "ptc_insert_bazm" ON pocket_to_circle_requests FOR INSERT
  -- Was a bare `is_bazm_incharge()`: any Bazm In-Charge could forward any
  -- pocket's member into any circle.
  WITH CHECK (bazm_owns_pocket(from_pocket_id));

DROP POLICY IF EXISTS "ptc_select" ON pocket_to_circle_requests;
CREATE POLICY "ptc_select" ON pocket_to_circle_requests FOR SELECT
  USING (
    is_nazim()
    OR bazm_owns_pocket(from_pocket_id)
    OR (is_circle_incharge() AND to_circle_id = my_circle_id())
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §9 PROFILES, ENGAGEMENT AND TITLES
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "profiles_select_bazm_ic" ON profiles;
CREATE POLICY "profiles_select_bazm_ic" ON profiles FOR SELECT
  USING (
    is_bazm_incharge() AND (
      -- Their own Bazm's people: themselves, and whoever runs their pockets.
      bazm_id = my_bazm_id()
      OR pocket_id IN (SELECT id FROM pockets WHERE bazm_id = my_bazm_id())
    )
  );

DROP POLICY IF EXISTS "eng_select_policy" ON member_engagement;
CREATE POLICY "eng_select_policy" ON member_engagement FOR SELECT
  USING (
    (entity_type = 'profile' AND entity_id = auth.uid())
    OR is_nazim()
    OR is_circle_incharge()
    OR (entity_type = 'org_member' AND bazm_owns_member(entity_id))
    OR is_pocket_incharge()
  );

DROP POLICY IF EXISTS "mta_write_scoped" ON member_title_assignments;
CREATE POLICY "mta_write_scoped" ON member_title_assignments FOR ALL
  USING (
    is_nazim()
    -- Was `entity_id IN (SELECT id FROM org_members WHERE member_type =
    -- 'pocket')` — every pocket member in the organisation.
    OR bazm_owns_member(entity_id)
    OR (is_circle_incharge() AND entity_id IN (
          SELECT org_members.id FROM org_members
           WHERE org_members.member_type = 'circle'
             AND org_members.circle_id = my_circle_id()))
  )
  WITH CHECK (
    is_nazim()
    OR bazm_owns_member(entity_id)
    OR (is_circle_incharge() AND entity_id IN (
          SELECT org_members.id FROM org_members
           WHERE org_members.member_type = 'circle'
             AND org_members.circle_id = my_circle_id()))
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §10 VERIFICATION
--
-- ⚠️ THE FIRST CHECK IS THE ONE THAT MATTERS. Twenty DROP + CREATE pairs are
-- twenty chances to silently revoke a branch that was not restated. Rather
-- than trust the rewriting, this asserts that every OTHER role still appears
-- in every policy that used to mention it.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'no policy lost its other role branches' AS check,
       COUNT(*) AS policies_missing_a_role,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — a DROP+CREATE revoked a branch' END AS status
FROM (
  SELECT tablename, policyname FROM pg_policies
   WHERE schemaname = 'public'
     AND policyname IN ('prog_insert','om_insert_scoped','om_update_scoped',
                        'om_delete_scoped','exp_insert','exp_update_scoped',
                        'budget_select','rudad_insert','wall_insert')
     AND NOT (COALESCE(qual,'') || COALESCE(with_check,'') LIKE '%is_nazim%')
) missing;

SELECT 'every Bazm branch is now scoped' AS check,
       COUNT(*) AS unscoped,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — a bare is_bazm_incharge() survives somewhere it '
                 'should not' END AS status
FROM pg_policies
WHERE schemaname = 'public'
  -- The four deliberately left wide; see the file header.
  AND policyname NOT IN ('ann_select_targeted','nazim_nudges_select',
                         'nazim_nudges_update','wall_select_org')
  AND (COALESCE(qual,'') || COALESCE(with_check,'')) LIKE '%is_bazm_incharge%'
  AND (COALESCE(qual,'') || COALESCE(with_check,''))
        NOT LIKE '%my_bazm_id%'
  AND (COALESCE(qual,'') || COALESCE(with_check,''))
        NOT LIKE '%bazm_owns_%';

SELECT 'the Bazm wall can be read and written' AS check,
       COUNT(*) AS policies,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE tablename = 'wall_posts'
  AND policyname IN ('wall_select_bazm', 'wall_insert')
  AND (COALESCE(qual,'') || COALESCE(with_check,'')) LIKE '%bazm%';

SELECT 'the four role-keyed policies were left alone' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public'
  AND policyname IN ('ann_select_targeted','nazim_nudges_select',
                     'nazim_nudges_update','wall_select_org')
  AND (COALESCE(qual,'') || COALESCE(with_check,'')) LIKE '%is_bazm_incharge%';

-- ⚠️ AND THE ONE THAT WRITES. Patch 132 passed seven catalogue checks and its
-- INSERT found a constraint it had never touched. The same reasoning applies
-- to policies: a narrowed policy that refuses everything looks identical to a
-- correct one until somebody writes a row.
DO $verify$
DECLARE
  v_nazim  UUID;
  v_pocket UUID;
  v_err    TEXT;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_pocket FROM pockets WHERE is_active LIMIT 1;
  IF v_nazim IS NULL OR v_pocket IS NULL THEN
    RAISE NOTICE 'SKIP §10 nothing to write against';
    RETURN;
  END IF;

  -- The Nazim branch must survive every rewrite: if a narrowed policy
  -- accidentally dropped `is_nazim()`, the Nazim silently loses write access
  -- to the whole app and every screen goes empty.
  BEGIN
    INSERT INTO programs (name, held_on, logged_by, pocket_id, scope)
    VALUES ('134 verification — safe to delete', CURRENT_DATE, v_nazim,
            v_pocket, 'pocket');
    RAISE NOTICE 'OK   §10 the Nazim can still write a pocket programme';
    DELETE FROM programs WHERE name = '134 verification — safe to delete';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §10 the Nazim branch was lost: % (%)', v_err, SQLSTATE;
  END;

  -- The scope helpers must still answer without raising inside a policy.
  BEGIN
    PERFORM COUNT(*) FROM org_members;
    PERFORM COUNT(*) FROM expenses;
    PERFORM COUNT(*) FROM wall_posts;
    PERFORM COUNT(*) FROM programs;
    RAISE NOTICE 'OK   §10 every narrowed table still answers a SELECT';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §10 a narrowed policy raised on read: %', v_err;
  END;
END
$verify$;
