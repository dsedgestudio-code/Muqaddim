-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99r · CIRCLE LEDGER
--
-- Finance has always been organised by INSTRUMENT (Aanat, Fund, Zaati Aanat,
-- Zakat, Markaz, Expenses). The owner's model is that the CIRCLE is the primary
-- unit: pockets belong to circles, so circles are what the org is actually made
-- of, and the question worth answering is "which circle carries this org, and
-- which one spends more than it brings in".
--
-- That axis did not exist. Two tables could not express it at all:
--
--   finance_members  (Zaati Aanat contributors) — no circle_id. 99e gave
--     finance_muawineen a circle_id and finance_members none, so Aanat could be
--     grouped by circle and Zaati Aanat could not, even though every circle
--     manages its own.
--
--   fund_collection — donor_name only. A fund donation could not be credited
--     to the circle that raised it.
--
-- Both columns are NULLABLE on purpose. Existing rows have no circle and must
-- survive this patch unchanged; a genuinely org-level donor has no circle to
-- name. NULL is a real state here, not a missing value — §2 gives it its own
-- bucket rather than dropping it.
--
-- ON DELETE SET NULL, not CASCADE. 99e's finance_muawineen cascades, which
-- means deleting a circle silently deletes its contributors and every Aanat row
-- hanging off them. That is not a precedent worth matching in a ledger: money
-- that was collected stays collected even after the circle is dissolved.
--
-- Run AFTER 99q_budgets.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §6. A patch that reports FAIL and gets
--    treated as applied is how 99q lost a whole round-trip.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §0. Preconditions ──────────────────────────────────────────────────────
-- Nothing in §1–§3 depends on these; `circle_ledger` reads base tables only.
-- This is here because §6's cross-check DOES, and because a MISSING row below
-- tells you something separate and worse: 99f §4 did not land on this
-- database. Both of its views are created in one block under one GRANT, so
-- they go missing together, and `expense_category_totals` is what the app's
-- category breakdown reads. Re-run `99f_month_close.sql` if either says
-- MISSING — this patch will still apply either way.

SELECT 'precondition — 99f §4 views' AS check,
       v.name AS view_name,
       CASE WHEN to_regclass('public.' || v.name) IS NULL
            THEN 'MISSING — re-run 99f_month_close.sql'
            ELSE 'present' END AS status
FROM (VALUES ('expense_category_totals'), ('aanat_circle_totals')) AS v(name);


-- ── §1. Columns ────────────────────────────────────────────────────────────
-- Guarded on the state we want to LEAVE (column absent), not on the state we
-- want to reach, so a half-applied run converges on re-run. 99q §1a-0 learned
-- this the hard way.

ALTER TABLE finance_members
  ADD COLUMN IF NOT EXISTS circle_id UUID REFERENCES circles(id) ON DELETE SET NULL;

ALTER TABLE fund_collection
  ADD COLUMN IF NOT EXISTS circle_id UUID REFERENCES circles(id) ON DELETE SET NULL;

-- The ledger view filters and groups on these on every read.
CREATE INDEX IF NOT EXISTS idx_finance_members_circle_id
  ON finance_members(circle_id);
CREATE INDEX IF NOT EXISTS idx_fund_collection_circle_id
  ON fund_collection(circle_id);

-- Rolling pocket spend up to the parent circle is the hot path in §2.
CREATE INDEX IF NOT EXISTS idx_expenses_pocket_period
  ON expenses(pocket_id, year, month);
CREATE INDEX IF NOT EXISTS idx_expenses_circle_period
  ON expenses(circle_id, year, month);


-- ── §2. circle_ledger ──────────────────────────────────────────────────────
-- One row per (circle, year, month), plus one NULL-circle row per period that
-- holds everything the org does centrally: Zakat, Markaz, Bazm/Nazim/direct
-- expenses, and any donation not credited to a circle.
--
-- THE NULL BUCKET IS THE POINT. Without it the circle rows would sum to less
-- than the org totals in finance_monthly_summary, and a finance officer who
-- notices their circle breakdown does not tie to the headline balance stops
-- trusting both numbers. With it, SUM(total_in) - SUM(total_out) over a period
-- equals that period's net exactly. §6 asserts this.
--
-- Pocket expenses count ONLY once the Bazm In-Charge has submitted them —
-- `expense_source <> 'pocket' OR submitted_to_finance`. This is copied
-- verbatim from finance_monthly_summary (99e:328) and carry_forward_balance
-- (99e:365). If those three rules ever drift apart, the circle ledger and the
-- dashboard will report different money for the same month.
--
-- Attribution is by SOURCE, not by whichever id happens to be populated:
--   'circle' → its own circle_id
--   'pocket' → the parent circle of its pocket   (pockets belong to circles)
--   else     → NULL, i.e. org-level
-- budget_status (99q:328) attributes the same way; this matches it so a circle
-- can compare its ledger against its budget without reconciling two rules.

