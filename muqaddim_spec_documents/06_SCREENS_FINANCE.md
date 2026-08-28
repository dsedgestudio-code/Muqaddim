# Finance Department Screens — Complete Spec

Finance is a responsibility assigned to a Roofka. They belong to a circle like everyone else but get the Finance tab. Finance is the final quality gate for all money movement in the org.

---

## Core Principles
- Finance Roofka is the only person who logs donations and manages the collection side
- Circle IC and Bazm IC log their own expenses — Finance sees them after submission
- Finance Roofka is the quality gate — reviews, completes missing info, generates reports
- Nazim sees Finance in read-only + can edit anything missed
- Monthly carry-forward balance means the system always knows the true opening balance
- Finance month close locks entries and generates the monthly report automatically

---

## Who Logs What — Master Rules

### Circle In-Charge
- Logs expenses for circle-level activities (programs, events, transport etc.)
- Uses the expense form in their Circle tab — NOT the Finance tab
- Can split an expense across multiple categories
- Can link expense to a specific program
- On save: expense inserted with `expense_source = 'circle'`, `submitted_to_finance = FALSE`
- Expense sits in a pending state until Bazm IC or Finance reviews
- Circle IC does NOT see Finance tab at all
- Circle IC sees ONE thing from Finance: their circle's budget progress bar on their dashboard

### Pocket In-Charge
- Logs expenses for pocket-level activities
- Uses the expense form in their Pocket tab — NOT the Finance tab
- Same split + program link options as Circle IC
- On save: expense inserted with `expense_source = 'pocket'`, `submitted_to_finance = FALSE`
- Goes to Bazm In-Charge for review before Finance sees it
- Pocket IC does NOT see Finance tab at all
- Pocket IC sees ONE thing from Finance: their pocket's budget progress bar on their dashboard

### Bazm In-Charge
- Reviews ALL pocket expenses from all pockets under them
- From Bazm tab → Expenses Review screen
- Can edit description if missing, correct category if wrong
- Taps "Submit to Finance" — sets `submitted_to_finance = TRUE` for all reviewed pocket expenses
- Finance Roofka now sees them in their Expenses tab
- Bazm IC also logs their own Bazm-level expenses directly to Finance (no review needed)
- `expense_source = 'bazm'` for Bazm IC's own expenses, `submitted_to_finance = TRUE` immediately

### Nazim
- Logs expenses the same way Circle IC does — using a shared expense form
- Nazim's expenses: `expense_source = 'nazim'`, `submitted_to_finance = TRUE` immediately
- Nazim also sees full Finance tab (read + edit everything)
- Can edit any entry Finance Roofka missed
- Can unlock closed months (emergency only — logged in audit)
- Can approve budget extension requests from Circle/Pocket ICs

### Finance Roofka
- Sees ALL submitted expenses (`submitted_to_finance = TRUE`) from all sources
- Does NOT see unsubmitted pocket expenses (those are with Bazm IC)
- Logs all donation types: Aanat, Fund, Zaati Aanat, Zakat, Special Causes
- Reviews expense entries — adds missing descriptions, flags unusual entries for Nazim
- Closes the month → locks all entries → generates PDF report → sends to Nazim
- Is the ONLY person who logs donations. Nobody else touches donation logging.

### Expense flow summary:
```
Pocket IC logs expense
  → Bazm IC reviews + submits to Finance
    → Finance Roofka sees it, reviews, closes month

Circle IC logs expense
  → Finance Roofka sees it immediately, reviews, closes month

Bazm IC logs own expense
  → Finance Roofka sees it immediately

Nazim logs expense
  → Finance Roofka sees it immediately

Finance Roofka logs donations
  → Goes directly into Finance ledger
```

---

## Supabase Schema

