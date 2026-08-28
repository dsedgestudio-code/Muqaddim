-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — LIBRARY + STORAGE
--
-- Run AFTER 99h_rudad_jobs.sql. IDEMPOTENT. One column, one function, and the
-- storage policies for the two buckets. No row data touched.
--
-- ⚠️ CHECK YOUR BUCKET IDS. §3 assumes they are `library-books` and
--    `rudad-reports`. §4's first query prints what actually exists — if the ids
--    differ, change the two constants at the top of §3 and re-run. A policy on
--    a bucket that does not exist is silent: uploads fail with "new row
--    violates row-level security" and nothing says why.
--
-- THREE GAPS
--
--   §1  BOOKS HAVE NO COVER. The public `library-books` bucket has nowhere to
--       be referenced from.
--
--   §2  THE LIBRARIAN CANNOT SEE MEMBERS. Every `om_select_*` policy is scoped
--       to Nazim or an In-Charge — none includes `is_library_roofka()`, so the
--       Issue Book borrower search returns an empty list.
--
--       Fixed with a SEARCH FUNCTION, not a policy. BUILD_12 is explicit: "The
--       ONLY place members appear to the librarian is in the Borrower search."
--       A SELECT policy would hand them the whole roster — phones, addresses,
--       ranks, which circle everyone belongs to. `search_borrowers()` returns
--       three columns and requires a query string, which is exactly the access
--       issuing a book needs and nothing beyond it.
--
--   §3  STORAGE HAS NO POLICIES. Buckets exist; `storage.objects` is RLS-on
--       and deny-all by default, so every upload fails until these are written.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  BOOK COVERS
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE books ADD COLUMN IF NOT EXISTS cover_url TEXT;

-- `books_availability` is what every library screen reads, so a column the
-- view does not carry is a column the app cannot see. Recreated rather than
-- replaced — CREATE OR REPLACE VIEW cannot add a column mid-list.
DROP VIEW IF EXISTS books_availability;
CREATE VIEW books_availability WITH (security_invoker = true) AS
SELECT b.id, b.title, b.author, b.total_copies, b.description, b.cover_url,
       b.created_at, b.updated_at,
       COUNT(bl.id) FILTER (WHERE NOT bl.is_returned)::int AS copies_on_loan,
       (b.total_copies - COUNT(bl.id) FILTER (WHERE NOT bl.is_returned))::int
         AS copies_available
FROM books b LEFT JOIN book_loans bl ON bl.book_id = b.id
GROUP BY b.id;

GRANT SELECT ON books_availability TO anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  BORROWER SEARCH
-- ═══════════════════════════════════════════════════════════════════════════

