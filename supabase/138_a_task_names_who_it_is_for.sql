-- ═══════════════════════════════════════════════════════════════════════════
-- 138 · A TASK NAMES WHO IT IS FOR
--
-- Run AFTER 137. IDEMPOTENT. Adds `tasks.scope_id`, adds a `bazm` scope, and
-- rewrites the read policy to key on the NAMED entity instead of on whoever
-- happened to create the task. No column dropped, no row deleted, no earlier
-- patch edited.
--
-- ── ⚠️ THE BUG THIS FIXES, AND IT IS NOT SUBTLE ────────────────────────────
-- `tasks_select` resolved a circle task like this:
--
--     (scope = 'circle' AND created_by IN (
--        SELECT id FROM profiles WHERE circle_id = my_circle_id()))
--
-- The audience is "people in the same circle as the AUTHOR". Which means a
-- task scoped to a circle reaches whoever shares the author's circle — and the
-- NAZIM HAS NO CIRCLE. `profiles.circle_id` is null for them, so a
-- circle-scoped task created by the Nazim matches nobody at all: it saves, it
-- appears on their own list because `created_by = auth.uid()`, and not one
-- other person ever sees it.
--
-- The person most likely to assign work to a circle was the one person who
-- could not. Same for a pocket.
--
-- ── AND THE VAGUENESS THAT CAUSED IT ───────────────────────────────────────
-- `scope` was `personal | circle | pocket | org` with nothing to say WHICH
-- circle. With no id to point at, deriving the audience from the author was
-- the only thing left — the policy was not careless, it was doing the best it
-- could with a column that could not express the question.
--
-- So the fix is the column, and the policy follows from it.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE TARGET
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE tasks ADD COLUMN IF NOT EXISTS scope_id UUID;
CREATE INDEX IF NOT EXISTS idx_tasks_scope ON tasks(scope, scope_id);

COMMENT ON COLUMN tasks.scope_id IS
  'WHICH circle, pocket or bazm this task is for. NULL for personal and org '
  'scopes, which name no entity. Before patch 138 the audience was derived '
  'from the author''s own circle, which reached nobody when the author was the '
  'Nazim.';

-- The Bazm tier, which did not exist when this table was written.
ALTER TABLE tasks DROP CONSTRAINT IF EXISTS tasks_scope_check;
ALTER TABLE tasks ADD CONSTRAINT tasks_scope_check CHECK (
  scope = ANY (ARRAY['personal'::text, 'circle'::text, 'pocket'::text,
                     'bazm'::text, 'org'::text])
);

-- ── Backfill ──────────────────────────────────────────────────────────────
-- Existing scoped tasks get the id the OLD policy was implying: the author's
-- own circle or pocket. That preserves exactly who could see each task, rather
-- than silently re-aiming live work.
UPDATE tasks t
   SET scope_id = p.circle_id
  FROM profiles p
 WHERE p.id = t.created_by AND t.scope = 'circle' AND t.scope_id IS NULL
   AND p.circle_id IS NOT NULL;

UPDATE tasks t
   SET scope_id = p.pocket_id
  FROM profiles p
 WHERE p.id = t.created_by AND t.scope = 'pocket' AND t.scope_id IS NULL
   AND p.pocket_id IS NOT NULL;

-- ⚠️ A ROW THAT COULD NOT BE BACKFILLED IS ONE THE OLD POLICY ALREADY SHOWED
-- TO NOBODY — a circle task by an author with no circle. Rather than delete
-- it or leave it in a state the new CHECK forbids, it becomes personal, which
-- is what it has been in practice all along.
UPDATE tasks SET scope = 'personal'
 WHERE scope IN ('circle', 'pocket', 'bazm') AND scope_id IS NULL;

