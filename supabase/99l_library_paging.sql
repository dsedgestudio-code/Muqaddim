-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — LIBRARY COUNTS FOR A PAGINATED LOAN BOOK
--
-- Run AFTER 99k_search.sql. IDEMPOTENT. One view. No table or policy changes.
--
-- ⚠️ WHY THIS EXISTS. `book_loans` is a LEDGER: it gains a row on every issue
--    and never loses one, because the borrowing history is the record the
--    library wants. The app used to load the whole table and count it in Dart.
--    PostgREST caps a response at `db.max_rows` (1000) and TRUNCATES SILENTLY,
--    so past a thousand loans the librarian's totals were quietly wrong — no
--    error, just smaller numbers every month.
--
--    Now the list is paged 50 at a time, which makes counting it client-side
--    not merely truncated but obviously wrong: the first page would report
--    "4 overdue" because only four had loaded.
--
--    A count belongs where the rows are. This is one round trip for the whole
--    dashboard, and it is right no matter how much of the list is on screen.
--
-- WHY A VIEW AND NOT `.count()` PER FIGURE
--    Five figures would be five round trips on a dashboard that opens on every
--    tab switch. It also matches how the rest of this app already computes
--    headline numbers — `finance_health_score`, `aanat_collection_rate`,
--    `books_availability` are all views.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE VIEW
-- ═══════════════════════════════════════════════════════════════════════════

DROP VIEW IF EXISTS library_summary;
CREATE VIEW library_summary WITH (security_invoker = true) AS
SELECT
  (SELECT COUNT(*) FROM books)::int AS titles,

  -- Physical only. A PDF is stored as one copy to satisfy
  -- CHECK (total_copies >= 1), but it is not a copy on a shelf and counting it
  -- as one makes "total copies" mean two different things at once (99j).
  (SELECT COALESCE(SUM(total_copies), 0)
     FROM books WHERE format = 'physical')::int AS total_copies,

  -- Open loans. For a PDF this counts who has been given the file, which is
  -- the record the library wants; it just never reduces availability.
  (SELECT COUNT(*) FROM book_loans WHERE NOT is_returned)::int AS on_loan,

  (SELECT COUNT(*) FROM book_loans WHERE is_returned)::int AS returned,
  (SELECT COUNT(*) FROM book_loans)::int AS total_loans,

  -- Availability read straight from the view that already gets the PDF rule
  -- right, rather than repeating the CASE here and letting the two drift.
  (SELECT COALESCE(SUM(copies_available), 0)
     FROM books_availability WHERE format = 'physical')::int AS available,

  -- ⚠️ OVERDUE IS DECIDED BY THE SERVER'S CLOCK, NOT THE PHONE'S. The client
  --    computed this from `DateTime.now()`, so a device with a wrong date
  --    showed the wrong count — and every device could disagree.
  (SELECT COUNT(*) FROM book_loans
    WHERE NOT is_returned
      AND due_date IS NOT NULL
      AND due_date < CURRENT_DATE)::int AS overdue;

GRANT SELECT ON library_summary TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  INDEX FOR THE PAGED LIST AND THE OVERDUE FILTER
--
-- The list orders by `issued_at DESC` and pages with LIMIT/OFFSET; the overdue
-- drill-down filters on (is_returned, due_date). Without these, every page
-- sorts the whole table again.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE INDEX IF NOT EXISTS idx_book_loans_issued_at
  ON book_loans (issued_at DESC);

-- Partial: only OPEN loans can be overdue, and they are the small minority of
-- a mature loan book. Indexing the returned ones too would be most of the
-- table for a query that can never match them.
CREATE INDEX IF NOT EXISTS idx_book_loans_overdue
  ON book_loans (due_date)
  WHERE NOT is_returned AND due_date IS NOT NULL;

ANALYZE book_loans;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'library_summary exists' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.views
WHERE table_schema = 'public' AND table_name = 'library_summary';

-- security_invoker matters: without it the view runs as its owner and every
-- caller sees every loan, bypassing the RLS on book_loans.
SELECT 'library_summary respects RLS' AS check,
       c.reloptions::text AS options,
       CASE WHEN c.reloptions::text LIKE '%security_invoker=true%'
            THEN 'OK' ELSE 'FAIL — view would bypass RLS' END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relname = 'library_summary';

SELECT 'loan indexes' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN ('idx_book_loans_issued_at', 'idx_book_loans_overdue');

-- The figures must agree with the tables they came from. Expect one row, OK.
SELECT 'summary agrees with the tables' AS check,
       s.on_loan, s.returned, s.total_loans,
       CASE WHEN s.on_loan + s.returned = s.total_loans
            THEN 'OK' ELSE 'FAIL' END AS status
FROM library_summary s;
