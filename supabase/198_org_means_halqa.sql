-- 198 — 'org' ALWAYS MEANT HALQA.
--
-- ── ⚠️ WHY NOW, AND ONLY NOW ──────────────────────────────────────────────
--
-- `wall_posts.wall_type` and `programs.scope` both carry `'org'` for what the
-- UI calls "Jamiat". The name has been one rung off since the beginning: it
-- does not mean the organisation, it means ONE HALQA. The Ilaqa tier needs the
-- rung above it, and it cannot have it while the rung below is misnamed.
--
-- Measured against production on 2026-09-15:
--
--     wall_posts using 'org'   0
--     programs   using 'org'   0
--     tasks      using 'org'   0
--
-- **Nothing to migrate.** One wall post exists and it is a circle post. This
-- is the cheapest this change will ever be; every week of real use makes it
-- dearer, and the `UPDATE`s below are written anyway so the patch is correct
-- if it is ever replayed against a database that did fill those rows.
--
-- ⚠️ SQL AND DART SHIP TOGETHER. A client still sending `'org'` after this is
-- applied is refused by the CHECK. Nothing is published, so the only window is
-- a developer's own device.
--
-- ── ⚠️ trigger_wall_notify IS REWRITTEN BY SUBSTITUTION, NOT BY RETYPING ───
--
-- It is a SECURITY DEFINER function carrying the wall's whole audience clause
-- and the notification copy from 196/197. Retyping a body like that to change
-- one string literal is how a check silently disappears — so §4 reads the LIVE
-- definition, replaces the single literal, and re-creates it. §5 then proves
-- the result mentions `'halqa'` and no longer mentions `'org'`.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  wall_posts
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_wall_type_check;
ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_one_scope;

UPDATE wall_posts SET wall_type = 'halqa' WHERE wall_type = 'org';

ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_wall_type_check
  CHECK (wall_type = ANY (ARRAY['circle'::text, 'pocket'::text,
                                'halqa'::text,  'bazm'::text]));

ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_one_scope CHECK (
     (wall_type = 'circle' AND circle_id IS NOT NULL
        AND pocket_id IS NULL AND bazm_id IS NULL)
  OR (wall_type = 'pocket' AND pocket_id IS NOT NULL
        AND circle_id IS NULL AND bazm_id IS NULL)
  OR (wall_type = 'bazm'   AND bazm_id   IS NOT NULL
        AND circle_id IS NULL AND pocket_id IS NULL)
  OR (wall_type = 'halqa'  AND circle_id IS NULL
        AND pocket_id IS NULL AND bazm_id IS NULL));


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  programs
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE programs DROP CONSTRAINT IF EXISTS programs_scope_matches_ids;

UPDATE programs SET scope = 'halqa' WHERE scope = 'org';
ALTER TABLE programs ALTER COLUMN scope SET DEFAULT 'halqa';

ALTER TABLE programs ADD CONSTRAINT programs_scope_matches_ids CHECK (
     (scope = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL)
  OR (scope = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL)
  OR (scope = ANY (ARRAY['bazm'::text, 'halqa'::text])
        AND circle_id IS NULL AND pocket_id IS NULL));


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  tasks
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE tasks DROP CONSTRAINT IF EXISTS tasks_scope_check;

UPDATE tasks SET scope = 'halqa' WHERE scope = 'org';

ALTER TABLE tasks ADD CONSTRAINT tasks_scope_check
  CHECK (scope = ANY (ARRAY['personal'::text, 'circle'::text,
                            'pocket'::text,   'halqa'::text]));

-- The one policy that names the value. Reproduced from the live definition
-- with `'org'` → `'halqa'` and nothing else altered.
DROP POLICY IF EXISTS tasks_select ON tasks;
CREATE POLICY tasks_select ON tasks FOR SELECT TO public USING (
  created_by = auth.uid()
  OR assigned_to = auth.uid()
  OR is_nazim_of(halqa_id)
  OR (scope = 'halqa'  AND auth.uid() IS NOT NULL)
  OR (scope = 'circle' AND scope_id = my_circle_id())
  OR (scope = 'pocket' AND scope_id = my_pocket_id())
  OR (scope = 'bazm'   AND scope_id IN (
        SELECT p.bazm_id FROM org_members om
          JOIN pockets p ON p.id = om.pocket_id
         WHERE om.profile_id = auth.uid() AND om.is_active))
  OR (scope = 'bazm'   AND scope_id = my_bazm_id()));


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  The wall's halqa-wide read, and its notification trigger
-- ═══════════════════════════════════════════════════════════════════════════