DROP VIEW IF EXISTS circle_ledger;

CREATE VIEW circle_ledger WITH (security_invoker = true) AS
WITH flows AS (

  -- ── Inflow ──────────────────────────────────────────────────────────────
  SELECT m.circle_id, ac.year, ac.month,
         'aanat'::text AS bucket, ac.amount
    FROM aanat_collection ac
    JOIN finance_muawineen m ON m.id = ac.muawein_id

  UNION ALL
  SELECT fm.circle_id, z.year, z.month,
         'zaati', z.amount
    FROM zaati_aanat_collection z
    JOIN finance_members fm ON fm.id = z.member_id

  UNION ALL
  SELECT f.circle_id, f.year, f.month,
         'fund', f.amount
    FROM fund_collection f

  -- Zakat has no circle by nature — it is held and remitted centrally.
  UNION ALL
  SELECT NULL::uuid,
         EXTRACT(YEAR  FROM zt.transaction_date)::int,
         EXTRACT(MONTH FROM zt.transaction_date)::int,
         'zakat_in', zt.amount
    FROM zakat_transactions zt
   WHERE zt.transaction_type = 'received'

  -- ── Outflow (stored negative, so `net` is a plain SUM) ───────────────────
  UNION ALL
  SELECT e.circle_id, e.year, e.month,
         'expense', -e.amount
    FROM expenses e
   WHERE e.expense_source = 'circle'

  -- LEFT JOIN, not JOIN. An inner join silently DROPS a pocket expense whose
  -- pocket_id is null or points at a deleted pocket, which would make this
  -- view quietly short of finance_monthly_summary and break §6's
  -- reconciliation for a reason nobody would find. A LEFT JOIN parks the
  -- orphan in the org-level bucket, where it is still counted and still visible.
  UNION ALL
  SELECT p.circle_id, e.year, e.month,
         'expense', -e.amount
    FROM expenses e
    LEFT JOIN pockets p ON p.id = e.pocket_id
   WHERE e.expense_source = 'pocket'
     AND e.submitted_to_finance

  -- Bazm, Nazim and finance_direct spend belongs to no circle.
  UNION ALL
  SELECT NULL::uuid, e.year, e.month,
         'expense', -e.amount
    FROM expenses e
   WHERE e.expense_source IN ('bazm', 'nazim', 'finance_direct')

  UNION ALL
  SELECT NULL::uuid,
         EXTRACT(YEAR  FROM zt.transaction_date)::int,
         EXTRACT(MONTH FROM zt.transaction_date)::int,
         'zakat_out', -zt.amount
    FROM zakat_transactions zt
   WHERE zt.transaction_type = 'submitted'

  UNION ALL
  SELECT NULL::uuid, ms.year, ms.month,
         'markaz', -ms.amount
    FROM markaz_submissions ms
)
SELECT
  f.year,
  f.month,
  f.circle_id,
  c.name AS circle_name,

  COALESCE(SUM(f.amount) FILTER (WHERE f.bucket = 'aanat'),     0) AS in_aanat,
  COALESCE(SUM(f.amount) FILTER (WHERE f.bucket = 'zaati'),     0) AS in_zaati,
  COALESCE(SUM(f.amount) FILTER (WHERE f.bucket = 'fund'),      0) AS in_fund,
  COALESCE(SUM(f.amount) FILTER (WHERE f.bucket = 'zakat_in'),  0) AS in_zakat,
  COALESCE(SUM(f.amount) FILTER (WHERE f.amount > 0),           0) AS total_in,

  -- Outflow buckets are stored negative; ABS puts them back the way a reader
  -- expects to see them, while `net` keeps the signed sum.
  COALESCE(ABS(SUM(f.amount) FILTER (WHERE f.bucket = 'expense')),   0) AS out_expenses,
  COALESCE(ABS(SUM(f.amount) FILTER (WHERE f.bucket = 'zakat_out')), 0) AS out_zakat,
  COALESCE(ABS(SUM(f.amount) FILTER (WHERE f.bucket = 'markaz')),    0) AS out_markaz,
  COALESCE(ABS(SUM(f.amount) FILTER (WHERE f.amount < 0)),           0) AS total_out,

  COALESCE(SUM(f.amount), 0) AS net
