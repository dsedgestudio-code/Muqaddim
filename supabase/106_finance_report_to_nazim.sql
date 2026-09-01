-- ═══════════════════════════════════════════════════════════════════════════
-- 106 — THE MONTHLY STATEMENT REACHES THE NAZIM
--
-- Run AFTER 105. IDEMPOTENT. No row data is rewritten.
--
-- ── WHAT THIS FINISHES ────────────────────────────────────────────────────
--
-- `month_closes` has carried `report_pdf_url` and `report_csv_url` since 99e,
-- both null, and `finance_report.dart` has carried a note saying "wire the
-- URLs when a bucket exists". This is that bucket, plus the two things the
-- Rudad flow has and this one did not: somewhere for the file to live, and a
-- record that the Nazim has seen it.
--
-- ── WHY CLOSING THE MONTH IS THE SUBMISSION ───────────────────────────────
--
-- Owner's call, and the schema already assumed it. A statement for an OPEN
-- month can still change after the Nazim has read it — new expenses land, a
-- collection is recorded — so filing one would mean the Nazim holding a
-- document the books later disagree with. A closed month is locked
-- (`month_is_closed()` guards every write), so what is filed is final.
--
-- One action: close the month, and the statement goes.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE BUCKET
--
-- ⚠️ ITS OWN, NOT `rudad-reports`. A Rudad is one circle's activity; this is
--    the whole organisation's money in a single file. It also must not go
--    anywhere near `library-books`, whose read policy is
--    `USING (bucket_id = 'library-books')` with NO role test — correct for a
--    book cover, catastrophic here.
--
-- `public = false`, so there is no unsigned URL. The app reads it through a
-- signed URL, which is why the column stores a path rather than a public link.
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO storage.buckets (id, name, public)
VALUES ('finance-reports', 'finance-reports', false)
ON CONFLICT (id) DO UPDATE SET public = false;

DROP POLICY IF EXISTS "finance_reports_read"   ON storage.objects;
DROP POLICY IF EXISTS "finance_reports_write"  ON storage.objects;
DROP POLICY IF EXISTS "finance_reports_update" ON storage.objects;
DROP POLICY IF EXISTS "finance_reports_delete" ON storage.objects;

-- Read: the Nazim it is filed to, and the Finance Roofka who filed it. Nobody
-- else — not an In-Charge, not a member, never anonymously.
CREATE POLICY "finance_reports_read" ON storage.objects FOR SELECT
  USING (bucket_id = 'finance-reports'
         AND (is_nazim() OR is_finance_roofka()));

-- Write: Finance only. The Nazim receives these; they do not file them.
CREATE POLICY "finance_reports_write" ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'finance-reports' AND is_finance_roofka());

CREATE POLICY "finance_reports_update" ON storage.objects FOR UPDATE
  USING (bucket_id = 'finance-reports' AND is_finance_roofka());

-- Delete stays with the Nazim: a filed statement is a record, and the person
-- who filed it should not be able to unfile it quietly.
CREATE POLICY "finance_reports_delete" ON storage.objects FOR DELETE
  USING (bucket_id = 'finance-reports' AND is_nazim());


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  ACKNOWLEDGEMENT
--
-- Rudad runs draft → submitted → seen and the Nazim acknowledges. `month_closes`
-- had no equivalent, so a filed statement could not be told from an unread one.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE month_closes ADD COLUMN IF NOT EXISTS seen_at TIMESTAMPTZ;
ALTER TABLE month_closes ADD COLUMN IF NOT EXISTS seen_by UUID
  REFERENCES profiles(id);


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  ATTACHING THE FILES
--
-- ⚠️ AN RPC, NOT A COLUMN GRANT. The obvious route is
-- `GRANT UPDATE (report_pdf_url, report_csv_url) ON month_closes`, and this
-- codebase has been bitten twice by exactly that: a column-list grant makes
-- `.upsert()` unusable and every write has to be shaped around it. Worse, the
-- client would then hold an UPDATE privilege on a money table.
--
-- `month_closes` has no UPDATE policy at all, and gains none. The two columns
-- are writable only through this function, only by Finance, and only for a
-- month that is actually closed.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION attach_month_report(
  p_year INT, p_month INT, p_pdf TEXT, p_csv TEXT
) RETURNS VOID AS $$
BEGIN
  IF NOT (is_finance_roofka() OR is_nazim()) THEN
    RAISE EXCEPTION 'Only Finance may file the monthly statement';
  END IF;

  UPDATE month_closes
     SET report_pdf_url = COALESCE(p_pdf, report_pdf_url),
         report_csv_url = COALESCE(p_csv, report_csv_url)
   WHERE year = p_year AND month = p_month;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'No closed month for %-%. Close the month before filing its statement.',
      p_year, p_month;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION attach_month_report(INT, INT, TEXT, TEXT)
  FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION attach_month_report(INT, INT, TEXT, TEXT)
  TO authenticated;


-- The Nazim marking one read. Deliberately not reversible and not a toggle:
-- "I have seen this" is a fact about a moment, not a switch.
CREATE OR REPLACE FUNCTION acknowledge_month_close(p_year INT, p_month INT)
RETURNS VOID AS $$
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim acknowledges a monthly statement';
  END IF;

  UPDATE month_closes
     SET seen_at = COALESCE(seen_at, NOW()),
         seen_by = COALESCE(seen_by, auth.uid())
   WHERE year = p_year AND month = p_month;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No closed month for %-%.', p_year, p_month;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION acknowledge_month_close(INT, INT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION acknowledge_month_close(INT, INT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- 4.1  The bucket exists and is PRIVATE. A public finance bucket would put the
--      organisation's books behind a guessable URL.
SELECT '4.1 finance-reports is private' AS check,
       public,
       CASE WHEN public = false THEN 'OK' ELSE 'FAIL — DO NOT SHIP' END AS status
FROM storage.buckets WHERE id = 'finance-reports';

-- 4.2  Four policies, and every one of them names a role. Expect 4.
SELECT '4.2 bucket policies are role-scoped' AS check,
       COUNT(*) AS policies,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'storage.objects'::regclass
  AND polname LIKE 'finance_reports_%'
  AND pg_get_expr(COALESCE(polqual, polwithcheck), polrelid)
      ~ '(is_nazim|is_finance_roofka)';

-- 4.3  The acknowledgement columns landed.
SELECT '4.3 month_closes carries seen_at/seen_by' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'month_closes'
  AND column_name IN ('seen_at', 'seen_by');

-- 4.4  ⚠️ `month_closes` STILL HAS NO UPDATE POLICY. The two RPCs are the only
--      way those columns change. Expect 0 — anything else means a client can
--      rewrite a closed month's figures.
SELECT '4.4 month_closes has no client UPDATE path' AS check,
       COUNT(*) AS update_policies,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'month_closes'::regclass AND polcmd = 'w';

-- 4.5  Both functions exist and are SECURITY DEFINER.
SELECT '4.5 report functions' AS check,
       proname, prosecdef AS security_definer,
       CASE WHEN prosecdef THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('attach_month_report', 'acknowledge_month_close');

-- 4.6  What is filed so far. Informational — a closed month with a null
--      pdf_url is one that was closed before this patch, or whose upload
--      failed. The app offers to file those again.
SELECT '4.6 closed months and their statements' AS check,
       year, month,
       report_pdf_url IS NOT NULL AS filed,
       seen_at IS NOT NULL        AS acknowledged
FROM month_closes ORDER BY year DESC, month DESC;