```sql
-- Muawineen list (managed by Finance, no pre-seeding)
CREATE TABLE finance_muawineen (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id   UUID NOT NULL REFERENCES profiles(id),
  circle_id   UUID NOT NULL REFERENCES circles(id),  -- each muawein belongs to a circle
  name        TEXT NOT NULL,
  type        TEXT NOT NULL CHECK (type IN ('aanat', 'fund', 'both')),
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (roofka_id, name)
);

-- Zaati Aanat members (managed by Finance)
CREATE TABLE finance_members (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id   UUID NOT NULL REFERENCES profiles(id),
  name        TEXT NOT NULL,
  member_type TEXT NOT NULL CHECK (member_type IN ('rufaqa', 'karkunan')),
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (roofka_id, name)
);

-- Aanat collection
CREATE TABLE aanat_collection (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  muawein_id    UUID NOT NULL REFERENCES finance_muawineen(id),
  month         INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year          INT NOT NULL,
  amount        NUMERIC(10,2) NOT NULL DEFAULT 0,
  collected_on  DATE DEFAULT CURRENT_DATE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (muawein_id, month, year)
);

-- Fund collection
CREATE TABLE fund_collection (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  donor_name    TEXT NOT NULL,
  month         INT NOT NULL,
  year          INT NOT NULL,
  amount        NUMERIC(10,2) NOT NULL,
  description   TEXT,
  collected_on  DATE DEFAULT CURRENT_DATE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Zaati Aanat collection
CREATE TABLE zaati_aanat_collection (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  member_id     UUID NOT NULL REFERENCES finance_members(id),
  month         INT NOT NULL,
  year          INT NOT NULL,
  amount        NUMERIC(10,2) NOT NULL DEFAULT 0,
  collected_on  DATE DEFAULT CURRENT_DATE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (member_id, month, year)
);

-- Special cause collections (Palestine Fund etc.)
CREATE TABLE special_cause_collections (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  cause_id      UUID NOT NULL REFERENCES special_causes(id),
  donor_name    TEXT NOT NULL,
  amount        NUMERIC(10,2) NOT NULL,
  collected_on  DATE DEFAULT CURRENT_DATE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Special causes (created by Nazim)
CREATE TABLE special_causes (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT NOT NULL UNIQUE,  -- e.g. 'Palestine Fund'
  description TEXT,
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_by  UUID NOT NULL REFERENCES profiles(id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Zakat transactions
CREATE TABLE zakat_transactions (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id         UUID NOT NULL REFERENCES profiles(id),
  transaction_type  TEXT NOT NULL CHECK (transaction_type IN ('received', 'submitted')),
  donor_or_payee    TEXT NOT NULL,
  amount            NUMERIC(10,2) NOT NULL,
  transaction_date  DATE NOT NULL DEFAULT CURRENT_DATE,
  notes             TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Expenses (from all sources)
CREATE TABLE expenses (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id             UUID NOT NULL REFERENCES profiles(id),
  circle_id             UUID REFERENCES circles(id),
  pocket_id             UUID REFERENCES pockets(id),
  category              TEXT NOT NULL,
  description           TEXT NOT NULL,
  amount                NUMERIC(10,2) NOT NULL,
  month                 INT NOT NULL,
  year                  INT NOT NULL,
  expense_date          DATE NOT NULL DEFAULT CURRENT_DATE,
  expense_source        TEXT NOT NULL DEFAULT 'finance_direct'
                        CHECK (expense_source IN ('circle', 'pocket', 'bazm', 'nazim', 'finance_direct')),
  linked_program_id     UUID REFERENCES programs(id),
  is_split              BOOLEAN NOT NULL DEFAULT FALSE,
  submitted_to_finance  BOOLEAN NOT NULL DEFAULT FALSE,
  submitted_at          TIMESTAMPTZ,
  reviewed_by_bazm      UUID REFERENCES profiles(id),
  flagged_for_nazim     BOOLEAN NOT NULL DEFAULT FALSE,
  flagged_note          TEXT,
  notes                 TEXT,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Expense splits (when is_split = TRUE)
CREATE TABLE expense_splits (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  expense_id  UUID NOT NULL REFERENCES expenses(id) ON DELETE CASCADE,
  category    TEXT NOT NULL,
  amount      NUMERIC(10,2) NOT NULL,
  description TEXT
);

-- Markaz submissions
CREATE TABLE markaz_submissions (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  month         INT NOT NULL,
  year          INT NOT NULL,
  amount        NUMERIC(10,2) NOT NULL,
  submitted_on  DATE NOT NULL DEFAULT CURRENT_DATE,
  description   TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Opening balance (logged once per year)
CREATE TABLE opening_balances (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id   UUID NOT NULL REFERENCES profiles(id),
  year        INT NOT NULL UNIQUE,
  amount      NUMERIC(10,2) NOT NULL,
  description TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Month close (locks entries, generates report)
CREATE TABLE month_closes (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  roofka_id     UUID NOT NULL REFERENCES profiles(id),
  month         INT NOT NULL,
  year          INT NOT NULL,
  closed_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  closing_balance NUMERIC(10,2) NOT NULL,
  report_pdf_url  TEXT,
  UNIQUE (month, year)
);

-- Expense categories (pre-seeded)
CREATE TABLE expense_categories (
  id    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name  TEXT NOT NULL UNIQUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO expense_categories (name) VALUES
('Event'),('Credit Fund'),('Dawati Program'),('Entertainment'),
('Markaz'),('Sport'),('Stationary'),('Tarbiati Program'),
('Transport'),('Utility'),('Asset'),('Bazm e Saathi'),('Others');
```

