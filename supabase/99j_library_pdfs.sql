-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — PDF BOOKS
--
-- Run AFTER 99i_library.sql. IDEMPOTENT. Two columns and one rebuilt view.
-- No storage changes, no policy changes, no row data touched.
--
-- ⚠️ NO NEW BUCKET, AND THAT IS DELIBERATE.
--    PDFs go in `library-books`, the PUBLIC bucket the covers already use, and
--    its existing policies already say exactly the right thing: anyone may
--    read, only the librarian and Nazim may write.
--
--    A private bucket with signed links exists to ENFORCE AN ACCESS RULE.
--    Confirmed with the product owner on 2026-08-26 that there is no such rule
--    — every member should be able to get a book — so the machinery to enforce
--    one would be cost with nothing behind it. A public URL is also stable,
--    cacheable and never expires, which is what makes a lent PDF easy to send.
--
--    The one mitigation kept: object names carry a random suffix
--    (`<book_id>-a7f3c9.pdf`, chosen client-side), so the library cannot be
--    scraped by walking book ids. Public to anyone given the link; not
--    enumerable by a stranger.
--
-- ⚠️ ANYTHING PUT HERE IS WORLD-READABLE. Only material the organisation is
--    happy to distribute belongs in this bucket.
--
-- WHY A FORMAT COLUMN RATHER THAN A SECOND TABLE
--    A PDF is a book: it has a title, an author, a description, and it gets
--    lent to people. The only thing that differs is scarcity — and that is one
--    branch in one view, not a parallel table with a parallel loan history.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  FORMAT
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE books ADD COLUMN IF NOT EXISTS format TEXT;
UPDATE books SET format = 'physical' WHERE format IS NULL;
ALTER TABLE books ALTER COLUMN format SET DEFAULT 'physical';
ALTER TABLE books ALTER COLUMN format SET NOT NULL;

ALTER TABLE books DROP CONSTRAINT IF EXISTS books_format_check;
ALTER TABLE books ADD  CONSTRAINT books_format_check
  CHECK (format IN ('physical', 'pdf'));

-- Public URL of the file in `library-books`. Null for a physical book, and
-- null for a PDF whose file has not been uploaded yet — the row is created
-- before the upload, because the object is named after the book id.
ALTER TABLE books ADD COLUMN IF NOT EXISTS pdf_url TEXT;

-- A PDF without a file is a catalogue entry nobody can open. Not a CHECK,
-- because the row legitimately exists in that state for the moment between
-- insert and upload — the app warns instead.
CREATE INDEX IF NOT EXISTS idx_books_format ON books(format);


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  AVAILABILITY, WITH SCARCITY ONLY WHERE IT EXISTS
--
-- ⚠️ THE ONE REAL CHANGE. `copies_available` subtracts open loans, which is
--    correct for a shelf and nonsense for a file: lend the same PDF to six
--    people and a physical calculation reports MINUS FIVE copies available.
--
--    So a PDF's availability is simply its `total_copies` — never reduced. Its
--    `copies_on_loan` still counts, because who has been given it is exactly
--    the record the library wants; it just does not subtract from anything.
-- ═══════════════════════════════════════════════════════════════════════════

DROP VIEW IF EXISTS books_availability;
CREATE VIEW books_availability WITH (security_invoker = true) AS
SELECT
  b.id, b.title, b.author, b.total_copies, b.description, b.cover_url,
  b.format, b.pdf_url, b.created_at, b.updated_at,
  COUNT(bl.id) FILTER (WHERE NOT bl.is_returned)::int AS copies_on_loan,
  CASE
    WHEN b.format = 'pdf' THEN b.total_copies
    ELSE b.total_copies - COUNT(bl.id) FILTER (WHERE NOT bl.is_returned)
  END::int AS copies_available
FROM books b
LEFT JOIN book_loans bl ON bl.book_id = b.id
GROUP BY b.id;

GRANT SELECT ON books_availability TO anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'books.format' AS check, column_name, is_nullable, column_default,
       CASE WHEN is_nullable = 'NO' AND column_default LIKE '%physical%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'books' AND column_name = 'format';

-- Every existing book became physical. Expect zero in the third column.
SELECT 'existing books are physical' AS check,
       COUNT(*) FILTER (WHERE format = 'physical') AS physical,
       COUNT(*) FILTER (WHERE format = 'pdf')      AS pdf,
       COUNT(*) FILTER (WHERE format NOT IN ('physical','pdf')) AS invalid,
       CASE WHEN COUNT(*) FILTER (WHERE format NOT IN ('physical','pdf')) = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM books;

-- The view must expose both new columns, or the app cannot see them.
SELECT 'books_availability carries format and pdf_url' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'books_availability'
  AND column_name IN ('format', 'pdf_url');

-- No book may report negative availability. This is what the CASE above
-- prevents, and the check that would catch it coming back.
SELECT 'no negative availability' AS check,
       COUNT(*) AS bad_rows,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM books_availability WHERE copies_available < 0;

-- A PDF lent to several people still reports every copy available. Zero rows
-- until PDFs exist; informational after that.
SELECT title, copies_on_loan, copies_available,
       CASE WHEN copies_available = total_copies
            THEN 'OK — scarcity not applied' ELSE 'FAIL' END AS status
FROM books_availability
WHERE format = 'pdf'
ORDER BY title;

-- Storage is untouched: the covers bucket already permits exactly what PDFs
-- need. Expect the four library_books_* policies from 99i, unchanged.
SELECT 'library-books policies unchanged' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'storage' AND tablename = 'objects'
  AND policyname LIKE 'library_books_%';
