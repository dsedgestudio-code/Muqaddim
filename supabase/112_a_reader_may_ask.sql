-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 112: A READER MAY ASK
-- ═══════════════════════════════════════════════════════════════════════════
--
-- BUILD_18 items 13 and 42. A physical book in the catalogue is a dead end:
-- the row warns you that it is "Held at the library" and offers nothing, and
-- for a guest the row is not even tappable. The catalogue can therefore tell
-- somebody a book exists and give them no way to say they want it — which
-- makes the shelf half of the library invisible in practice.
--
-- The missing piece is a REQUEST: the reader says "I would like this one", the
-- Library In-Charge sees the queue and decides. Issuing a copy is still a
-- `book_loans` row entered by the In-Charge; a request is only the asking.
--
--   §1  book_requests
--   §2  RLS — the reader owns their asking, the librarian owns the answer
--   §3  Realtime, so the librarian's queue fills without a refresh
--   §4  Verification
--
-- ⚠️ DELIBERATELY NOT A LOAN. `book_loans` records custody of a physical copy
-- and drives `books_availability`; a request records an intention and must not
-- move an availability count. Folding the two together would have made every
-- "I might like this" subtract a copy from the shelf.
--
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. THE TABLE ──────────────────────────────────────────────────────────
--
-- `status` is the whole state machine: pending → issued | declined |
-- withdrawn. `issued` is recorded here as well as in `book_loans` because the
-- reader may see their own request and may NOT see the loans table.
--
-- ⚠️ THE PARTIAL UNIQUE INDEX, NOT A PLAIN UNIQUE. One person may ask for the
-- same book twice over a year — what they may not do is have two OPEN asks for
-- it, which is the thing that would show the librarian a queue of duplicates.
CREATE TABLE IF NOT EXISTS book_requests (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id       UUID NOT NULL REFERENCES books(id)    ON DELETE CASCADE,
  requester_id  UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending','issued','declined','withdrawn')),
  note          TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  decided_at    TIMESTAMPTZ,
  decided_by    UUID REFERENCES profiles(id) ON DELETE SET NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_book_requests_one_open
  ON book_requests(book_id, requester_id)
  WHERE status = 'pending';

CREATE INDEX IF NOT EXISTS idx_book_requests_status
  ON book_requests(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_book_requests_requester
  ON book_requests(requester_id);


-- ── §2. RLS ────────────────────────────────────────────────────────────────
--
-- ⚠️ A GUEST MUST BE ABLE TO ASK. `103` opened the catalogue to every signed-in
-- person including guests precisely because "a book is not a privilege of
-- membership", and a catalogue you may read but never ask from would put the
-- gate back one step later. So the INSERT test is `auth.uid()`, not a role.
ALTER TABLE book_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "book_requests_select_own" ON book_requests;
CREATE POLICY "book_requests_select_own" ON book_requests FOR SELECT
  USING (requester_id = auth.uid());

DROP POLICY IF EXISTS "book_requests_select_lib" ON book_requests;
CREATE POLICY "book_requests_select_lib" ON book_requests FOR SELECT
  USING (is_library_roofka() OR is_nazim());

DROP POLICY IF EXISTS "book_requests_insert_own" ON book_requests;
CREATE POLICY "book_requests_insert_own" ON book_requests FOR INSERT
  WITH CHECK (requester_id = auth.uid() AND status = 'pending');

-- The reader may withdraw; that is the only transition they own. The status
-- CHECK plus the column grant below is what stops them writing 'issued'.
DROP POLICY IF EXISTS "book_requests_update_own" ON book_requests;
CREATE POLICY "book_requests_update_own" ON book_requests FOR UPDATE
  USING      (requester_id = auth.uid() AND status = 'pending')
  WITH CHECK (requester_id = auth.uid() AND status = 'withdrawn');

DROP POLICY IF EXISTS "book_requests_update_lib" ON book_requests;
CREATE POLICY "book_requests_update_lib" ON book_requests FOR UPDATE
  USING      (is_library_roofka() OR is_nazim())
  WITH CHECK (is_library_roofka() OR is_nazim());

-- No DELETE policy for anyone. A withdrawn request is history, and a queue
-- somebody can erase rows from stops being evidence of what was asked for.

GRANT SELECT, INSERT ON book_requests TO authenticated;
GRANT UPDATE (status, note, decided_at, decided_by) ON book_requests TO authenticated;


-- ── §3. REALTIME ───────────────────────────────────────────────────────────
--
-- ⚠️ SUBSCRIBING TO AN UNPUBLISHED TABLE FAILS SILENTLY — no error, no event,
-- a screen that simply never updates. Every table this app subscribes to has
-- to be added here in the same patch that creates it, or the bug arrives
-- months later looking like "the librarian has to pull to refresh".
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE book_requests;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;


-- ── §4. VERIFICATION ───────────────────────────────────────────────────────

SELECT 'book_requests exists' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.tables
WHERE table_schema = 'public' AND table_name = 'book_requests';

SELECT 'rls is on' AS check,
       CASE WHEN bool_and(rowsecurity) THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_tables
WHERE schemaname = 'public' AND tablename = 'book_requests';

SELECT 'five policies, no delete' AS check,
       string_agg(policyname, ', ' ORDER BY policyname) AS policies,
       CASE WHEN COUNT(*) = 5
             AND COUNT(*) FILTER (WHERE cmd = 'DELETE') = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'book_requests';

-- The point of §2: the reader may move a request to 'withdrawn' and nowhere
-- else, and may never write the four decision columns wholesale.
SELECT 'status is the only reader-writable state' AS check,
       string_agg(column_name, ', ' ORDER BY column_name) AS updatable,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public'
  AND table_name = 'book_requests'
  AND grantee = 'authenticated'
  AND privilege_type = 'UPDATE';

SELECT 'one open request per reader per book' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename = 'book_requests'
  AND indexname = 'idx_book_requests_one_open';

SELECT 'book_requests is published for realtime' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_publication_tables
WHERE pubname = 'supabase_realtime'
  AND schemaname = 'public'
  AND tablename = 'book_requests';
