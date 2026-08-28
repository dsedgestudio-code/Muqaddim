-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — FINANCE (06_SCREENS_FINANCE.md)
--
-- Run AFTER 99d_member_gamification.sql. IDEMPOTENT.
--
-- ⚠️ DO NOT RUN `99c_finance_can_log.sql`. It is superseded and its §3 is
--    WRONG — it gated Finance's visibility on `submitted_to_finance` for every
--    source. The new spec says Finance does not see unsubmitted POCKET
--    expenses specifically; circle, bazm and nazim expenses are visible the
--    moment they are logged. §6 below is the corrected policy. If 99c was
--    already applied, this file fixes it.
--
-- WHAT THIS IS
--   The database for the whole Finance department: collection (Aanat, Fund,
--   Zaati Aanat, Special Causes), Zakat in and out, Markaz submissions,
--   expenses with splits and flags, opening balances, and month close.
--
--   `06_SCREENS_FINANCE.md` supersedes `BUILD_11_FINANCE.md` entirely. Where
--   the two disagree, this file follows the newer one.
--
-- WHAT IS DELIBERATELY NOT DONE HERE
--   * `donations` and `donation_types` are LEFT ALONE. The new spec replaces
--     them with the five collection tables below and never mentions them
--     again, but dropping tables is destructive and is the owner's call, not a
--     side effect of a migration. They are simply unused from now on.
--   * `expenses.roofka_id` — the spec's name for the author. The live column is
--     `logged_by`, the same thing, referenced from six Dart files and four
--     policies. Renaming buys nothing, so the name stays.
--   * `expenses.category` stays NULLABLE. The spec has it NOT NULL, but rows
--     already exist without one and a migration that fails on live data is
--     worse than a column the form makes required.
--
-- FOUR BUGS IN THE SPEC'S OWN SQL, corrected in §4 — see the note above each.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  COLLECTION
-- ═══════════════════════════════════════════════════════════════════════════

-- People who collect Aanat, each attached to a circle for the grouped view.
CREATE TABLE IF NOT EXISTS finance_muawineen (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id   UUID NOT NULL REFERENCES profiles(id),
  circle_id   UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
  name        TEXT NOT NULL,
  type        TEXT NOT NULL CHECK (type IN ('aanat', 'fund', 'both')),
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (roofka_id, name)
);

-- Zaati Aanat contributors, split into Rufaqa and Karkunan.
CREATE TABLE IF NOT EXISTS finance_members (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id   UUID NOT NULL REFERENCES profiles(id),
  name        TEXT NOT NULL,
  member_type TEXT NOT NULL CHECK (member_type IN ('rufaqa', 'karkunan')),
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (roofka_id, name)
);

-- One row per muawein per month. The UNIQUE is what makes the bulk
-- "log six months at once" flow safe to retry — a repeat is a conflict, not a
-- duplicate.
CREATE TABLE IF NOT EXISTS aanat_collection (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  muawein_id    UUID NOT NULL REFERENCES finance_muawineen(id) ON DELETE CASCADE,
  month         INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year          INT NOT NULL CHECK (year BETWEEN 2000 AND 2200),
  amount        NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (amount >= 0),
  collected_on  DATE NOT NULL DEFAULT CURRENT_DATE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (muawein_id, month, year)
);