-- Find someone to issue a book to, by name.
--
-- Returns id, type and name. Nothing else — no phone, no address, no rank, no
-- circle or pocket. The librarian has no business knowing the organisation's
-- structure, and this is the one seam where they touch its people.
--
-- Searches BOTH member types (BUILD_12: "Searches across ALL org_members"),
-- and handles `profile_id IS NULL` by simply not caring: `borrower_type` is
-- 'org_member' either way, because the loan is to the person on the roster
-- whether or not they ever installed the app.
--
-- A minimum query length, not an empty-string listing: without it a blank
-- search is `SELECT * FROM org_members` with extra steps, and the whole point
-- is that the librarian cannot enumerate the roster.
CREATE OR REPLACE FUNCTION search_borrowers(p_query TEXT)
RETURNS TABLE (borrower_id UUID, borrower_type TEXT, borrower_name TEXT) AS $$
  SELECT om.id, 'org_member'::text, om.full_name
    FROM org_members om
   WHERE (is_library_roofka() OR is_nazim())
     AND length(btrim(p_query)) >= 2
     AND om.is_active
     AND om.full_name ILIKE '%' || btrim(p_query) || '%'
   ORDER BY om.full_name
   LIMIT 25;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION search_borrowers(TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION search_borrowers(TEXT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  STORAGE
--
-- `storage.objects` has RLS on and no policies of its own, which is DENY ALL.
-- Buckets existing is not the same as being writable.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── library-books — PUBLIC ────────────────────────────────────────────────
-- Covers are shown to anyone who can see the catalogue, and a public bucket
-- serves them without a signed URL per image. Nothing private goes here: a
-- book cover is a book cover.
DROP POLICY IF EXISTS "library_books_read"   ON storage.objects;
DROP POLICY IF EXISTS "library_books_write"  ON storage.objects;
DROP POLICY IF EXISTS "library_books_update" ON storage.objects;
DROP POLICY IF EXISTS "library_books_delete" ON storage.objects;

CREATE POLICY "library_books_read" ON storage.objects FOR SELECT
  USING (bucket_id = 'library-books');

CREATE POLICY "library_books_write" ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'library-books'
              AND (is_library_roofka() OR is_nazim()));

CREATE POLICY "library_books_update" ON storage.objects FOR UPDATE
  USING (bucket_id = 'library-books'
         AND (is_library_roofka() OR is_nazim()));

CREATE POLICY "library_books_delete" ON storage.objects FOR DELETE
  USING (bucket_id = 'library-books'
         AND (is_library_roofka() OR is_nazim()));

-- ── rudad-reports — PRIVATE ───────────────────────────────────────────────
-- A yearly Rudad PDF is an internal record. Read is the Nazim plus whoever
-- filed it; nobody else, and never anonymously.
--
-- Ownership is by path: reports are stored as `<uid>/<year>-<type>.pdf`, so
-- the first path segment IS the submitter. `storage.foldername()` splits it,
-- which is Supabase's own idiom for per-user folders and avoids a join back
-- into rudad_reports on every object read.
DROP POLICY IF EXISTS "rudad_reports_read"   ON storage.objects;
DROP POLICY IF EXISTS "rudad_reports_write"  ON storage.objects;
DROP POLICY IF EXISTS "rudad_reports_delete" ON storage.objects;

CREATE POLICY "rudad_reports_read" ON storage.objects FOR SELECT
  USING (bucket_id = 'rudad-reports'
         AND (is_nazim()
              OR (storage.foldername(name))[1] = auth.uid()::text));

CREATE POLICY "rudad_reports_write" ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'rudad-reports'
              AND (storage.foldername(name))[1] = auth.uid()::text);

-- Only the Nazim removes a filed report's PDF, and only in the same
-- circumstances they would reopen a month.
CREATE POLICY "rudad_reports_delete" ON storage.objects FOR DELETE
  USING (bucket_id = 'rudad-reports' AND is_nazim());


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ READ THIS ONE FIRST. If the ids are not `library-books` and
-- `rudad-reports`, the policies in §3 are attached to buckets that do not
-- exist and every upload will fail with an RLS error.
SELECT id AS bucket_id, name, public,
       CASE WHEN id IN ('library-books', 'rudad-reports')
            THEN 'OK — matches the policies'
            ELSE 'MISMATCH — edit §3 to use this id' END AS status
FROM storage.buckets
ORDER BY id;

SELECT 'library-books is public' AS check,
       CASE WHEN (SELECT public FROM storage.buckets WHERE id = 'library-books')
            THEN 'OK' ELSE 'FAIL — covers will not load' END AS status;

SELECT 'rudad-reports is private' AS check,
       CASE WHEN NOT COALESCE(
              (SELECT public FROM storage.buckets WHERE id = 'rudad-reports'), TRUE)
            THEN 'OK' ELSE 'FAIL — reports would be world-readable' END AS status;

SELECT 'books.cover_url' AS check,
       CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
         WHERE table_schema='public' AND table_name='books_availability'
           AND column_name='cover_url') THEN 'OK' ELSE 'FAIL' END AS status;

SELECT proname, prosecdef AS security_definer,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       has_function_privilege('anon', oid, 'EXECUTE')          AS anon_may_call,
       CASE WHEN prosecdef
             AND has_function_privilege('authenticated', oid, 'EXECUTE')
             AND NOT has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'search_borrowers';

-- Seven storage policies: 4 for library-books, 3 for rudad-reports.
SELECT 'storage policies' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 7 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'storage' AND tablename = 'objects'
  AND policyname LIKE ANY (ARRAY['library_books_%', 'rudad_reports_%']);

-- The librarian must STILL have no direct read of org_members — the search
-- function is the only seam. Expect zero rows.
SELECT policyname, 'FAIL — librarian can read the roster directly' AS status
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'org_members'
  AND cmd = 'SELECT'
  AND qual LIKE '%is_library_roofka%';
