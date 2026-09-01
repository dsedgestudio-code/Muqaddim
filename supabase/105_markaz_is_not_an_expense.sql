-- ═══════════════════════════════════════════════════════════════════════════
-- 105 — A MARKAZ PAYMENT IS A SUBMISSION, NOT AN EXPENSE
--
-- Run AFTER 104. IDEMPOTENT. ⚠️ §3 MOVES EXISTING ROWS — read §4 afterwards.
--
-- ── THE PROBLEM ───────────────────────────────────────────────────────────
--
-- Logging an expense in a "Markaz" category put the money in `expenses`, and
-- the Markaz screen reads `markaz_submissions`. So the payment was invisible
-- there, and the monthly statement's "Markaz Submission" line read zero while
-- the same money sat under general expenses.
--
-- ── WHY IT IS NOT FIXED BY COPYING THE ROW ────────────────────────────────
--
-- ⚠️ THIS IS THE PART THAT MATTERS. `finance_monthly_summary` (99e §330) and
--    `carry_forward_balance` (99e §366) each subtract `expenses` AND
--    `markaz_submissions` as separate buckets:
--
--        UNION ALL SELECT year, month, -amount FROM expenses ...
--        UNION ALL SELECT year, month, -amount FROM markaz_submissions
--
--    A row in both tables is money subtracted TWICE. The obvious
--    implementation — mirror the expense into `markaz_submissions` and leave
--    it in `expenses` too — would understate the branch's balance by the full
--    amount of every Markaz payment, silently, in the carry-forward that every
--    later month is built on.
--
-- ── THE FIX: ONE EVENT, ONE TABLE ─────────────────────────────────────────
--
-- A Markaz payment is redirected at the door. It is recorded once, in
-- `markaz_submissions`, which is the table the Markaz screen, the monthly
-- report's own Markaz line, and `preCloseChecks`' "Markaz submitted" check all
-- already read.
--
-- No aggregate is touched. Nothing needs excluding from a sum, because the row
-- is never in two places to begin with — which is the only version of this
-- that cannot drift into a double count later.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE LINK BACK — A PLAIN UUID, DELIBERATELY NOT A FOREIGN KEY
--
-- ⚠️ THIS WAS A FOREIGN KEY AND IT COULD NOT BE. Two reasons, and the second
--    is the one that matters:
--
--   1. §3 moves an expense and then DELETES it. Postgres checks foreign keys
--      at the END of the statement, not row by row, so inside the migrating
--      CTE the delete ran before the check on the inserted row and the whole
--      thing failed with 23503 — "Key (from_expense_id)=(...) is not present
--      in table expenses". Correct behaviour; wrong design.
--
--   2. The column's whole purpose is to record where a submission CAME FROM,
--      after the source has been deliberately removed. A foreign key demands
--      that the referenced row still exist. It never will. Referential
--      integrity is the wrong tool for a historical note.
--
-- So: an id, kept for traceability and for making §3 re-runnable. Nothing
-- joins on it, and a value pointing at a deleted expense is the normal case
-- rather than a broken one.
--
-- The DROP handles a partially-applied earlier run of this patch.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE markaz_submissions
  ADD COLUMN IF NOT EXISTS from_expense_id UUID;

ALTER TABLE markaz_submissions
  DROP CONSTRAINT IF EXISTS markaz_submissions_from_expense_id_fkey;

CREATE INDEX IF NOT EXISTS idx_markaz_from_expense
  ON markaz_submissions(from_expense_id) WHERE from_expense_id IS NOT NULL;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE REDIRECT
