-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99t · THE WALL, PROPERLY
--
-- A circle or pocket wall could be posted to and deleted from, and that was
-- all. Three things were missing, and one of them was missing at the DATABASE
-- level, which is why no amount of Dart was ever going to fix it:
--
--   1. NO `wall_update` POLICY EXISTED. Not a narrow one — none at all. RLS
--      denies by default, so every edit any client could ever have attempted
--      was refused. A typo in a post was permanent; the only remedy was to
--      delete it and post again, which loses the thread's place in the feed.
--
--   2. No image. A wall carrying announcements about gatherings had no way to
--      show one.
--
--   3. No notification. A post that nobody is told about is a post nobody
--      reads — the wall was write-only in practice.
--
-- ── WHO MAY EDIT vs WHO MAY DELETE ────────────────────────────────────────
-- Deliberately NOT the same set, and this is the one judgement call in the
-- file. `wall_delete_scoped` (99 §6.7) lets the Circle or Pocket In-Charge
-- remove someone else's post — that is moderation, and an In-Charge is
-- accountable for what stands on their wall.
--
-- EDITING someone else's post is a different act. It leaves their name on
-- words they did not write, which is worse than either removing the post or
-- leaving it alone. So `wall_update_scoped` is the AUTHOR only, plus the
-- Nazim, whose edits land in the audit log anyway.
--
-- Run AFTER 99s_avatars.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §6.
-- ⚠️ If §6 says the `wall-images` bucket is MISSING, create it by hand in
--    Storage (public = true) and re-run — see 99s for why SQL cannot always
--    do it on a hosted project.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. Columns ────────────────────────────────────────────────────────────

ALTER TABLE wall_posts ADD COLUMN IF NOT EXISTS image_url TEXT;

-- An edited post must be able to say so. Without this the feed cannot
-- distinguish "posted at 4pm" from "posted at 4pm, rewritten at 9pm", and a
-- reader who saw the first version has no way to know it changed.
ALTER TABLE wall_posts ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ;

-- Only on UPDATE, so `updated_at IS NULL` means "never edited" and the app can
-- show the badge from the column alone rather than comparing two timestamps
-- that are equal-but-not-quite after a round trip.
DROP TRIGGER IF EXISTS wall_posts_updated_at ON wall_posts;
CREATE TRIGGER wall_posts_updated_at
  BEFORE UPDATE ON wall_posts
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();


-- ── §2. The missing UPDATE policy ──────────────────────────────────────────
-- Author or Nazim. See the header for why the In-Charges are not here even
-- though they CAN delete.
--
-- WITH CHECK repeats the USING clause so a permitted edit cannot also move the
-- post to another wall: without it, an author could update `circle_id` and
-- relocate their post into a circle they do not belong to.

DROP POLICY IF EXISTS "wall_update_scoped" ON wall_posts;
CREATE POLICY "wall_update_scoped" ON wall_posts FOR UPDATE
  USING (posted_by = auth.uid() OR is_nazim())
  WITH CHECK (posted_by = auth.uid() OR is_nazim());


-- ── §3. Storage — wall-images ──────────────────────────────────────────────

DO $wall$
BEGIN
  INSERT INTO storage.buckets (id, name, public)
  VALUES ('wall-images', 'wall-images', true)
  ON CONFLICT (id) DO UPDATE SET public = true;
EXCEPTION WHEN insufficient_privilege OR undefined_table THEN
  RAISE WARNING 'Could not create the `wall-images` bucket from SQL. Create '
                'it by hand in Storage with public = true, then re-run.';
END
$wall$;

-- Objects live at `<uid>/<random>.jpg`, so the folder IS the uploader.
DROP POLICY IF EXISTS "wall_images_read"   ON storage.objects;
DROP POLICY IF EXISTS "wall_images_write"  ON storage.objects;
DROP POLICY IF EXISTS "wall_images_delete" ON storage.objects;

CREATE POLICY "wall_images_read" ON storage.objects FOR SELECT
  USING (bucket_id = 'wall-images');

CREATE POLICY "wall_images_write" ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'wall-images'
              AND (storage.foldername(name))[1] = auth.uid()::text);

-- The uploader, or the Nazim clearing something that should not be there.
-- An In-Charge deleting a POST does not delete its image here; the object is
-- orphaned rather than removed, which is the safe direction — a failed
-- cleanup must never block a moderation action.
CREATE POLICY "wall_images_delete" ON storage.objects FOR DELETE
  USING (bucket_id = 'wall-images'
         AND ((storage.foldername(name))[1] = auth.uid()::text OR is_nazim()));