FROM flows f
LEFT JOIN circles c ON c.id = f.circle_id
GROUP BY f.year, f.month, f.circle_id, c.name;


-- ── §3. Grants ─────────────────────────────────────────────────────────────
-- security_invoker = true, so the caller's RLS on the underlying tables
-- decides what they see. The donation tables are Finance/Nazim read-only
-- (99e §RLS), which means a Circle In-Charge querying this view gets nothing
-- back rather than a leak — the spec gives them a budget bar, not a ledger.

GRANT SELECT ON circle_ledger TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- Two checks below have to run as dynamic SQL (see their comments), and a
-- DO block cannot return a row. RAISE NOTICE is not good enough: the Supabase
-- SQL editor does not reliably surface notices, and a check nobody can see is
-- the same as no check. So they deposit their verdict here and the last
-- statement in this file prints it alongside everything else.
DROP TABLE IF EXISTS _v99r;
-- `check` is RESERVED in Postgres. It is legal as an AS-alias (which every
-- other check in this file uses) and illegal as a column NAME, so the column
-- is `label` here and aliased back on the way out.
CREATE TEMP TABLE _v99r (label text, status text);

-- Both columns landed, and both are nullable. A NOT NULL here would mean the
-- ALTER was rewritten by hand and every pre-existing row was either destroyed
-- or given a fabricated circle.
SELECT 'circle_id columns added' AS check, table_name,
       CASE WHEN is_nullable = 'YES' THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('finance_members', 'fund_collection')
  AND column_name = 'circle_id';

-- Expect 2 rows above. If fewer, the ALTER did not run.
SELECT 'both tables have circle_id' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('finance_members', 'fund_collection')
  AND column_name = 'circle_id';

-- Deleting a circle must NULL the reference, never delete the money.
SELECT 'on delete set null' AS check, tc.table_name,
       CASE WHEN rc.delete_rule = 'SET NULL' THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.table_constraints tc
JOIN information_schema.referential_constraints rc
     ON rc.constraint_name = tc.constraint_name
JOIN information_schema.key_column_usage kcu
     ON kcu.constraint_name = tc.constraint_name
WHERE tc.table_schema = 'public'
  AND tc.table_name IN ('finance_members', 'fund_collection')
  AND kcu.column_name = 'circle_id';

SELECT 'circle_ledger view exists' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.views
WHERE table_schema = 'public' AND table_name = 'circle_ledger';

-- security_invoker must be true. False means the view runs as owner and hands
-- every donation row to any authenticated caller, bypassing 99e entirely.
SELECT 'circle_ledger security_invoker' AS check,
       CASE WHEN COALESCE(
              (SELECT option_value FROM pg_options_to_table(c.reloptions)
                WHERE option_name = 'security_invoker'), 'false') = 'true'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relname = 'circle_ledger';

-- THE RECONCILIATION CHECK. This is the one that matters.
--
-- Summed across all circles AND the NULL org-level bucket, every period in
-- circle_ledger must equal the same period in finance_monthly_summary. If this
-- says FAIL, the two views disagree about what counts as money — most likely
-- the pocket `submitted_to_finance` rule drifted — and the circle breakdown
-- must NOT be shipped until they agree.
-- Dynamic for the same reason as the aanat check below: this database has
-- already proved it can be missing a view a patch assumed was there.
DO $recon$
DECLARE
  v_bad int;