--
-- A BEFORE INSERT trigger returning NULL skips the expense row entirely and
-- writes the submission instead. The client sends one insert and the money
-- lands where it belongs, with no second call to forget.
--
-- Case- and space-insensitive, because `expenses.category` is free text and
-- somebody will type "markaz " or "MARKAZ" eventually.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION redirect_markaz_expense() RETURNS TRIGGER AS $$
BEGIN
  IF LOWER(BTRIM(COALESCE(NEW.category, ''))) <> 'markaz' THEN
    RETURN NEW;
  END IF;

  -- A pocket expense has not reached Finance yet (rule 19), so it is not a
  -- submission to the centre — it is a request for one. Left alone.
  IF NEW.expense_source = 'pocket' AND NOT COALESCE(NEW.submitted_to_finance, FALSE) THEN
    RETURN NEW;
  END IF;

  INSERT INTO markaz_submissions
    (roofka_id, year, month, amount, submitted_on, description)
  VALUES (
    NEW.logged_by,
    COALESCE(NEW.year,  EXTRACT(YEAR  FROM NEW.expense_date)::int),
    COALESCE(NEW.month, EXTRACT(MONTH FROM NEW.expense_date)::int),
    NEW.amount,
    NEW.expense_date,
    NEW.description
  );

  -- Skip the expense row. The money is recorded, once.
  RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS expenses_redirect_markaz ON expenses;
CREATE TRIGGER expenses_redirect_markaz
  BEFORE INSERT ON expenses
  FOR EACH ROW EXECUTE FUNCTION redirect_markaz_expense();


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  MOVE WHAT IS ALREADY THERE
--
-- ⚠️ THIS REWRITES DATA. Every existing Markaz-category expense becomes a
--    submission and the expense row is deleted. Amounts are unchanged, so no
--    total moves — the money simply changes which bucket it is counted in,
--    and it was only ever counted once.
--
-- Re-runnable twice over: an expense already moved has a submission carrying
-- its id, and an expense already deleted cannot be selected at all.
-- ═══════════════════════════════════════════════════════════════════════════

WITH moved AS (
  INSERT INTO markaz_submissions
    (roofka_id, year, month, amount, submitted_on, description, from_expense_id)
  SELECT e.logged_by,
         COALESCE(e.year,  EXTRACT(YEAR  FROM e.expense_date)::int),
         COALESCE(e.month, EXTRACT(MONTH FROM e.expense_date)::int),
         e.amount, e.expense_date, e.description, e.id
  FROM expenses e
  WHERE LOWER(BTRIM(COALESCE(e.category, ''))) = 'markaz'
    AND (e.expense_source <> 'pocket' OR e.submitted_to_finance)
    -- Re-runnable: never move the same expense twice.
    AND NOT EXISTS (SELECT 1 FROM markaz_submissions m
                     WHERE m.from_expense_id = e.id)
  RETURNING from_expense_id
)
DELETE FROM expenses WHERE id IN (SELECT from_expense_id FROM moved);


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- 4.1  Nothing is left in the wrong table. Expect 0.
SELECT '4.1 no Markaz-category expenses remain' AS check,
       COUNT(*) AS stragglers,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM expenses
WHERE LOWER(BTRIM(COALESCE(category, ''))) = 'markaz'
  AND (expense_source <> 'pocket' OR submitted_to_finance);

-- 4.2  ⚠️ THE DOUBLE-COUNT CHECK. No submission may share an id with a
--      surviving expense row. Expect 0 — if this ever reports otherwise, the
--      balance is being reduced twice and the carry-forward is wrong.
SELECT '4.2 nothing is counted in both tables' AS check,
       COUNT(*) AS double_counted,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL — BALANCES ARE WRONG' END AS status
FROM markaz_submissions m
JOIN expenses e ON e.id = m.from_expense_id;

-- 4.3  The redirect is armed.
SELECT '4.3 redirect trigger exists' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger WHERE tgname = 'expenses_redirect_markaz';

-- 4.4  What moved, and what the Markaz line now reads. Informational.
SELECT '4.4 markaz by month' AS check,
       year, month, SUM(amount) AS total,
       COUNT(*) FILTER (WHERE from_expense_id IS NOT NULL) AS moved_from_expenses
FROM markaz_submissions
GROUP BY year, month ORDER BY year DESC, month DESC;