-- ── §4. Notify the wall's members ──────────────────────────────────────────
-- Every post tells the people whose wall it is.
--
-- ⚠️ APP USERS ONLY. `org_members` are dormant records with no login — they
-- have no `profiles` row to notify and no device to notify it on. The insert
-- below reads `profiles`, so they are excluded by construction rather than by
-- a filter someone could later "fix" into a foreign key error.
--
-- ⚠️ NEVER THE AUTHOR. Being told about your own post is noise, and it makes
-- the unread badge lie on the one device that already knows.
--
-- SECURITY DEFINER, and `notify_user` is revoked from `authenticated` (99g),
-- so this is the only path that can write a notification — a client cannot
-- forge one for somebody else.
--
-- Set-based INSERT rather than a loop over notify_user(): one statement for a
-- 200-member circle instead of 200 round trips inside the trigger.
CREATE OR REPLACE FUNCTION trigger_wall_notify() RETURNS TRIGGER AS $$
DECLARE
  v_who   TEXT;
  v_where TEXT;
BEGIN
  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.posted_by;

  IF NEW.wall_type = 'circle' THEN
    SELECT name INTO v_where FROM circles WHERE id = NEW.circle_id;
  ELSE
    SELECT name INTO v_where FROM pockets WHERE id = NEW.pocket_id;
  END IF;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         COALESCE(v_where, 'Your wall'),
         COALESCE(v_who, 'Someone') || ' posted: ' ||
           -- Trimmed, because a notification row is a summary and a 2000
           -- character post would push everything else off the list.
           CASE WHEN length(NEW.content) > 90
                THEN left(NEW.content, 90) || '…'
                ELSE NEW.content END,
         'wall_post',
         jsonb_build_object('post_id', NEW.id, 'wall_type', NEW.wall_type)
    FROM profiles p
   WHERE p.is_active
     AND p.id <> NEW.posted_by
     AND ((NEW.wall_type = 'circle' AND p.circle_id = NEW.circle_id)
       OR (NEW.wall_type = 'pocket' AND p.pocket_id = NEW.pocket_id));

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- INSERT only. An edit must NOT re-notify: fixing a typo would otherwise
-- buzz the whole circle a second time, and people would learn to ignore the
-- badge — which costs more than the typo did.
DROP TRIGGER IF EXISTS wall_posts_notify ON wall_posts;
CREATE TRIGGER wall_posts_notify
  AFTER INSERT ON wall_posts
  FOR EACH ROW EXECUTE FUNCTION trigger_wall_notify();


-- ── §5. Realtime ───────────────────────────────────────────────────────────
-- `wall_posts` was published by 99p; this is a no-op guard so a database that
-- somehow missed it converges here rather than silently never updating.
DO $pub$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE wall_posts;
EXCEPTION WHEN duplicate_object THEN
  NULL;
END
$pub$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'new wall_posts columns' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'wall_posts'
  AND column_name IN ('image_url', 'updated_at');

-- THE ONE THIS FILE EXISTS FOR. Before 99t there was no UPDATE policy on
-- wall_posts at all, so every edit was refused by default-deny.
SELECT 'wall update policy exists' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK'
            ELSE 'FAIL — editing a post is still impossible' END AS status
FROM pg_policy
WHERE polrelid = 'wall_posts'::regclass AND polname = 'wall_update_scoped';

-- It must NOT let an In-Charge rewrite someone else's words. A policy naming
-- is_circle_incharge or is_pocket_incharge here has widened past its brief.
SELECT 'update is author-or-nazim only' AS check,
       CASE WHEN pg_get_expr(polqual, polrelid) LIKE '%auth.uid()%'
             AND pg_get_expr(polqual, polrelid) NOT LIKE '%incharge%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'wall_posts'::regclass AND polname = 'wall_update_scoped';

-- WITH CHECK must be present, or an author can move their post to another
-- wall by updating circle_id.
SELECT 'update has a WITH CHECK' AS check,
       CASE WHEN polwithcheck IS NOT NULL THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'wall_posts'::regclass AND polname = 'wall_update_scoped';

SELECT 'wall-images bucket' AS check,
       CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id='wall-images')
            THEN 'OK' ELSE 'MISSING — create it by hand, see §3' END AS status;

SELECT 'three storage policies' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polname IN
  ('wall_images_read', 'wall_images_write', 'wall_images_delete');

SELECT 'notify trigger' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'wall_posts'::regclass AND tgname = 'wall_posts_notify';

-- AFTER INSERT only. If this fires on UPDATE, every typo fix notifies the
-- whole circle again.
SELECT 'notify fires on INSERT only' AS check,
       CASE WHEN (tgtype & 4) > 0 AND (tgtype & 16) = 0
            THEN 'OK' ELSE 'FAIL — an edit would re-notify everyone' END
         AS status
FROM pg_trigger
WHERE tgrelid = 'wall_posts'::regclass AND tgname = 'wall_posts_notify';

SELECT 'updated_at trigger' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'wall_posts'::regclass AND tgname = 'wall_posts_updated_at';

-- Informational: how loud one post is. A circle of 200 writes 199 rows per
-- post, which is fine for a branch and worth knowing before it is not.
SELECT 'members notified per circle post' AS check,
       c.name AS circle,
       COUNT(p.id) FILTER (WHERE p.is_active) AS recipients,
       'INFO' AS status
FROM circles c
LEFT JOIN profiles p ON p.circle_id = c.id
GROUP BY c.name
ORDER BY recipients DESC;