BEGIN
  IF to_regclass('public.finance_monthly_summary') IS NULL THEN
    INSERT INTO _v99r VALUES ('ties to monthly summary',
      'SKIPPED — finance_monthly_summary does not exist. Re-run '
      '99e_finance.sql. The circle breakdown MUST NOT be trusted yet.');
    RETURN;
  END IF;

  -- total_outflow ALREADY contains markaz (99e:342 buckets it with expenses
  -- and zakat_submitted). Subtracting total_markaz again here would report a
  -- mismatch on every period that had a Markaz submission.
  EXECUTE $q$
    SELECT COUNT(*) FILTER (WHERE mismatch)
    FROM (
      SELECT cl.year, cl.month,
             ROUND(SUM(cl.net), 2) <> ROUND(
               MAX(fms.total_inflow) - MAX(fms.total_outflow), 2
             ) AS mismatch
      FROM circle_ledger cl
      JOIN finance_monthly_summary fms
           ON fms.year = cl.year AND fms.month = cl.month
      GROUP BY cl.year, cl.month
    ) t
  $q$ INTO v_bad;

  INSERT INTO _v99r VALUES ('ties to monthly summary',
    CASE WHEN v_bad = 0 THEN 'OK'
         ELSE 'FAIL — ' || v_bad || ' period(s) disagree. Do NOT ship the '
              'circle breakdown until this is resolved.' END);
END
$recon$;

-- Aanat per circle must agree with 99f's aanat_circle_totals. These are two
-- independent paths to the same number; a disagreement means one of them joins
-- finance_muawineen wrongly.
--
-- ⚠️ DYNAMIC SQL, and it has to be. Postgres resolves relation names at PARSE
-- time, so a plain `FROM aanat_circle_totals` guarded by a CASE still aborts
-- the whole script with 42P01 when the view is absent — which is exactly what
-- happened on the owner's database, where 99f §4 had never been applied. The
-- Supabase SQL editor runs the file in one transaction, so a verification
-- query failing rolled back §1–§3 with it: the patch reported an error while
-- having done nothing wrong. A check must never be able to fail the thing it
-- is checking.
DO $ledger$
DECLARE
  v_bad int;
BEGIN
  IF to_regclass('public.aanat_circle_totals') IS NULL THEN
    INSERT INTO _v99r VALUES ('aanat agrees with 99f view',
      'SKIPPED — aanat_circle_totals does not exist. 99f §4 has not been '
      'applied here. Re-run 99f_month_close.sql; expense_category_totals is '
      'missing with it and the app READS that one.');
    RETURN;
  END IF;

  EXECUTE $q$
    SELECT COUNT(*)
    FROM circle_ledger cl
    JOIN aanat_circle_totals act
         ON act.year = cl.year AND act.month = cl.month
        AND act.circle_id = cl.circle_id
    WHERE ROUND(cl.in_aanat, 2) <> ROUND(act.total, 2)
  $q$ INTO v_bad;

  INSERT INTO _v99r VALUES ('aanat agrees with 99f view',
    CASE WHEN v_bad = 0 THEN 'OK'
         ELSE 'FAIL — ' || v_bad || ' row(s) disagree' END);
END
$ledger$;

-- Informational, not a failure: how many contributors still need a circle
-- assigned. Pre-existing Zaati Aanat members all start NULL by design — the
-- Finance Roofka assigns them from Manage Members. Expect this to fall to 0
-- once they have been sorted.
SELECT 'zaati members awaiting a circle' AS check,
       COUNT(*) FILTER (WHERE circle_id IS NULL) AS unassigned,
       COUNT(*)                                  AS total,
       'INFO' AS status
FROM finance_members
WHERE is_active;

SELECT 'fund entries awaiting a circle' AS check,
       COUNT(*) FILTER (WHERE circle_id IS NULL) AS unassigned,
       COUNT(*)                                  AS total,
       'INFO' AS status
FROM fund_collection;

-- The client must not gain write privileges on the view.
-- Zero rows is correct; ANY row is a FAIL.
SELECT 'stray write grants on view' AS check, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee IN ('authenticated', 'anon', 'PUBLIC')
  AND table_name = 'circle_ledger'
  AND privilege_type <> 'SELECT';

-- ── The two dynamic checks' verdicts ───────────────────────────────────────
-- LAST on purpose. The Supabase SQL editor surfaces the final statement's grid
-- most reliably, and these two are the pair that decides whether the circle
-- breakdown can be believed at all.
SELECT label AS check, status FROM _v99r ORDER BY label;