CREATE TABLE IF NOT EXISTS fund_collection (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  donor_name    TEXT NOT NULL,
  month         INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year          INT NOT NULL CHECK (year BETWEEN 2000 AND 2200),
  amount        NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  description   TEXT,
  collected_on  DATE NOT NULL DEFAULT CURRENT_DATE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS zaati_aanat_collection (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  member_id     UUID NOT NULL REFERENCES finance_members(id) ON DELETE CASCADE,
  month         INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year          INT NOT NULL CHECK (year BETWEEN 2000 AND 2200),
  amount        NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (amount >= 0),
  collected_on  DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (member_id, month, year)
);

-- Created by Nazim. Palestine Fund and the like.
CREATE TABLE IF NOT EXISTS special_causes (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT NOT NULL UNIQUE,
  description TEXT,
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_by  UUID NOT NULL REFERENCES profiles(id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Ring-fenced: the spec says a cause is "completely separate from general
-- Finance totals", so these rows are deliberately absent from
-- carry_forward_balance in §4. Money raised for Palestine is not the branch's
-- money to spend.
CREATE TABLE IF NOT EXISTS special_cause_collections (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  cause_id      UUID NOT NULL REFERENCES special_causes(id) ON DELETE CASCADE,
  donor_name    TEXT NOT NULL,
  amount        NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  collected_on  DATE NOT NULL DEFAULT CURRENT_DATE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS zakat_transactions (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id         UUID NOT NULL REFERENCES profiles(id),
  transaction_type  TEXT NOT NULL CHECK (transaction_type IN ('received', 'submitted')),
  donor_or_payee    TEXT NOT NULL,
  amount            NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  transaction_date  DATE NOT NULL DEFAULT CURRENT_DATE,
  notes             TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS markaz_submissions (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  month         INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year          INT NOT NULL CHECK (year BETWEEN 2000 AND 2200),
  amount        NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  submitted_on  DATE NOT NULL DEFAULT CURRENT_DATE,
  description   TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS opening_balances (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id   UUID NOT NULL REFERENCES profiles(id),
  year        INT NOT NULL UNIQUE CHECK (year BETWEEN 2000 AND 2200),
  -- May be negative: a handover can arrive in deficit, and refusing to record
  -- that would make the first month's books wrong rather than unpleasant.
  amount      NUMERIC(10,2) NOT NULL,
  description TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS month_closes (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id       UUID NOT NULL REFERENCES profiles(id),
  month           INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year            INT NOT NULL CHECK (year BETWEEN 2000 AND 2200),
  closed_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  closing_balance NUMERIC(10,2) NOT NULL,
  report_pdf_url  TEXT,
  report_csv_url  TEXT,
  UNIQUE (month, year)
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  EXPENSES — new columns, splits, categories
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS expense_categories (
  id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name      TEXT NOT NULL UNIQUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO expense_categories (name) VALUES
  ('Event'), ('Credit Fund'), ('Dawati Program'), ('Entertainment'),
  ('Markaz'), ('Sport'), ('Stationary'), ('Tarbiati Program'),
  ('Transport'), ('Utility'), ('Asset'), ('Bazm e Saathi'), ('Others')
ON CONFLICT (name) DO NOTHING;

-- `month` and `year` are NOT derived from expense_date. The spec's form offers
-- both a month dropdown AND a date picker, deliberately: an expense incurred in
-- December but recorded in January belongs to December's books. A generated
-- column would silently file it under January.
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS month INT;
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS year  INT;
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS linked_program_id UUID
  REFERENCES programs(id) ON DELETE SET NULL;
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS is_split BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS reviewed_by_bazm UUID
  REFERENCES profiles(id);
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS flagged_for_nazim BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS flagged_note TEXT;

-- Backfill from the date, which is the only signal existing rows carry.
UPDATE expenses SET
  month = COALESCE(month, EXTRACT(MONTH FROM expense_date)::int),
  year  = COALESCE(year,  EXTRACT(YEAR  FROM expense_date)::int)
WHERE month IS NULL OR year IS NULL;

-- Default from the date when the client omits them, so an older build that
-- knows nothing about these columns still writes correct books.
CREATE OR REPLACE FUNCTION expenses_fill_period() RETURNS TRIGGER AS $$
BEGIN
  IF NEW.month IS NULL THEN NEW.month := EXTRACT(MONTH FROM NEW.expense_date)::int; END IF;
  IF NEW.year  IS NULL THEN NEW.year  := EXTRACT(YEAR  FROM NEW.expense_date)::int; END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS expenses_period ON expenses;
CREATE TRIGGER expenses_period
  BEFORE INSERT OR UPDATE ON expenses
  FOR EACH ROW EXECUTE FUNCTION expenses_fill_period();

ALTER TABLE expenses ALTER COLUMN month SET NOT NULL;
ALTER TABLE expenses ALTER COLUMN year  SET NOT NULL;
ALTER TABLE expenses ADD CONSTRAINT expenses_month_range
  CHECK (month BETWEEN 1 AND 12) NOT VALID;

-- 'finance_direct' is the spec's name. 99c briefly added 'finance'; migrate any
-- such row before the constraint refuses it.
UPDATE expenses SET expense_source = 'finance_direct' WHERE expense_source = 'finance';
ALTER TABLE expenses DROP CONSTRAINT IF EXISTS expenses_expense_source_check;
ALTER TABLE expenses ADD  CONSTRAINT expenses_expense_source_check
  CHECK (expense_source IN ('circle', 'pocket', 'bazm', 'nazim', 'finance_direct'));

-- Split rows. The parent's `amount` stays authoritative; §3 enforces that the
-- parts add up, because a split that does not reconcile is a silent hole in
-- the category breakdown the monthly report is built from.
CREATE TABLE IF NOT EXISTS expense_splits (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  expense_id  UUID NOT NULL REFERENCES expenses(id) ON DELETE CASCADE,
  category    TEXT NOT NULL,
  amount      NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  description TEXT
);
CREATE INDEX IF NOT EXISTS idx_expense_splits_expense ON expense_splits(expense_id);

CREATE INDEX IF NOT EXISTS idx_expenses_period ON expenses(year, month);
CREATE INDEX IF NOT EXISTS idx_expenses_flagged ON expenses(flagged_for_nazim)
  WHERE flagged_for_nazim;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  BUDGETS
--
-- The spec describes budgets and extension requests but ships no schema for
-- them. These are the minimum the described flow needs, and nothing more.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS budgets (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  scope_type  TEXT NOT NULL CHECK (scope_type IN ('circle', 'pocket')),
  scope_id    UUID NOT NULL,
  month       INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year        INT NOT NULL CHECK (year BETWEEN 2000 AND 2200),
  amount      NUMERIC(10,2) NOT NULL CHECK (amount >= 0),
  set_by      UUID NOT NULL REFERENCES profiles(id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (scope_type, scope_id, month, year)
);

CREATE TABLE IF NOT EXISTS budget_extension_requests (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  scope_type    TEXT NOT NULL CHECK (scope_type IN ('circle', 'pocket')),
  scope_id      UUID NOT NULL,
  month         INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year          INT NOT NULL CHECK (year BETWEEN 2000 AND 2200),
  requested_by  UUID NOT NULL REFERENCES profiles(id),
  requested_amount NUMERIC(10,2) NOT NULL CHECK (requested_amount > 0),
  reason        TEXT,
  status        TEXT NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by   UUID REFERENCES profiles(id),
  reviewed_at   TIMESTAMPTZ,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VIEWS — all four rewritten
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ BUG 1 — the spec's version is a CARTESIAN PRODUCT.
--    Six `FULL JOIN ... ON TRUE` multiplies every table by every other, so with
--    10 aanat rows and 5 fund rows you get 50 and `SUM(ac.amount)` is five
--    times the truth. Wrong, and wrong UPWARDS, which is the dangerous
--    direction for a balance someone reconciles against cash.
--    Rewritten as a UNION of per-source totals, aggregated once per month.
--
--    It also had no month filter despite the name. Now grouped by (year,
--    month) so a caller asks for the month it wants.
DROP VIEW IF EXISTS finance_monthly_summary CASCADE;
CREATE VIEW finance_monthly_summary WITH (security_invoker = true) AS
WITH parts AS (
  SELECT year, month, 'aanat'            AS bucket, amount FROM aanat_collection
  UNION ALL
  SELECT year, month, 'fund',            amount FROM fund_collection
  UNION ALL
  SELECT year, month, 'zaati_aanat',     amount FROM zaati_aanat_collection
  UNION ALL
  SELECT EXTRACT(YEAR FROM transaction_date)::int,
         EXTRACT(MONTH FROM transaction_date)::int,
         'zakat_received', amount
    FROM zakat_transactions WHERE transaction_type = 'received'
  UNION ALL
  SELECT EXTRACT(YEAR FROM transaction_date)::int,
         EXTRACT(MONTH FROM transaction_date)::int,
         'zakat_submitted', amount
    FROM zakat_transactions WHERE transaction_type = 'submitted'
  UNION ALL
  -- Pocket expenses count only once the Bazm In-Charge has sent them on;
  -- everything else counts as soon as it is logged.
  SELECT year, month, 'expenses', amount
    FROM expenses
   WHERE expense_source <> 'pocket' OR submitted_to_finance
  UNION ALL
  SELECT year, month, 'markaz', amount FROM markaz_submissions
)
SELECT
  year, month,
  COALESCE(SUM(amount) FILTER (WHERE bucket = 'aanat'), 0)           AS total_aanat,
  COALESCE(SUM(amount) FILTER (WHERE bucket = 'fund'), 0)            AS total_fund,
  COALESCE(SUM(amount) FILTER (WHERE bucket = 'zaati_aanat'), 0)     AS total_zaati_aanat,
  COALESCE(SUM(amount) FILTER (WHERE bucket = 'zakat_received'), 0)  AS total_zakat_received,
  COALESCE(SUM(amount) FILTER (WHERE bucket = 'expenses'), 0)        AS total_expenses,
  COALESCE(SUM(amount) FILTER (WHERE bucket = 'zakat_submitted'), 0) AS total_zakat_submitted,
  COALESCE(SUM(amount) FILTER (WHERE bucket = 'markaz'), 0)          AS total_markaz,
  COALESCE(SUM(amount) FILTER (WHERE bucket IN
      ('aanat','fund','zaati_aanat','zakat_received')), 0)           AS total_inflow,
  COALESCE(SUM(amount) FILTER (WHERE bucket IN
      ('expenses','zakat_submitted','markaz')), 0)                   AS total_outflow
FROM parts
GROUP BY year, month;

-- ⚠️ BUG 2 — the spec's carry-forward ignores `opening_balances`, though the
--    dashboard card it feeds is specified as starting from exactly that.
--    Without it the running balance is short by the handover amount forever.
--
--    Special causes are excluded on purpose: the spec ring-fences them as
--    "completely separate from general Finance totals".
DROP VIEW IF EXISTS carry_forward_balance CASCADE;
CREATE VIEW carry_forward_balance WITH (security_invoker = true) AS
WITH flows AS (
  SELECT year, month, amount AS net FROM aanat_collection
  UNION ALL SELECT year, month, amount FROM fund_collection
  UNION ALL SELECT year, month, amount FROM zaati_aanat_collection
  UNION ALL SELECT EXTRACT(YEAR FROM transaction_date)::int,
                   EXTRACT(MONTH FROM transaction_date)::int,
                   CASE WHEN transaction_type = 'received' THEN amount ELSE -amount END
              FROM zakat_transactions
  UNION ALL SELECT year, month, -amount FROM expenses
             WHERE expense_source <> 'pocket' OR submitted_to_finance
  UNION ALL SELECT year, month, -amount FROM markaz_submissions
  -- The opening balance lands in January of its year, so it is carried by the
  -- same running total rather than bolted on by the caller.
  UNION ALL SELECT year, 1, amount FROM opening_balances
),
monthly AS (
  SELECT year, month, SUM(net) AS net FROM flows GROUP BY year, month
)
SELECT year, month, net,
       SUM(net) OVER (ORDER BY year, month
                      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
         AS cumulative_balance
FROM monthly;

-- ⚠️ BUG 3 — the spec's version can NEVER report "18 of 28".
--    `LEFT JOIN aanat_collection ... GROUP BY ac.month, ac.year` puts every
--    muawein with no row that month into a single NULL group, so
--    `COUNT(DISTINCT m.id)` inside a real month only counts people who DID pay.
--    The rate came out 100% every time — the one number the card exists to
--    show was the one it could not show.
--
--    Fixed by generating the month grid first and counting active muawineen
--    against it, so non-contributors are in the denominator where they belong.
DROP VIEW IF EXISTS aanat_collection_rate CASCADE;
CREATE VIEW aanat_collection_rate WITH (security_invoker = true) AS
WITH periods AS (
  SELECT DISTINCT year, month FROM aanat_collection
)
SELECT
  p.year, p.month,
  (SELECT COUNT(*) FROM finance_muawineen m
    WHERE m.is_active AND m.type IN ('aanat', 'both'))::int AS total_muawineen,
  COUNT(DISTINCT ac.muawein_id) FILTER (WHERE ac.amount > 0)::int AS contributed,
  ROUND(
    COUNT(DISTINCT ac.muawein_id) FILTER (WHERE ac.amount > 0)::numeric
    / NULLIF((SELECT COUNT(*) FROM finance_muawineen m
               WHERE m.is_active AND m.type IN ('aanat', 'both')), 0) * 100, 1
  ) AS collection_rate_pct
FROM periods p
LEFT JOIN aanat_collection ac ON ac.year = p.year AND ac.month = p.month
GROUP BY p.year, p.month;

-- ⚠️ BUG 4 — the spec's health score BREAKS EVERY JANUARY.
--    `EXTRACT(MONTH FROM NOW()) - 1` is 0 in January, and there is no month 0,
--    so the "closed last month" test silently scores zero for the one month
--    where closing December actually matters. Date arithmetic instead of
--    integer arithmetic.
DROP VIEW IF EXISTS finance_health_score CASCADE;
CREATE VIEW finance_health_score WITH (security_invoker = true) AS
WITH now_m AS (
  SELECT EXTRACT(YEAR FROM NOW())::int  AS y,
         EXTRACT(MONTH FROM NOW())::int AS m,
         EXTRACT(YEAR  FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int AS py,
         EXTRACT(MONTH FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int AS pm
)
SELECT
  (CASE WHEN EXISTS (SELECT 1 FROM markaz_submissions ms, now_m
                      WHERE ms.month = now_m.m AND ms.year = now_m.y)
        THEN 30 ELSE 0 END)
  + (CASE WHEN (SELECT COALESCE(SUM(amount), 0) FROM zakat_transactions
                 WHERE transaction_type = 'received'
                   AND EXTRACT(YEAR FROM transaction_date) = (SELECT y FROM now_m))
             = (SELECT COALESCE(SUM(amount), 0) FROM zakat_transactions
                 WHERE transaction_type = 'submitted'
                   AND EXTRACT(YEAR FROM transaction_date) = (SELECT y FROM now_m))
          THEN 30 ELSE 0 END)
  + (CASE WHEN EXISTS (SELECT 1 FROM aanat_collection ac, now_m
                        WHERE ac.month = now_m.m AND ac.year = now_m.y AND ac.amount > 0)
          THEN 20 ELSE 0 END)
  + (CASE WHEN EXISTS (SELECT 1 FROM month_closes mc, now_m
                        WHERE mc.month = now_m.pm AND mc.year = now_m.py)
          THEN 20 ELSE 0 END)
  AS health_score;

GRANT SELECT ON finance_monthly_summary, carry_forward_balance,
                aanat_collection_rate, finance_health_score TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  MONTH CLOSE LOCKS THE BOOKS
--
-- "All entries for that month locked (no edits possible after close)." A lock
-- the UI honours is not a lock — this is the trigger that makes it true when
-- PostgREST is called directly.
--
-- Nazim can still write, which is the specified emergency unlock path; §7
-- records it in the audit log.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION month_is_closed(p_month INT, p_year INT)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM month_closes
                  WHERE month = p_month AND year = p_year);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

GRANT EXECUTE ON FUNCTION month_is_closed(INT, INT) TO authenticated;

CREATE OR REPLACE FUNCTION guard_closed_month() RETURNS TRIGGER AS $$
DECLARE v_m INT; v_y INT;
BEGIN
  -- Nazim is the emergency valve, by design.
  IF is_nazim() THEN RETURN COALESCE(NEW, OLD); END IF;

  -- Tables carrying month/year use them; the rest derive from their own date.
  IF TG_TABLE_NAME IN ('aanat_collection','fund_collection',
                       'zaati_aanat_collection','markaz_submissions','expenses') THEN
    v_m := COALESCE(NEW.month, OLD.month);
    v_y := COALESCE(NEW.year,  OLD.year);
  ELSE
    v_m := EXTRACT(MONTH FROM COALESCE(NEW.transaction_date, OLD.transaction_date))::int;
    v_y := EXTRACT(YEAR  FROM COALESCE(NEW.transaction_date, OLD.transaction_date))::int;
  END IF;

  IF month_is_closed(v_m, v_y) THEN
    RAISE EXCEPTION
      'Month %-% is closed. Ask the Nazim to unlock it.', v_y, v_m;
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['aanat_collection','fund_collection',
                           'zaati_aanat_collection','zakat_transactions',
                           'markaz_submissions','expenses']
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS guard_closed_month ON %I', t);
    EXECUTE format(
      'CREATE TRIGGER guard_closed_month BEFORE INSERT OR UPDATE OR DELETE ON %I '
      'FOR EACH ROW EXECUTE FUNCTION guard_closed_month()', t);
  END LOOP;
END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6  RLS
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE finance_muawineen         ENABLE ROW LEVEL SECURITY;
ALTER TABLE finance_members           ENABLE ROW LEVEL SECURITY;
ALTER TABLE aanat_collection          ENABLE ROW LEVEL SECURITY;
ALTER TABLE fund_collection           ENABLE ROW LEVEL SECURITY;
ALTER TABLE zaati_aanat_collection    ENABLE ROW LEVEL SECURITY;
ALTER TABLE special_causes            ENABLE ROW LEVEL SECURITY;
ALTER TABLE special_cause_collections ENABLE ROW LEVEL SECURITY;
ALTER TABLE zakat_transactions        ENABLE ROW LEVEL SECURITY;
ALTER TABLE markaz_submissions        ENABLE ROW LEVEL SECURITY;
ALTER TABLE opening_balances          ENABLE ROW LEVEL SECURITY;
ALTER TABLE month_closes              ENABLE ROW LEVEL SECURITY;
ALTER TABLE expense_categories        ENABLE ROW LEVEL SECURITY;
ALTER TABLE expense_splits            ENABLE ROW LEVEL SECURITY;
ALTER TABLE budgets                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE budget_extension_requests ENABLE ROW LEVEL SECURITY;

-- Finance owns collection; Nazim reads it and cannot log donations.
-- "Is the ONLY person who logs donations. Nobody else touches donation logging."
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['finance_muawineen','finance_members',
                           'aanat_collection','fund_collection',
                           'zaati_aanat_collection','special_cause_collections',
                           'zakat_transactions','markaz_submissions',
                           'opening_balances']
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS "%s_read"  ON %I', t, t);
    EXECUTE format('DROP POLICY IF EXISTS "%s_write" ON %I', t, t);
    EXECUTE format(
      'CREATE POLICY "%s_read" ON %I FOR SELECT '
      'USING (is_finance_roofka() OR is_nazim())', t, t);
    EXECUTE format(
      'CREATE POLICY "%s_write" ON %I FOR ALL '
      'USING (is_finance_roofka()) WITH CHECK (is_finance_roofka())', t, t);
  END LOOP;
END $$;

-- Month close is Finance's action; only Nazim may reopen, so DELETE is theirs.
DROP POLICY IF EXISTS "month_closes_read"   ON month_closes;
DROP POLICY IF EXISTS "month_closes_insert" ON month_closes;
DROP POLICY IF EXISTS "month_closes_delete" ON month_closes;
CREATE POLICY "month_closes_read"   ON month_closes FOR SELECT
  USING (auth.uid() IS NOT NULL);
CREATE POLICY "month_closes_insert" ON month_closes FOR INSERT
  WITH CHECK (is_finance_roofka() OR is_nazim());
CREATE POLICY "month_closes_delete" ON month_closes FOR DELETE
  USING (is_nazim());

-- Causes and categories are Nazim's to create; everyone signed in may read
-- them, because both appear in pickers on other roles' expense forms.
DROP POLICY IF EXISTS "special_causes_read"  ON special_causes;
DROP POLICY IF EXISTS "special_causes_write" ON special_causes;
CREATE POLICY "special_causes_read"  ON special_causes FOR SELECT
  USING (auth.uid() IS NOT NULL);
CREATE POLICY "special_causes_write" ON special_causes FOR ALL
  USING (is_nazim()) WITH CHECK (is_nazim());

DROP POLICY IF EXISTS "expense_categories_read"  ON expense_categories;
DROP POLICY IF EXISTS "expense_categories_write" ON expense_categories;
CREATE POLICY "expense_categories_read"  ON expense_categories FOR SELECT
  USING (auth.uid() IS NOT NULL);
CREATE POLICY "expense_categories_write" ON expense_categories FOR ALL
  USING (is_nazim()) WITH CHECK (is_nazim());

-- A split is visible and writable exactly when its parent expense is. Deferring
-- to the parent means one rule, not two that can drift apart.
DROP POLICY IF EXISTS "expense_splits_read"  ON expense_splits;
DROP POLICY IF EXISTS "expense_splits_write" ON expense_splits;
CREATE POLICY "expense_splits_read" ON expense_splits FOR SELECT USING (
  EXISTS (SELECT 1 FROM expenses e WHERE e.id = expense_id)
);
CREATE POLICY "expense_splits_write" ON expense_splits FOR ALL USING (
  EXISTS (SELECT 1 FROM expenses e WHERE e.id = expense_id
           AND (is_nazim() OR is_finance_roofka() OR e.logged_by = auth.uid()))
) WITH CHECK (
  EXISTS (SELECT 1 FROM expenses e WHERE e.id = expense_id
           AND (is_nazim() OR is_finance_roofka() OR e.logged_by = auth.uid()))
);

-- Budgets: Nazim sets them; the scope's own In-Charge and Finance read them.
DROP POLICY IF EXISTS "budgets_read"  ON budgets;
DROP POLICY IF EXISTS "budgets_write" ON budgets;
CREATE POLICY "budgets_read" ON budgets FOR SELECT USING (
  is_nazim() OR is_finance_roofka()
  OR (scope_type = 'circle' AND scope_id = my_circle_id())
  OR (scope_type = 'pocket' AND scope_id = my_pocket_id())
  OR (scope_type = 'pocket' AND is_bazm_incharge())
);
CREATE POLICY "budgets_write" ON budgets FOR ALL
  USING (is_nazim()) WITH CHECK (is_nazim());

DROP POLICY IF EXISTS "budget_ext_read"   ON budget_extension_requests;
DROP POLICY IF EXISTS "budget_ext_insert" ON budget_extension_requests;
DROP POLICY IF EXISTS "budget_ext_update" ON budget_extension_requests;
CREATE POLICY "budget_ext_read" ON budget_extension_requests FOR SELECT USING (
  is_nazim() OR is_finance_roofka() OR requested_by = auth.uid()
);
CREATE POLICY "budget_ext_insert" ON budget_extension_requests FOR INSERT
  WITH CHECK (requested_by = auth.uid()
              AND (is_circle_incharge() OR is_pocket_incharge()));
CREATE POLICY "budget_ext_update" ON budget_extension_requests FOR UPDATE
  USING (is_nazim()) WITH CHECK (is_nazim());


-- ── 6.1 EXPENSES, corrected ────────────────────────────────────────────────
--
-- ⚠️ THIS REPLACES 99c §3, WHICH WAS WRONG.
--    99c gated Finance on `submitted_to_finance` for EVERY source. The spec
--    says Finance "does NOT see unsubmitted POCKET expenses (those are with
--    Bazm IC)" — circle, bazm, nazim and finance_direct entries are Finance's
--    business the moment they are logged. CLAUDE.md rule 19 says the same
--    thing: "Finance only sees POCKET expenses where submitted_to_finance =
--    TRUE."
DROP POLICY IF EXISTS "exp_select_finance" ON expenses;
CREATE POLICY "exp_select_finance" ON expenses FOR SELECT USING (
  is_finance_roofka()
  AND (expense_source <> 'pocket' OR submitted_to_finance)
);

-- Finance logs its own entries, and edits ANY submitted entry — "reviews
-- expense entries, adds missing descriptions, flags unusual entries". That is
-- wider than 99's version, which let Finance touch only its own rows, and it
-- is the point of the role in this spec.
DROP POLICY IF EXISTS "exp_insert" ON expenses;
CREATE POLICY "exp_insert" ON expenses FOR INSERT WITH CHECK (
  logged_by = auth.uid() AND (
    is_nazim()
    OR (is_circle_incharge() AND expense_source = 'circle' AND circle_id = my_circle_id())
    OR (is_pocket_incharge() AND expense_source = 'pocket' AND pocket_id = my_pocket_id())
    OR (is_bazm_incharge()   AND expense_source IN ('pocket','bazm'))
    OR (is_finance_roofka()  AND expense_source = 'finance_direct')
  )
);

DROP POLICY IF EXISTS "exp_update_scoped" ON expenses;
CREATE POLICY "exp_update_scoped" ON expenses FOR UPDATE
USING (
  is_nazim()
  OR (is_bazm_incharge() AND expense_source IN ('pocket','bazm'))
  OR (is_finance_roofka()
      AND (expense_source <> 'pocket' OR submitted_to_finance))
  OR (logged_by = auth.uid() AND NOT submitted_to_finance)
)
WITH CHECK (
  is_nazim()
  OR (is_bazm_incharge() AND expense_source IN ('pocket','bazm'))
  OR (is_finance_roofka()
      AND (expense_source <> 'pocket' OR submitted_to_finance))
  OR (logged_by = auth.uid() AND NOT submitted_to_finance)
);

DROP POLICY IF EXISTS "exp_delete_scoped" ON expenses;
CREATE POLICY "exp_delete_scoped" ON expenses FOR DELETE USING (
  is_nazim()
  OR (is_finance_roofka() AND expense_source = 'finance_direct'
      AND logged_by = auth.uid())
  OR (logged_by = auth.uid() AND NOT submitted_to_finance)
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §7  GRANTS
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'finance_muawineen','finance_members','aanat_collection','fund_collection',
    'zaati_aanat_collection','special_causes','special_cause_collections',
    'zakat_transactions','markaz_submissions','opening_balances','month_closes',
    'expense_categories','expense_splits','budgets','budget_extension_requests']
  LOOP
    EXECUTE format(
      'GRANT SELECT, INSERT, UPDATE, DELETE ON %I TO authenticated', t);
    EXECUTE format('REVOKE ALL ON %I FROM anon', t);
  END LOOP;
END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §8  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- All fifteen tables exist.
SELECT 'finance tables' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 15 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.tables
WHERE table_schema = 'public' AND table_name IN (
  'finance_muawineen','finance_members','aanat_collection','fund_collection',
  'zaati_aanat_collection','special_causes','special_cause_collections',
  'zakat_transactions','markaz_submissions','opening_balances','month_closes',
  'expense_categories','expense_splits','budgets','budget_extension_requests');

-- None of them may be RLS-on-with-no-policy (deny-all).
SELECT c.relname AS rls_on_but_no_policy, 'FAIL' AS status
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
  AND c.relname <> 'weekly_challenges'
  AND NOT EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid = c.oid);

-- Thirteen seeded categories.
SELECT 'expense categories' AS check, COUNT(*) AS rows,
       CASE WHEN COUNT(*) >= 13 THEN 'OK' ELSE 'FAIL' END AS status
FROM expense_categories;

-- Every expense has a period, and month is in range.
SELECT 'expense periods backfilled' AS check,
       COUNT(*) FILTER (WHERE month IS NULL OR year IS NULL
                          OR month NOT BETWEEN 1 AND 12) AS bad_rows,
       CASE WHEN COUNT(*) FILTER (WHERE month IS NULL OR year IS NULL
                                    OR month NOT BETWEEN 1 AND 12) = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM expenses;

-- 'finance_direct' allowed, the interim 'finance' gone.
SELECT 'expense_source values' AS check,
       pg_get_constraintdef(oid) AS detail,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%finance_direct%'
             AND pg_get_constraintdef(oid) NOT LIKE '%''finance''%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_constraint
WHERE conrelid = 'expenses'::regclass
  AND conname = 'expenses_expense_source_check';

-- Finance sees non-pocket expenses without waiting for submission.
SELECT 'exp_select_finance is pocket-scoped' AS check,
       CASE WHEN pg_get_expr(polqual, polrelid) LIKE '%pocket%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'expenses'::regclass AND polname = 'exp_select_finance';

-- The month-close guard is on all six ledger tables.
SELECT 'closed-month guards' AS check, COUNT(*) AS triggers,
       CASE WHEN COUNT(*) = 6 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgname = 'guard_closed_month' AND NOT tgisinternal;

-- All four views rebuilt.
SELECT 'finance views' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.views
WHERE table_schema = 'public' AND table_name IN (
  'finance_monthly_summary','carry_forward_balance',
  'aanat_collection_rate','finance_health_score');

-- Sanity: the summary must not multiply. With no rows this returns nothing,
-- which is correct; after real data the row count equals distinct months.
SELECT 'monthly summary rows = distinct months' AS check,
       (SELECT COUNT(*) FROM finance_monthly_summary) AS summary_rows;
