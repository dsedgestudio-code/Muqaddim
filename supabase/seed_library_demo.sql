-- ═══════════════════════════════════════════════════════════════════════════
-- SEED — DEMO BOOKS, SO THE LIBRARY CAN BE LOOKED AT
--
-- ⚠️ NOT A PATCH. Do not add it to the patch order, do not replay it as part
--    of a migration, and do not leave it applied. It exists so the catalogue
--    has something in it while the design is being judged.
--
--    `diagnose_wall.sql` was mistaken for a patch once. This one says so at
--    the top for the same reason.
--
-- RUN AFTER 103. Before that the catalogue is invisible to everyone but the
-- Library In-Charge, so seeding it proves nothing.
--
-- ── UNDO — ONE LINE, AND IT TAKES NOTHING ELSE ────────────────────────────
--
--     DELETE FROM books WHERE description LIKE '[demo]%';
--
-- Every row below is tagged in `description`, so the cleanup cannot catch a
-- real book by accident. `book_loans` is ON DELETE CASCADE from `books`, so a
-- demo loan goes with its demo book and no real borrowing record is touched.
--
-- ── WHY THESE SEVEN ───────────────────────────────────────────────────────
--
-- Not a tidy sample. They are chosen to break the layout if it can be broken:
-- a title long enough to wrap, Urdu and Arabic beside Latin, a book with no
-- author, one with every copy lent out, and a PDF whose file was never
-- uploaded. The states you would not have thought to try are the ones worth
-- putting on the screen.
--
-- The two `pdf_url`s point at example.org and will not open. That is
-- deliberate: this seeds the CATALOGUE, not a library of real files, and
-- nothing here should look like the organisation is hosting a book it has no
-- right to host.
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO books (title, author, format, pdf_url, total_copies, description)
VALUES
  ('Riyad as-Salihin', 'Imam an-Nawawi', 'pdf',
   'https://example.org/riyad.pdf', 1, '[demo] seed'),

  -- Urdu. Renders as empty boxes on any build without the NotoNaskhArabic
  -- fallback in `theme.dart` — which is exactly how that bug was found.
  ('تفسیر ابن کثیر — جلد اول', 'ابن کثیر', 'pdf',
   'https://example.org/tafsir.pdf', 1, '[demo] seed'),

  -- Long enough to wrap two lines. `AppCard(titleMaxLines: 2)` exists for it.
  ('The Sealed Nectar: Biography of the Noble Prophet, peace be upon him',
   'Safi-ur-Rahman al-Mubarakpuri', 'physical', NULL, 3, '[demo] seed'),

  ('Fortress of the Muslim', NULL, 'pdf',
   'https://example.org/hisnul.pdf', 1, '[demo] seed'),

  -- Every copy out — the row that must still say so clearly.
  ('ACCA F3 — Financial Accounting', 'Study text', 'physical', NULL, 2,
   '[demo] seed'),

  -- A PDF with no file. A legitimate state: the row is created before the
  -- upload, because the object is named after the book id.
  ('Islami Jamiyat Talaba — Dastoor', NULL, 'pdf', NULL, 1, '[demo] seed'),

  ('Sahih al-Bukhari', 'Muhammad al-Bukhari', 'physical', NULL, 5,
   '[demo] seed')
ON CONFLICT DO NOTHING;


-- ── Lend out both ACCA copies, so one row shows the fully-loaned state ─────
--
-- `book_loans` needs a real `issued_by`, so this borrows the caller's own id
-- rather than inventing one. Run it while signed in as the Library In-Charge;
-- `book_loans` policies will refuse it otherwise, which is correct.
INSERT INTO book_loans (book_id, borrower_type, borrower_id, borrower_name,
                        issued_by, due_date, notes)
SELECT b.id, 'profile', auth.uid(), 'Demo borrower ' || g,
       auth.uid(), CURRENT_DATE + 14, '[demo] seed'
FROM books b, generate_series(1, 2) AS g
WHERE b.title = 'ACCA F3 — Financial Accounting'
  AND b.description LIKE '[demo]%'
  AND auth.uid() IS NOT NULL
ON CONFLICT DO NOTHING;


-- ── One copy of The Sealed Nectar out, so it reads "2 of 3" ────────────────
INSERT INTO book_loans (book_id, borrower_type, borrower_id, borrower_name,
                        issued_by, due_date, notes)
SELECT b.id, 'profile', auth.uid(), 'Demo borrower',
       auth.uid(), CURRENT_DATE + 14, '[demo] seed'
FROM books b
WHERE b.title LIKE 'The Sealed Nectar%'
  AND b.description LIKE '[demo]%'
  AND auth.uid() IS NOT NULL
ON CONFLICT DO NOTHING;


-- ═══════════════════════════════════════════════════════════════════════════
-- SEEING THE GUEST DASHBOARD
--
-- The honest way is to register a new account and take the third door in
-- onboarding — that exercises `become_guest()` and the routing at the same
-- time, which is what actually needs testing.
--
-- If you want to flip an EXISTING throwaway account instead, `role` is a
-- guarded column, so a plain UPDATE raises P0001. This is the same escape
-- hatch the RPCs use, and it is commented out on purpose.
--
--   SELECT set_config('muqaddim.privileged_op', 'on', true);
--   UPDATE profiles SET role = 'guest' WHERE id = '<the throwaway profile id>';
--   SELECT set_config('muqaddim.privileged_op', 'off', true);
--
-- ⚠️ Never on your own account, and never on a real member's. Both directions
--    of that switch bypass `assign_role()`, which is the one place role
--    changes are supposed to be reasoned about.
--
-- To put them back:  UPDATE ... SET role = 'member' ...  wrapped the same way.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'demo books present' AS check,
       COUNT(*) AS seeded,
       CASE WHEN COUNT(*) = 7 THEN 'OK' ELSE 'FAIL' END AS status
FROM books WHERE description LIKE '[demo]%';

-- The whole point of the seed: an ordinary member can now see them. Run this
-- signed in as a MEMBER, not as the Library In-Charge. Expect 7.
SELECT 'a member can see the catalogue' AS check,
       COUNT(*) AS visible_rows,
       CASE WHEN COUNT(*) >= 7 THEN 'OK'
            ELSE 'FAIL — 103 §3 did not take' END AS status
FROM books_availability;

-- Availability reads correctly per format: the ACCA book has no copies left,
-- and no PDF is ever reduced by being lent.
SELECT 'availability per format' AS check,
       title, format, total_copies, copies_on_loan, copies_available,
       CASE WHEN format = 'pdf' AND copies_available < total_copies
            THEN 'FAIL — a PDF was decremented'
            WHEN copies_available < 0 THEN 'FAIL — negative'
            ELSE 'OK' END AS status
FROM books_availability
WHERE description LIKE '[demo]%'
ORDER BY title;