---

## Computed Views

```sql
-- Monthly summary (always live)
CREATE VIEW finance_monthly_summary AS
SELECT
  COALESCE(SUM(ac.amount), 0) AS total_aanat,
  COALESCE(SUM(fc.amount), 0) AS total_fund,
  COALESCE(SUM(zac.amount), 0) AS total_zaati_aanat,
  COALESCE(SUM(zt.amount) FILTER (WHERE zt.transaction_type = 'received'), 0) AS total_zakat_received,
  COALESCE(SUM(e.amount) FILTER (WHERE e.submitted_to_finance = TRUE), 0) AS total_expenses,
  COALESCE(SUM(zt.amount) FILTER (WHERE zt.transaction_type = 'submitted'), 0) AS total_zakat_submitted,
  COALESCE(SUM(ms.amount), 0) AS total_markaz,
  DATE_TRUNC('month', NOW()) AS month
FROM aanat_collection ac
FULL JOIN fund_collection fc ON TRUE
FULL JOIN zaati_aanat_collection zac ON TRUE
FULL JOIN zakat_transactions zt ON TRUE
FULL JOIN expenses e ON TRUE
FULL JOIN markaz_submissions ms ON TRUE;

-- Carry-forward balance
CREATE VIEW carry_forward_balance AS
WITH monthly_net AS (
  SELECT
    year, month,
    SUM(inflow) - SUM(outflow) AS net
  FROM (
    SELECT year, month, amount AS inflow, 0 AS outflow FROM aanat_collection
    UNION ALL
    SELECT year, month, amount, 0 FROM fund_collection
    UNION ALL
    SELECT year, month, amount, 0 FROM zaati_aanat_collection
    UNION ALL
    SELECT EXTRACT(YEAR FROM transaction_date)::INT, 
           EXTRACT(MONTH FROM transaction_date)::INT,
           amount, 0 FROM zakat_transactions WHERE transaction_type = 'received'
    UNION ALL
    SELECT year, month, 0, amount FROM expenses WHERE submitted_to_finance = TRUE
    UNION ALL
    SELECT EXTRACT(YEAR FROM transaction_date)::INT,
           EXTRACT(MONTH FROM transaction_date)::INT,
           0, amount FROM zakat_transactions WHERE transaction_type = 'submitted'
    UNION ALL
    SELECT year, month, 0, amount FROM markaz_submissions
  ) all_transactions
  GROUP BY year, month
)
SELECT
  year, month,
  SUM(net) OVER (ORDER BY year, month ROWS UNBOUNDED PRECEDING) AS cumulative_balance
FROM monthly_net;

-- Aanat collection rate (per month)
CREATE VIEW aanat_collection_rate AS
SELECT
  ac.month, ac.year,
  COUNT(DISTINCT m.id) AS total_muawineen,
  COUNT(DISTINCT ac.muawein_id) FILTER (WHERE ac.amount > 0) AS contributed,
  ROUND(
    COUNT(DISTINCT ac.muawein_id) FILTER (WHERE ac.amount > 0)::NUMERIC /
    NULLIF(COUNT(DISTINCT m.id), 0) * 100, 1
  ) AS collection_rate_pct
FROM finance_muawineen m
LEFT JOIN aanat_collection ac ON ac.muawein_id = m.id
GROUP BY ac.month, ac.year;

-- Finance health score
CREATE VIEW finance_health_score AS
SELECT
  CASE WHEN EXISTS (SELECT 1 FROM markaz_submissions 
    WHERE month = EXTRACT(MONTH FROM NOW()) AND year = EXTRACT(YEAR FROM NOW())) 
    THEN 30 ELSE 0 END
  +
  CASE WHEN (
    SELECT COALESCE(SUM(amount),0) FROM zakat_transactions WHERE transaction_type='received'
    AND EXTRACT(YEAR FROM transaction_date) = EXTRACT(YEAR FROM NOW())
  ) = (
    SELECT COALESCE(SUM(amount),0) FROM zakat_transactions WHERE transaction_type='submitted'
    AND EXTRACT(YEAR FROM transaction_date) = EXTRACT(YEAR FROM NOW())
  ) THEN 30 ELSE 0 END
  +
  CASE WHEN EXISTS (SELECT 1 FROM aanat_collection 
    WHERE month = EXTRACT(MONTH FROM NOW()) AND year = EXTRACT(YEAR FROM NOW())
    AND amount > 0) 
    THEN 20 ELSE 0 END
  +
  CASE WHEN EXISTS (SELECT 1 FROM month_closes
    WHERE month = EXTRACT(MONTH FROM NOW()) - 1 AND year = EXTRACT(YEAR FROM NOW()))
    THEN 20 ELSE 0 END
  AS health_score;
```

