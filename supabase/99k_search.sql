-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — SEARCH
--
-- Run AFTER 99j_library_pdfs.sql. IDEMPOTENT. One extension, one index.
-- No table changes, no policy changes, no row data touched.
--
-- ⚠️ THIS FIXES EXACTLY ONE QUERY, AND THAT IS THE POINT.
--    `search_borrowers` (99i §2) is the ONLY server-side text search in the
--    whole app. Every other search box — books, circles, pockets, the two
--    member rosters, programs — filters in Dart over a list the device has
--    already loaded. That is deliberate: it costs no round trip, it is
--    instant per keystroke, and it keeps working with no signal.
--
-- WHY AN INDEX AND NOT A REWRITE
--    The function already reads:
--
--      WHERE om.full_name ILIKE '%' || btrim(p_query) || '%'
--
--    A LEADING % makes a B-tree index useless — it cannot seek to a prefix
--    that is not anchored, so Postgres falls back to reading every active
--    member and matching each one. A trigram GIN index indexes the three-
--    character shingles of the string instead, so an unanchored ILIKE becomes
--    an index lookup. The function body is already correct; it was only ever
--    missing the index underneath it. Nothing in the app changes.
--
-- ⚠️ TRIGRAMS NEED THREE CHARACTERS. `search_borrowers` accepts two, and a
--    two-character query cannot be answered from the index — it degrades to
--    the scan it does today. That is the right trade: two characters is a
--    deliberately loose search, and tightening the minimum to three would
--    break searching for a short name to save time nobody is losing yet.
--
-- NOT DONE HERE, ON PURPOSE: no trigram index on `books.title`. Book search is
-- client-side, so an index on it would be paid for on every write and read by
-- nothing. If the catalogue ever outgrows loading it whole, the line is
--   CREATE INDEX ... ON books USING GIN (title gin_trgm_ops);
-- and it belongs in the patch that moves that search to the server.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  TRIGRAMS
-- ═══════════════════════════════════════════════════════════════════════════

-- Ships with Supabase; the CREATE is a no-op when it is already there.
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- GIN over the trigrams of every member name. `gin_trgm_ops` is what teaches
-- the planner that an unanchored LIKE/ILIKE can use this index at all.
--
-- Not a partial index on `is_active`: the function filters on it, but a member
-- being deactivated would then have to be removed from the index on update,
-- and the table is small enough that the saving is theoretical.
CREATE INDEX IF NOT EXISTS idx_org_members_full_name_trgm
  ON org_members USING GIN (full_name gin_trgm_ops);

-- Keeps the planner's row estimates honest immediately rather than at the next
-- autovacuum, so the first search after this migration is already fast.
ANALYZE org_members;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'pg_trgm installed' AS check, extversion AS version,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_extension WHERE extname = 'pg_trgm'
GROUP BY extversion;

-- The index must exist AND be a GIN one. A B-tree here would be silently
-- useless for the query it was added for, which is the failure this catches.
SELECT 'full_name trigram index' AS check, i.indexname, am.amname AS kind,
       CASE WHEN am.amname = 'gin' THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_indexes i
JOIN pg_class c  ON c.relname = i.indexname
JOIN pg_am    am ON am.oid = c.relam
WHERE i.schemaname = 'public' AND i.indexname = 'idx_org_members_full_name_trgm';

-- The function is unchanged and still the only seam onto the roster.
SELECT 'search_borrowers still SECURITY DEFINER, not callable by anon'
         AS check,
       prosecdef AS security_definer,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       CASE WHEN prosecdef
             AND NOT has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'search_borrowers';

-- ⚠️ THE ONE THAT ACTUALLY MATTERS. Run this by hand and read the plan: it
--    must say "Bitmap Index Scan on idx_org_members_full_name_trgm". If it
--    says "Seq Scan on org_members", the index is not being used and this
--    migration bought nothing.
--
--    On a small table Postgres will legitimately prefer a seq scan because it
--    is genuinely cheaper — that is not a failure. To prove the index works,
--    force it: SET enable_seqscan = off; then run the EXPLAIN again.
--
-- EXPLAIN ANALYZE
-- SELECT om.id, om.full_name FROM org_members om
--  WHERE om.is_active AND om.full_name ILIKE '%ali%'
--  ORDER BY om.full_name LIMIT 25;