-- Renamed with the value it tests: a policy called `wall_select_org` guarding
-- `wall_type = 'halqa'` is the next reader's wrong turn.
DROP POLICY IF EXISTS wall_select_org ON wall_posts;
DROP POLICY IF EXISTS wall_select_halqa ON wall_posts;
CREATE POLICY wall_select_halqa ON wall_posts FOR SELECT TO public USING (
  wall_type = 'halqa'
  AND (
    is_nazim_of(halqa_id)
    OR EXISTS (SELECT 1 FROM profiles
                WHERE profiles.id = auth.uid()
                  AND profiles.is_active
                  AND (profiles.is_circle_incharge
                    OR profiles.is_bazm_incharge
                    OR profiles.is_pocket_incharge
                    OR profiles.department = ANY (ARRAY['finance'::text,
                                                        'library'::text])))));

-- ⚠️ SUBSTITUTION, NOT RETYPING. See the header.
DO $rewrite$
DECLARE
  v_def text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_def
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'trigger_wall_notify';

  IF v_def IS NULL THEN
    RAISE EXCEPTION 'FAIL  §4 trigger_wall_notify does not exist';
  END IF;

  IF position('''org''' in v_def) = 0 THEN
    RAISE NOTICE 'SKIP  §4 trigger_wall_notify already says halqa';
  ELSE
    EXECUTE replace(v_def, '''org''', '''halqa''');
    RAISE NOTICE 'OK    §4 trigger_wall_notify rewritten';
  END IF;
END;
$rewrite$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  VERIFICATION — no writes beyond the renames above
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_left INT;
  v_src  TEXT;
BEGIN
  SELECT (SELECT count(*) FROM wall_posts WHERE wall_type = 'org')
       + (SELECT count(*) FROM programs   WHERE scope     = 'org')
       + (SELECT count(*) FROM tasks      WHERE scope     = 'org')
    INTO v_left;
  IF v_left <> 0 THEN
    RAISE EXCEPTION 'FAIL  §5 % row(s) still say org', v_left;
  END IF;
  RAISE NOTICE 'OK    §5 no row says org';

  -- The three CHECKs accept the new value.
  IF NOT EXISTS (SELECT 1 FROM pg_constraint
                  WHERE conname = 'wall_posts_wall_type_check'
                    AND pg_get_constraintdef(oid) LIKE '%halqa%') THEN
    RAISE EXCEPTION 'FAIL  §5 wall_posts CHECK does not admit halqa';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint
                  WHERE conname = 'programs_scope_matches_ids'
                    AND pg_get_constraintdef(oid) LIKE '%halqa%') THEN
    RAISE EXCEPTION 'FAIL  §5 programs CHECK does not admit halqa';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint
                  WHERE conname = 'tasks_scope_check'
                    AND pg_get_constraintdef(oid) LIKE '%halqa%') THEN
    RAISE EXCEPTION 'FAIL  §5 tasks CHECK does not admit halqa';
  END IF;
  RAISE NOTICE 'OK    §5 all three CHECKs admit halqa';

  -- ⚠️ AND THE OLD VALUE IS GONE FROM ALL THREE, so a stale client fails
  -- loudly at the constraint rather than writing a row nothing can read.
  IF EXISTS (SELECT 1 FROM pg_constraint
              WHERE conname IN ('wall_posts_wall_type_check',
                                'programs_scope_matches_ids',
                                'tasks_scope_check')
                AND pg_get_constraintdef(oid) LIKE '%''org''%') THEN
    RAISE EXCEPTION 'FAIL  §5 a CHECK still admits org';
  END IF;
  RAISE NOTICE 'OK    §5 no CHECK admits org';

  -- The notification trigger followed.
  SELECT p.prosrc INTO v_src
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'trigger_wall_notify';
  IF position('''org''' in v_src) <> 0 THEN
    RAISE EXCEPTION 'FAIL  §5 trigger_wall_notify still says org';
  END IF;
  IF position('''halqa''' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §5 trigger_wall_notify lost its halqa branch';
  END IF;
  RAISE NOTICE 'OK    §5 trigger_wall_notify says halqa';

  -- No policy anywhere still tests the old value.
  IF EXISTS (SELECT 1 FROM pg_policies
              WHERE schemaname = 'public'
                AND (coalesce(qual,'') || coalesce(with_check,''))
                    LIKE '%''org''%') THEN
    RAISE EXCEPTION 'FAIL  §5 a policy still tests org';
  END IF;
  RAISE NOTICE 'OK    §5 no policy tests org';
END;
$verify$;