---

## Screen 1: Finance Dashboard (`finance_screen.dart`)

### App Bar: "Finance"
Right: CSV Export icon + "Close Month" button (only after 25th)

### Top: Real-time Final Summary Card
Always visible. One tap to expand/collapse.
Matches Excel Final Summary exactly:

```
📥 COLLECTION
  Aanat:              PKR X
  Fund:               PKR X
  Zaati Aanat:        PKR X
  Zakat Received:     PKR X
  [Cause Name]:       PKR X  (for each active special cause)
  TOTAL INFLOW:       PKR X

📤 EXPENSES
  General Expenses:   PKR X
  Zakat Submitted:    PKR X
  TOTAL OUTFLOW:      PKR X

🏛 MARKAZ:            PKR X

💰 NET BALANCE:       PKR X  (sky blue if +, red if -)
```

Floating "Summary" button on every Finance tab — tap from anywhere to see this.

### Carry-Forward Balance Card
Below summary card:
```
Opening Balance (Jan 2026):  PKR 4,500
+ Total Inflow to date:      PKR 61,985
- Total Outflow to date:     PKR 45,500
= Current Balance:           PKR 20,985
```

### Finance Health Score
Progress ring (sky blue, 0-100).
Below ring: what's dragging the score down.
"Submit Markaz to gain +30 points."

### Year-to-Date Card
Always visible:
- Total collected since January
- Total spent since January
- Total sent to Markaz
- Current balance

### Donation Velocity Card
"This week: PKR X collected. Last week: PKR X. Trend: ↑ 23%"
Simple. No chart. Just the number and direction.

### Aanat Collection Rate Card
"This month: 18 of 28 Muawineen contributed — 64%"

### 4 Tabs
**Collection | Expenses | Zakat | Markaz**

---

## Tab 1: Collection

### Sub-tabs: Aanat | Fund | Zaati Aanat | Special Causes

---

### Aanat Sub-tab

Month chip row (Jan–Dec). Selected = sky blue.

**Muawineen grouped by circle:**
```
CENTRAL CIRCLE
  [Name 1] — PKR 500 ✓
  [Name 2] — PKR 0 —
  Total: PKR 500

NORTH CIRCLE
  [Name 3] — PKR 300 ✓
  Total: PKR 300

GRAND TOTAL: PKR 800
```

Tap any muawein row → Log Aanat bottom sheet:
```
Muawein: [pre-filled]
Circle:  [pre-filled]
Month:   [pre-filled]
Amount:  [number input]
Date:    [date picker]
Notes:   [optional]
[Save]
```

**Bulk entry option:**
Long-press a muawein → "Log Multiple Months"
Select months (checkboxes Jan–Dec).
Enter amount (same for all or per month toggle).
One submit. Saves one entry per selected month.
Use case: muawein pays 6 months at once.

