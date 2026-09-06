-- ═══════════════════════════════════════════════════════════════════════════
-- 143 · THE LIBRARY BUCKET GETS ITS REAL NAME
--
-- Run AFTER 142. IDEMPOTENT. Renames the storage bucket `Library-books` to
-- `library-books`, which is what every policy, patch and client constant has
-- always said it was.
--
-- ── ⚠️ THE WHOLE LIBRARY UPLOAD PATH HAS BEEN DEAD SINCE IT WAS WRITTEN ────
-- This is bugv2.md SQL-01, its only CRITICAL. The bucket that exists is
-- `Library-books` — capital L, created 2026-08-24, two days before 99i wrote
-- the policies. Postgres and the storage API compare `bucket_id`
-- case-sensitively, so:
--
--   • all four policies in 99i §4 predicate on `bucket_id = 'library-books'`
--     and match a bucket that does not exist;
--   • `lib/core/storage.dart` uploads to `'library-books'` — cover upload,
--     PDF upload, PDF replace and PDF delete every one of them 404;
--   • `getPublicUrl` builds URLs against a bucket that is not there, so any
--     cover that somehow landed would 404 for every reader;
--   • 99i §4's own first check has been printing MISMATCH since the day it
--     was first run, and nobody read it.
--
-- Live state is exactly what that predicts: `books` has 0 rows and the bucket
-- holds 0 objects. The feature has never worked, so nothing depends on the
-- broken name.
--
-- ── AND IT FIXES A SECOND FINDING FOR FREE ─────────────────────────────────
-- bugv2.md SQL-02: `116_wipe_the_dummy_data.sql` refuses to run while any
-- storage object remains, and counts them with
-- `bucket_id IN ('avatars','library-books','rudad-reports','wall-images')`.
-- Because `library-books` did not exist, library objects were INVISIBLE to the
-- guard — it would report zero, print "Storage buckets are empty. Continuing."
-- and let the wipe proceed with the bucket full, which is precisely the
-- foreign-key failure the guard was written to prevent. `empty_storage_buckets
-- .mjs` iterates the same names and skipped the bucket too.
--
-- Both of those become correct the moment the bucket is named what they say.
-- No earlier patch is edited.
--
-- ── WHY RENAME RATHER THAN CHANGE THE FOUR POLICIES ────────────────────────
-- One UPDATE against one row, versus editing four policy predicates, a Dart
-- constant, a `.mjs` script and two sites in 116 — and every one of those is a
-- place the two spellings could drift apart again. The bucket is the outlier;
-- everything else already agrees.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE RENAME
--
-- ⚠️ GUARDED ON THE BUCKET BEING EMPTY. `storage.objects.bucket_id` references
-- this row, so renaming a bucket that held objects would either fail on the
-- foreign key or orphan every file in it depending on how the constraint is
-- declared. It holds zero today; if that is ever untrue this patch refuses
-- rather than finding out which.
-- ═══════════════════════════════════════════════════════════════════════════

DO $rename$
DECLARE
  v_old   INT;
  v_new   INT;
  v_files INT;
BEGIN
  SELECT COUNT(*) INTO v_old FROM storage.buckets WHERE id = 'Library-books';
  SELECT COUNT(*) INTO v_new FROM storage.buckets WHERE id = 'library-books';

  IF v_new = 1 AND v_old = 0 THEN
    RAISE NOTICE 'SKIP §1 already renamed — nothing to do';
    RETURN;
  END IF;

  IF v_old = 0 THEN
    RAISE NOTICE 'SKIP §1 no bucket named Library-books on this project';
    RETURN;
  END IF;

  IF v_new = 1 THEN
    RAISE NOTICE 'FAIL §1 both spellings exist — merge them by hand, not here';
    RETURN;
  END IF;

  SELECT COUNT(*) INTO v_files FROM storage.objects
   WHERE bucket_id = 'Library-books';
  IF v_files > 0 THEN
    RAISE NOTICE 'FAIL §1 the bucket holds % object(s); move them first', v_files;
    RETURN;
  END IF;

  UPDATE storage.buckets
     SET id = 'library-books', name = 'library-books'
   WHERE id = 'Library-books';

  RAISE NOTICE 'OK   §1 renamed Library-books to library-books';
END
$rename$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
--
-- ⚠️ THE CHECK IS THAT THE POLICIES NOW MATCH A REAL BUCKET, not merely that
-- an UPDATE ran. The original defect was four policies pointing at nothing,
-- and an UPDATE that renamed the row to some third spelling would satisfy a
-- naive check while leaving the feature exactly as dead.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 the bucket is lowercase, and the old name is gone' AS check,
       CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id='library-books')
             AND NOT EXISTS (SELECT 1 FROM storage.buckets WHERE id='Library-books')
            THEN 'OK' ELSE 'FAIL' END AS status;

-- 99i §4's own check, restated: the name the policies predicate on must be a
-- bucket that exists.
SELECT '§2 every library policy now names a bucket that exists' AS check,
       COUNT(*) AS policies,
       CASE WHEN COUNT(*) > 0 AND bool_and(
              EXISTS (SELECT 1 FROM storage.buckets b
                       WHERE p.qual LIKE '%' || b.id || '%'
                          OR p.with_check LIKE '%' || b.id || '%'))
            THEN 'OK' ELSE 'FAIL — a policy still points at nothing' END AS status
FROM pg_policies p
WHERE p.schemaname = 'storage' AND p.tablename = 'objects'
  AND p.policyname LIKE 'library%';

SELECT '§2 no object was stranded by the rename' AS check,
       COUNT(*) AS orphans,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM storage.objects o
WHERE NOT EXISTS (SELECT 1 FROM storage.buckets b WHERE b.id = o.bucket_id);

-- ⚠️ SQL-02's GUARD, CHECKED DIRECTLY. 116 counts objects in four named
-- buckets; all four must exist or the guard is blind to one of them again.
SELECT '§2 116''s wipe guard can see all four buckets' AS check,
       string_agg(n, ', ' ORDER BY n) FILTER (
         WHERE NOT EXISTS (SELECT 1 FROM storage.buckets b WHERE b.id = n)
       ) AS missing,
       CASE WHEN COUNT(*) FILTER (
              WHERE NOT EXISTS (SELECT 1 FROM storage.buckets b WHERE b.id = n)
            ) = 0 THEN 'OK' ELSE 'FAIL — the guard is still blind' END AS status
FROM unnest(ARRAY['avatars','library-books','rudad-reports','wall-images']) AS n;