ALTER TABLE tasks DROP CONSTRAINT IF EXISTS tasks_scope_needs_id;
ALTER TABLE tasks ADD CONSTRAINT tasks_scope_needs_id CHECK (
  CASE WHEN scope IN ('circle', 'pocket', 'bazm') THEN scope_id IS NOT NULL
       ELSE scope_id IS NULL END
) NOT VALID;
ALTER TABLE tasks VALIDATE CONSTRAINT tasks_scope_needs_id;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 WHO SEES IT
--
-- Every original branch is restated — a DROP + CREATE replaces the whole
-- expression, so an omitted branch is revoked rather than merely unmentioned.
-- What changes is that the three entity scopes now ask "are you in THIS
-- entity" instead of "are you in the author's entity".
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "tasks_select" ON tasks;
CREATE POLICY "tasks_select" ON tasks FOR SELECT
  USING (
    created_by = auth.uid()
    OR assigned_to = auth.uid()
    OR is_nazim()
    OR (scope = 'org' AND auth.uid() IS NOT NULL)
    -- Named entities. Anyone IN the circle or pocket sees its work; for a Bazm
    -- that means everyone in its pockets, because a Bazm has no direct members
    -- of its own (patch 130).
    OR (scope = 'circle' AND scope_id = my_circle_id())
    OR (scope = 'pocket' AND scope_id = my_pocket_id())
    OR (scope = 'bazm' AND scope_id IN (
          SELECT p.bazm_id FROM org_members om
            JOIN pockets p ON p.id = om.pocket_id
           WHERE om.profile_id = auth.uid() AND om.is_active))
    OR (scope = 'bazm' AND scope_id = my_bazm_id())
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 scope_id exists and bazm is a scope' AS check,
       (SELECT COUNT(*) FROM information_schema.columns
         WHERE table_name='tasks' AND column_name='scope_id') AS col,
       CASE WHEN (SELECT COUNT(*) FROM information_schema.columns
                   WHERE table_name='tasks' AND column_name='scope_id') = 1
             AND (SELECT pg_get_constraintdef(oid) FROM pg_constraint
                   WHERE conname='tasks_scope_check') LIKE '%bazm%'
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§1 the four original scopes survived' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%personal%'
             AND pg_get_constraintdef(oid) LIKE '%circle%'
             AND pg_get_constraintdef(oid) LIKE '%pocket%'
             AND pg_get_constraintdef(oid) LIKE '%org%'
            THEN 'OK' ELSE 'FAIL — a scope was dropped' END AS status
FROM pg_constraint WHERE conname = 'tasks_scope_check';

SELECT '§1 nothing is left in a forbidden state' AS check,
       COUNT(*) AS bad,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM tasks
WHERE (scope IN ('circle','pocket','bazm') AND scope_id IS NULL)
   OR (scope IN ('personal','org') AND scope_id IS NOT NULL);

SELECT '§2 the read policy stopped keying on the author''s circle' AS check,
       (qual LIKE '%created_by IN%') AS still_author_derived,
       CASE WHEN qual NOT LIKE '%created_by IN%' THEN 'OK'
            ELSE 'FAIL — a Nazim''s circle task still reaches nobody' END AS status
FROM pg_policies WHERE policyname = 'tasks_select';

SELECT '§2 it kept the personal and assigned branches' AS check,
       CASE WHEN qual LIKE '%created_by = auth.uid()%'
             AND qual LIKE '%assigned_to = auth.uid()%'
             AND qual LIKE '%is_nazim%'
            THEN 'OK' ELSE 'FAIL — people lost their own tasks' END AS status
FROM pg_policies WHERE policyname = 'tasks_select';

-- ⚠️ THE WRITE, AND IT REPRODUCES THE ACTUAL BUG. A circle-scoped task created
-- by the Nazim is the exact case that reached nobody; here it must both insert
-- and carry the circle it names.
DO $verify$
DECLARE
  v_nazim  UUID;
  v_circle UUID;
  v_id     UUID;
  v_err    TEXT;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;
  IF v_nazim IS NULL OR v_circle IS NULL THEN
    RAISE NOTICE 'SKIP §3 no Nazim or circle to test with';
    RETURN;
  END IF;

  BEGIN
    INSERT INTO tasks (created_by, title, scope, scope_id)
    VALUES (v_nazim, '138 verification — safe to delete', 'circle', v_circle)
    RETURNING id INTO v_id;
    RAISE NOTICE 'OK   §3 the Nazim can aim a task at a named circle';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §3 targeted task refused: % (%)', v_err, SQLSTATE;
    RETURN;
  END;

  -- The audience is now the circle itself, not the author's.
  IF EXISTS (SELECT 1 FROM tasks WHERE id = v_id AND scope_id = v_circle) THEN
    RAISE NOTICE 'OK   §3 it names the circle rather than deriving one';
  ELSE
    RAISE NOTICE 'FAIL §3 the scope_id did not stick';
  END IF;

  -- And an unaimed entity task is impossible.
  BEGIN
    INSERT INTO tasks (created_by, title, scope)
    VALUES (v_nazim, '138 must be refused', 'circle');
    RAISE NOTICE 'FAIL §3 a circle task with no circle was accepted';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §3 a circle task must name its circle';
  END;

  -- A personal task must NOT carry one.
  BEGIN
    INSERT INTO tasks (created_by, title, scope, scope_id)
    VALUES (v_nazim, '138 must be refused', 'personal', v_circle);
    RAISE NOTICE 'FAIL §3 a personal task was allowed to name a circle';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §3 a personal task carries no entity';
  END;

  DELETE FROM tasks WHERE title LIKE '138 %';
  RAISE NOTICE 'OK   §3 verification rows removed';
END
$verify$;