Top right: "Manage Muawineen" → CRUD screen (name, circle assignment, type, active toggle).

---

### Fund Sub-tab

Month filter chips.
List of fund entries for selected month. Sorted by date DESC.
Each: donor name, amount, description, date. Swipe → delete. Tap → edit.

FAB: "+ Log Fund"
```
Donor Name:   [text]
Month:        [dropdown]
Amount:       [number]
Description:  [text, prominent]
Date:         [date picker]
Notes:        [optional]
[Save]
```

---

### Zaati Aanat Sub-tab

Year selector at top.
Two sections: RUFAQA and KARKUNAN.

Grid view: member rows, 12 month columns.
Each cell: amount or "—". Tap → log that month.
Total column per member. Total row per month.

Top right: "Manage Members" → CRUD (name, type, active).

---

### Special Causes Sub-tab

One card per active special cause.
Each cause card:
- Cause name (large, navy)
- Total collected (big number, sky blue)
- List of entries below: donor, amount, date
- FAB per cause: "+ Log Donation"

Log donation bottom sheet:
```
Cause:       [pre-filled]
Donor Name:  [text]
Amount:      [number]
Date:        [date picker]
Notes:       [optional]
[Save]
```

Special cause dashboard (tap cause card to expand):
- Total collected
- Entry list with full CRUD
- CSV export for this cause only
- Completely separate from general Finance totals

---

## Tab 2: Expenses

### Filters
Month chip row + Category dropdown + Source filter (All / Circle / Pocket / Bazm / Direct)

### Expense List
Each expense card:
- Source badge (circle name / pocket name / direct)
- Category badge (coloured pill)
- Description (prominent)
- Linked program (if any): small tag below description
- Amount (right-aligned, Poppins SemiBold)
- Split indicator: "Split: 2 categories" if is_split = TRUE
- Flag icon (red) if flagged_for_nazim = TRUE
- Date
- Tap → edit (Finance can edit anything)
- Swipe left → delete

**Flagged entries** shown with red left border. Finance adds note and flags for Nazim's attention.

### Monthly Total
Pinned at bottom: "Total Expenses — [Month]: PKR X"

### FAB: "+ Log Expense"
```
Source:       [Circle / Pocket / Direct — pre-selected based on context]
Linked to Program? [toggle]
  → if yes: dropdown of this month's programs
Category:     [dropdown]
Description:  [text, required, prominent]
Amount:       [number, required]
Split?        [toggle]
  → if yes: add rows (category + amount each)
  → totals must match
Month:        [dropdown]
Date:         [date picker]
Flag for Nazim? [toggle]
  → if yes: note field appears
Notes:        [optional]
[Save]
```

---

## Tab 3: Zakat

### Summary Card (top)
```
Zakat Received:    PKR 72,000
Zakat Submitted:   PKR 72,000
Outstanding:       PKR 0 ✓
```
If outstanding > 0: persistent red warning card. Cannot be dismissed until resolved.
"PKR X Zakat received but not yet submitted to Markaz."

### Two Sections: RECEIVED | SUBMITTED TO MARKAZ

Each entry: donor/payee, amount, date. Swipe → delete. Tap → edit.

FAB: "+ Log Zakat"
```
Type:         [Received / Submitted — radio]
Donor/Payee:  [text]
Amount:       [number]
Date:         [date picker]
Notes:        [optional]
[Save]
```

### Annual Zakat Report
"Generate Annual Zakat Report" button (appears in December or when Nazim requests).
PDF: total received month by month, total submitted, net balance. Permanent record.

---

## Tab 4: Markaz

### Summary
Total submitted this year: PKR X
Monthly breakdown list.

### Entry list
Each: month, amount, date, description. Swipe → delete.

### FAB: "+ Log Submission"
```
Month:        [dropdown]
Amount:       [number]
Date:         [date picker]
Description:  [text]
[Save]
```

### Markaz Submission History
All-time list. Running total at bottom.
"Total ever submitted to Markaz: PKR X"
Permanent, never deleted. One tap proof of any submission.

---

## Month Close (`month_close_flow.dart`)

