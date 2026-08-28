-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — MONTH CLOSE
--
-- Run AFTER 99e_finance.sql. IDEMPOTENT. Three functions, no tables, no policy
-- changes, no row data touched.
--
-- WHY THESE ARE FUNCTIONS AND NOT QUERIES
--
--   §1  Finance CANNOT SEE unsubmitted pocket expenses — `exp_select_finance`
--       hides them, and rule 19 says it must. But the pre-close checklist has
--       to know whether any exist, because closing a month while a pocket
--       expense is still with the Bazm In-Charge locks that expense out of the
--       books it belongs to.
--
--       So Finance gets a COUNT and nothing else. No amounts, no descriptions,
--       no pocket names — the number is enough to say "not yet", and rule 19
--       is untouched because no row ever crosses the boundary.
--
--   §2  The closing balance must not be computed by the client. It is the
--       number every following month carries forward from, and a browser that
--       is one query stale would write a wrong opening balance that nobody
--       notices until the year-end does not reconcile. `close_month()`
--       recomputes it from the same view the dashboard reads, inside the same
--       transaction that writes the lock.
--
--   §3  Reopening is the Nazim's emergency valve and is AUDITED. An unlocked
--       month is an unlocked ledger; the record of who unlocked it and when is
--       the only thing that makes that safe.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE ONE THING FINANCE MAY LEARN ABOUT A ROW IT CANNOT SEE
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION unsubmitted_pocket_count(p_year INT, p_month INT)
RETURNS INT AS $$
  SELECT COUNT(*)::int
    FROM expenses
   WHERE expense_source = 'pocket'
     AND NOT submitted_to_finance
     AND year = p_year
     AND month = p_month;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION unsubmitted_pocket_count(INT, INT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION unsubmitted_pocket_count(INT, INT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  CLOSE
-- ═══════════════════════════════════════════════════════════════════════════

-- Lock a month and record what it closed at.
--
-- Refuses outright when a pocket expense is still unsubmitted. Every other
-- pre-close warning — unsettled Zakat, no Markaz submission, open flags — is
-- advisory and the UI lets Finance proceed past it. This one is not, because
-- once the month is locked `guard_closed_month` will refuse the Bazm
-- In-Charge's submission and the expense can never reach the books it belongs
-- to without the Nazim reopening the period.
--
-- The closing balance is the cumulative figure through this month, from the
-- same `carry_forward_balance` view the dashboard shows — including the
-- opening balance, excluding special causes, and counting pocket expenses only
-- once submitted.
CREATE OR REPLACE FUNCTION close_month(p_year INT, p_month INT)
RETURNS NUMERIC AS $$
DECLARE
  v_pending  INT;
  v_balance  NUMERIC;
  v_actor    UUID := auth.uid();
  v_name     TEXT;
BEGIN
  IF NOT (is_finance_roofka() OR is_nazim()) THEN
    RAISE EXCEPTION 'Only Finance or the Nazim can close a month';
  END IF;

  IF EXISTS (SELECT 1 FROM month_closes WHERE year = p_year AND month = p_month) THEN
    RAISE EXCEPTION 'Month %-% is already closed', p_year, p_month;
  END IF;

  SELECT unsubmitted_pocket_count(p_year, p_month) INTO v_pending;
  IF v_pending > 0 THEN
    RAISE EXCEPTION
      '% pocket expense(s) are still with the Bazm In-Charge. They must be '
      'submitted before this month can be closed.', v_pending;
  END IF;

  -- Cumulative through the target month. NULL when nothing has ever been
  -- recorded, which is a legitimate zero rather than a missing figure.
  SELECT COALESCE(MAX(cumulative_balance), 0) INTO v_balance
    FROM carry_forward_balance
   WHERE (year < p_year) OR (year = p_year AND month <= p_month);

  INSERT INTO month_closes (roofka_id, month, year, closing_balance)
  VALUES (v_actor, p_month, p_year, v_balance);

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'month_closed', 'month_closes',
          jsonb_build_object('year', p_year, 'month', p_month,
                             'closing_balance', v_balance));

  RETURN v_balance;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION close_month(INT, INT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION close_month(INT, INT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  REOPEN — NAZIM ONLY, ALWAYS AUDITED
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION reopen_month(p_year INT, p_month INT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  v_actor   UUID := auth.uid();
  v_name    TEXT;
  v_closing NUMERIC;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can reopen a closed month';
  END IF;

  -- A reason is not optional. The audit row is the whole justification for
  -- allowing this at all, and "reopened, no reason given" is not a record.
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN
    RAISE EXCEPTION 'Reopening a month requires a reason';
  END IF;

  SELECT closing_balance INTO v_closing
    FROM month_closes WHERE year = p_year AND month = p_month;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Month %-% is not closed', p_year, p_month;
  END IF;

  DELETE FROM month_closes WHERE year = p_year AND month = p_month;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'month_reopened', 'month_closes',
          jsonb_build_object('year', p_year, 'month', p_month,
                             'previous_closing_balance', v_closing,
                             'reason', btrim(p_reason)));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION reopen_month(INT, INT, TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION reopen_month(INT, INT, TEXT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  REPORT SOURCE DATA
--
-- Two breakdowns the monthly report needs and no existing view provides.
-- ═══════════════════════════════════════════════════════════════════════════

-- Outflow grouped by category, honouring splits.
--
-- A split expense contributes to SEVERAL categories, so its own `category`
-- column must not be counted as well — that would double it. Split parents are
-- excluded and their lines counted instead.
DROP VIEW IF EXISTS expense_category_totals CASCADE;
CREATE VIEW expense_category_totals WITH (security_invoker = true) AS
SELECT year, month, category, SUM(amount) AS total
FROM (
  SELECT e.year, e.month,
         COALESCE(e.category, 'Uncategorised') AS category,
         e.amount
    FROM expenses e
   WHERE NOT e.is_split
     AND (e.expense_source <> 'pocket' OR e.submitted_to_finance)
  UNION ALL
  SELECT e.year, e.month, s.category, s.amount
    FROM expense_splits s
    JOIN expenses e ON e.id = s.expense_id
   WHERE e.is_split
     AND (e.expense_source <> 'pocket' OR e.submitted_to_finance)
) parts
GROUP BY year, month, category;

-- Aanat per circle per month, for the report's circle breakdown.
DROP VIEW IF EXISTS aanat_circle_totals CASCADE;
CREATE VIEW aanat_circle_totals WITH (security_invoker = true) AS
SELECT ac.year, ac.month, c.id AS circle_id, c.name AS circle_name,
       SUM(ac.amount) AS total
FROM aanat_collection ac
JOIN finance_muawineen m ON m.id = ac.muawein_id
JOIN circles c ON c.id = m.circle_id
GROUP BY ac.year, ac.month, c.id, c.name;

GRANT SELECT ON expense_category_totals, aanat_circle_totals TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT proname,
       prosecdef AS security_definer,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       has_function_privilege('anon', oid, 'EXECUTE')          AS anon_may_call,
       CASE WHEN prosecdef
             AND has_function_privilege('authenticated', oid, 'EXECUTE')
             AND NOT has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('unsubmitted_pocket_count', 'close_month', 'reopen_month')
ORDER BY proname;

SELECT 'report views' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.views
WHERE table_schema = 'public'
  AND table_name IN ('expense_category_totals', 'aanat_circle_totals');

-- A split expense must appear ONCE across the category totals, not twice.
-- Expect the two sums to match.
SELECT 'category totals do not double-count splits' AS check,
       (SELECT COALESCE(SUM(total), 0) FROM expense_category_totals) AS by_category,
       (SELECT COALESCE(SUM(amount), 0) FROM expenses
         WHERE expense_source <> 'pocket' OR submitted_to_finance) AS by_expense;