Triggered by "Close Month" button in app bar (visible after 25th of month).

**Step 1: Pre-close checklist**
System checks:
- Any unsubmitted pocket expenses? (Bazm must submit first)
- Zakat balance = zero?
- Markaz submitted for this month?
- Any unflagged entries?
Shows checklist. Finance can proceed even with warnings (except unsubmitted pocket expenses — those must be resolved first).

**Step 2: Closing summary**
Shows full month summary — all inflow, outflow, closing balance.
"This will lock all entries for [Month]. Are you sure?"

**Step 3: Confirm**
On confirm:
- All entries for that month locked (no edits possible after close)
- Closing balance recorded in `month_closes`
- Monthly PDF report auto-generated
- Report sent to Nazim
- Next month opens with carry-forward balance

**Locked entry indicator:**
Closed month entries show a lock icon. Cannot be edited. Only Nazim can unlock (emergency only, logged in audit).

---

## Monthly Finance Report (Auto-Generated PDF)

Generated on month close. Template:

```
MONTHLY FINANCIAL REPORT
[Area Name] — [Month Year]

OPENING BALANCE (from previous month):  PKR X

INFLOW
  Aanat                     PKR X
    [Circle breakdown]
  Fund                      PKR X
  Zaati Aanat               PKR X
    Rufaqa:  PKR X
    Karkunan: PKR X
  Zakat Received            PKR X
  [Special Cause Name]      PKR X
  ─────────────────────────────────
  TOTAL INFLOW              PKR X

OUTFLOW
  [Category]: PKR X  (one line per category with non-zero amount)
  ─────────────────────────────────
  TOTAL GENERAL EXPENSES    PKR X
  Zakat Submitted to Markaz PKR X
  Markaz Submission         PKR X
  ─────────────────────────────────
  TOTAL OUTFLOW             PKR X

CLOSING BALANCE             PKR X

Generated: [date]
Finance: [Finance Roofka name]
```

---

## Opening Balance Entry

First time Finance Roofka sets up the system OR at start of new year.
From Finance tab → More options → "Set Opening Balance"
```
Year:         [current year — non-editable]
Amount:       [PKR X — funds carried from previous system/handover]
Description:  [e.g. "Remaining funds from Bazil Bhai" — text]
[Save]
```
Feeds into carry-forward balance calculation as the base.

---

## Finance Handover

When Finance responsibility transfers to new person.
Briefing card for incoming Finance:
- Current balance
- Outstanding Zakat balance (must be zero)
- Pending Markaz submission (if any)
- Open flagged entries (if any)
- Note from outgoing Finance
24hr overlap. Outgoing read-only. After 24hrs: outgoing reverts to regular member.

---

## Budget per Circle/Pocket

Set by Nazim in Circles/Bazm management screens.
Finance sees: budget per circle, actual spent, remaining.

Extension request flow:
1. Circle/Pocket IC goes over budget → notification sent to Nazim
2. Nazim approves/denies from their Finance view
3. If approved: new budget limit logged, Finance sees updated limit
4. Extension logged in audit trail

---

## Nazim Finance View

Same 4-tab structure. Key differences:
- Read-only for donations (cannot log)
- Full edit access for expenses (can fix what Finance missed)
- Can unlock closed months (emergency — logged in audit)
- "By Finance Roofka" filter (if multiple Finance people ever exist)
- Can create/deactivate special causes
- Can manage expense categories (add new, deactivate)
- Sees flagged entries highlighted with red border + note

---

## CSV Exports

| Export | Columns |
|--------|---------|
| Aanat | Circle, Muawein, Jan–Dec, Total |
| Fund | Donor, Month, Amount, Description, Date |
| Zaati Aanat | Member, Type, Jan–Dec, Total |
| Expenses | Date, Month, Source, Category, Description, Amount, Split, Flagged |
| Zakat | Type, Donor/Payee, Amount, Date |
| Markaz | Month, Amount, Date, Description |
| Special Cause | Cause, Donor, Amount, Date |
| Full Summary | Single page — matches Final Summary exactly |
| Annual Zakat | Month-by-month Zakat received + submitted |

Export modes:
- This month
- This quarter
- Year to date
- Custom date range
- By category
- By circle/source
