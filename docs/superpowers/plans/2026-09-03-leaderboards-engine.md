# Leaderboards — Engine Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the data layer for three leaderboards — members, circles, pockets — scored, snapshotted on a 10-day cadence, and readable by clients through points-free RPCs.

**Architecture:** One SQL patch adds a deactivation timestamp, two snapshot tables, deterministic period arithmetic, a scoring function, and a self-healing snapshot builder. Three `RETURNS TABLE` RPCs project the latest snapshot per board. The Dart half is a model and providers only — no widgets, which are Plan 2.

**Tech Stack:** PostgreSQL 15 (Supabase), pg_cron 1.6.4, Flutter, Riverpod (code-generated), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-09-03-leaderboards-design.md`

## Global Constraints

- **Rule 21 — no points, ever.** No RPC in this plan may have a points column in its `RETURNS TABLE` signature. Enforcement is the return type, never a caller remembering. `test/providers/rpc_shape_test.dart` must stay green.
- **Column is `rank_position`, never `position`.** `position` is a reserved word and a built-in Postgres function; patch 107 exists because that mistake shipped silently and ranked every row 0.
- **Patch number is `118`.** 117 is the highest existing (the promote-tool fix). The file is `supabase/118_leaderboard_engine.sql`.
- **Patches are idempotent and append-only.** `CREATE TABLE IF NOT EXISTS`, `DROP FUNCTION IF EXISTS` before `CREATE`, `ADD COLUMN IF NOT EXISTS`. Never edit an earlier patch.
- **Every patch ends with a `§ VERIFICATION` block** of `SELECT`s whose `status` column reads `OK` or `FAIL`. This is the codebase's convention and is how SQL logic is tested here.
- **Server-side functions are revoked from clients.** Anything that writes gets `REVOKE EXECUTE ... FROM PUBLIC, anon, authenticated`. Read RPCs get `GRANT ... TO authenticated` only.
- **All scores are year-to-date**, calendar year. The 10-day cadence controls publication, never the computation window.
- **Score:** `(attendances ÷ effective_members + programs_held) × consistency`
- **Consistency:** share of the circle's members with `member_engagement.streak >= 3`.
- **Effective members:** each member contributes the share of the year's programmes falling inside `[created_at, COALESCE(deactivated_at, now())]`.
- **Size floor:** a circle or pocket with fewer than **3** members is `is_ranked = false`.

## Prerequisite — done

`supabase/117_promote_is_an_admin_tool.sql` is applied and verified. It closed an unauthenticated privilege escalation (`promote_user_to_nazim` was SECURITY DEFINER and callable by `anon`, and the anon key ships in every build), and fixed the function, which had never worked — it wrote `profiles.role` without setting `muqaddim.privileged_op`, so `guard_profile_privileges()` raised on every real use. It is now editor-only, sets the flag, clears the office flags, nulls the scope, and writes an audit row. Verified by calling it inside a rolled-back transaction.

It matters to this plan only as numbering: it took `117`, so the engine is `118`.

---

## File Structure

| File | Responsibility |
|---|---|
| `supabase/118_leaderboard_engine.sql` | Create: column, tables, RLS, period arithmetic, scoring, snapshot builder, three read RPCs, verification |
| `lib/models/leaderboard_standing.dart` | Create: one row of any of the three boards |
| `lib/providers/leaderboard_provider.dart` | Create: providers for the three boards plus season metadata |
| `test/providers/leaderboard_standing_test.dart` | Create: parser tests, including the points tripwire |
| `test/providers/rpc_shape_test.dart` | Modify: add the three new RPCs to the shape guard |

One SQL file rather than several: these objects are meaningless apart — a snapshot table with no builder, or a builder with no score function, is not a shippable half. Splitting would produce patches that cannot be verified on their own.

---

### Task 1: The deactivation timestamp

Pro-rata scoring cannot be computed without knowing when a member left. `is_active` is a bare boolean and `updated_at` moves on every edit.

**Files:**
- Create: `supabase/118_leaderboard_engine.sql`

**Interfaces:**
- Produces: `profiles.deactivated_at TIMESTAMPTZ`, `org_members.deactivated_at TIMESTAMPTZ`, and a `set_profile_active()` that maintains them.

- [ ] **Step 1: Create the patch file with its header and the column**

```sql
-- ═══════════════════════════════════════════════════════════════════════════
-- 118 — LEADERBOARD ENGINE
--
-- Run AFTER 117. IDEMPOTENT. Adds one column to two tables, two tables, three
-- read RPCs and the machinery between them. No row data is destroyed.
--
-- Design: docs/superpowers/specs/2026-09-03-leaderboards-design.md
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  WHEN DID THEY LEAVE?
--
-- The score divides by "effective members", where each member counts only for
-- the programmes held while they were on the roster. That needs a date, and
-- the schema had none: `is_active` is a bare boolean, and `updated_at` moves
-- on every edit, so a corrected phone number would read as a deactivation.
--
-- Backfill uses `updated_at` for rows already inactive. It is an approximation
-- and is left visible as one rather than being dressed up as a real date.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles    ADD COLUMN IF NOT EXISTS deactivated_at TIMESTAMPTZ;
ALTER TABLE org_members ADD COLUMN IF NOT EXISTS deactivated_at TIMESTAMPTZ;

UPDATE profiles
   SET deactivated_at = updated_at
 WHERE NOT is_active AND deactivated_at IS NULL;

UPDATE org_members
   SET deactivated_at = updated_at
 WHERE NOT is_active AND deactivated_at IS NULL;
```

- [ ] **Step 2: Make `set_profile_active` maintain it**

Read the current definition first so nothing else in it is lost. In the
Supabase SQL editor:

```sql
SELECT pg_get_functiondef(oid)
FROM pg_proc WHERE proname = 'set_profile_active';
```

Append to `118`, preserving whatever the existing body does and adding only the timestamp:

```sql
-- Deactivating stamps the date; reactivating clears it. Without this the
-- column is decorative and every member scores as though they never left.
CREATE OR REPLACE FUNCTION set_profile_active(p_profile_id UUID, p_active BOOLEAN)
RETURNS VOID AS $$
BEGIN
  IF NOT (is_nazim() OR is_circle_incharge()) THEN
    RAISE EXCEPTION 'Only the Nazim or a Circle In-Charge may change activation';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  UPDATE profiles
     SET is_active      = p_active,
         deactivated_at = CASE WHEN p_active THEN NULL ELSE NOW() END,
         updated_at     = NOW()
   WHERE id = p_profile_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION set_profile_active(UUID, BOOLEAN) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_profile_active(UUID, BOOLEAN) TO authenticated;
```

> If the definition printed in Step 2 differs from the body above — extra audit logging, a different guard — keep the original body and add only the `deactivated_at` line. Replacing a live function with a guess is how the 107 bug happened.

- [ ] **Step 3: Add the verification block for this section**

```sql
SELECT '§1 deactivated_at exists on both tables' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND column_name = 'deactivated_at'
  AND table_name IN ('profiles', 'org_members');

SELECT '§1 no inactive row lacks a date' AS check,
       COUNT(*) AS unstamped,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM profiles WHERE NOT is_active AND deactivated_at IS NULL;
```

- [ ] **Step 4: Apply and read the verification output**

Paste the whole of `supabase/118_leaderboard_engine.sql` into the Supabase SQL
editor and run it. This is how every patch in this project is applied — the
file is idempotent, so re-running it after each task is expected and safe.

Expected: every `status` column reads `OK`.

> **Every later task re-runs the same file.** Each appends to `118` and is
> applied by pasting the whole file again. Nothing here needs a local Postgres
> client.

- [ ] **Step 5: Commit**

```bash
git add supabase/118_leaderboard_engine.sql
git commit -m "feat(leaderboard): record when a member was deactivated"
```

---

### Task 2: Snapshot tables

**Files:**
- Modify: `supabase/118_leaderboard_engine.sql`

**Interfaces:**
- Produces: `leaderboard_seasons(id, year, period_index, opens_on, closed_at)` and `leaderboard_standings(id, season_id, board, scope_id, entity_id, rank_position, prev_rank_position, consistency, is_ranked)`.

- [ ] **Step 1: Append the tables**

```sql
-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE SNAPSHOTS
--
-- Every board reads the LAST PUBLISHED SNAPSHOT, never a live score. If the
-- client could compute the live standing, the 10-day seal would be a UI lie
-- anyone could see through. It also makes reads one indexed select instead of
-- aggregating attendance on every screen open.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS leaderboard_seasons (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  year         INT  NOT NULL,
  period_index INT  NOT NULL,
  opens_on     DATE NOT NULL,
  closed_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (year, period_index)
);

-- `rank_position`, NOT `position`. See patch 107: `position` is a reserved
-- word and a built-in function, and the last time it was used as a column name
-- the Dart read a key that did not exist and ranked every row 0.
CREATE TABLE IF NOT EXISTS leaderboard_standings (
  id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  season_id          UUID NOT NULL REFERENCES leaderboard_seasons(id) ON DELETE CASCADE,
  board              TEXT NOT NULL CHECK (board IN ('member', 'circle', 'pocket')),
  scope_id           UUID,
  entity_id          UUID NOT NULL,
  rank_position      INT  NOT NULL,
  prev_rank_position INT,
  consistency        NUMERIC(5,4) NOT NULL DEFAULT 0,
  is_ranked          BOOLEAN NOT NULL DEFAULT TRUE,
  UNIQUE (season_id, board, scope_id, entity_id)
);

CREATE INDEX IF NOT EXISTS idx_standings_season_board
  ON leaderboard_standings(season_id, board);
CREATE INDEX IF NOT EXISTS idx_standings_scope
  ON leaderboard_standings(board, scope_id);
```

- [ ] **Step 2: Enable RLS with read-only policies**

```sql
-- ⚠️ RLS ON WITH NO POLICY IS DENY-ALL, NOT "OPEN". `weekly_challenges` is
-- currently in exactly that state and can never be read by anyone — the
-- feature behind it is silently dead. Both tables below get a policy in the
-- same breath as the ENABLE so this cannot repeat.
--
-- Standings are readable by every signed-in user because the circle board is
-- global by design: any member can switch to it and see where their circle
-- sits. Writes belong to the snapshot builder alone, so there is no write
-- policy at all — the same reasoning that keeps member_engagement write-free.
ALTER TABLE leaderboard_seasons   ENABLE ROW LEVEL SECURITY;
ALTER TABLE leaderboard_standings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "seasons_select" ON leaderboard_seasons;
CREATE POLICY "seasons_select" ON leaderboard_seasons
  FOR SELECT TO authenticated USING (TRUE);

DROP POLICY IF EXISTS "standings_select" ON leaderboard_standings;
CREATE POLICY "standings_select" ON leaderboard_standings
  FOR SELECT TO authenticated USING (TRUE);
```

- [ ] **Step 3: Add verification**

```sql
SELECT '§2 both tables have RLS and at least one policy' AS check,
       c.relname, c.relrowsecurity AS rls_on,
       (SELECT COUNT(*) FROM pg_policy p WHERE p.polrelid = c.oid) AS policies,
       CASE WHEN c.relrowsecurity
             AND (SELECT COUNT(*) FROM pg_policy p WHERE p.polrelid = c.oid) > 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relname IN ('leaderboard_seasons', 'leaderboard_standings');

SELECT '§2 standings has no write policy' AS check,
       COUNT(*) FILTER (WHERE cmd <> 'SELECT') AS write_policies,
       CASE WHEN COUNT(*) FILTER (WHERE cmd <> 'SELECT') = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'leaderboard_standings';
```

- [ ] **Step 4: Apply and confirm every status is OK**

Run the apply command from Task 1 Step 4.

- [ ] **Step 5: Commit**

```bash
git add supabase/118_leaderboard_engine.sql
git commit -m "feat(leaderboard): snapshot tables, read-only to clients"
```

---

### Task 3: Period arithmetic

The client must render "next ranking in X days" offline and schedule a local notification days ahead, so period boundaries have to be computable without a server call.

**Files:**
- Modify: `supabase/118_leaderboard_engine.sql`

**Interfaces:**
- Produces: `leaderboard_period_index(p_day DATE) RETURNS INT` and `leaderboard_period_start(p_year INT, p_index INT) RETURNS DATE`.

- [ ] **Step 1: Append the functions**

```sql
-- ═══════════════════════════════════════════════════════════════════════════
-- §3  PERIODS
--
-- A period is a 10-day block counted from 1 January. Deterministic on purpose:
-- the client computes the countdown and schedules the T-1 notification on
-- device, the same way prayer times are computed with no network. A
-- server-assigned period would mean an offline app cannot say when the next
-- reveal is.
--
-- Day 1-10 is index 0, 11-20 is index 1. A 365-day year ends on index 36, a
-- short final block that is deliberately not merged into 35 — merging would
-- make one period of the year 15 days long and break the client's arithmetic.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION leaderboard_period_index(p_day DATE)
RETURNS INT AS $$
  SELECT ((EXTRACT(DOY FROM p_day)::int - 1) / 10);
$$ LANGUAGE sql IMMUTABLE;

CREATE OR REPLACE FUNCTION leaderboard_period_start(p_year INT, p_index INT)
RETURNS DATE AS $$
  SELECT make_date(p_year, 1, 1) + (p_index * 10);
$$ LANGUAGE sql IMMUTABLE;

GRANT EXECUTE ON FUNCTION leaderboard_period_index(DATE)      TO authenticated;
GRANT EXECUTE ON FUNCTION leaderboard_period_start(INT, INT)  TO authenticated;
```

- [ ] **Step 2: Add verification covering the boundaries and a leap year**

```sql
SELECT '§3 period arithmetic' AS check, label, got, want,
       CASE WHEN got = want THEN 'OK' ELSE 'FAIL' END AS status
FROM (VALUES
  ('1 Jan is index 0',        leaderboard_period_index(DATE '2026-01-01'),  0),
  ('10 Jan is still index 0', leaderboard_period_index(DATE '2026-01-10'),  0),
  ('11 Jan is index 1',       leaderboard_period_index(DATE '2026-01-11'),  1),
  ('31 Dec 2026 is index 36', leaderboard_period_index(DATE '2026-12-31'), 36),
  ('29 Feb 2024 is index 5',  leaderboard_period_index(DATE '2024-02-29'),  5),
  ('31 Dec 2024 is index 36', leaderboard_period_index(DATE '2024-12-31'), 36)
) AS t(label, got, want);

SELECT '§3 start of index 1 is 11 Jan' AS check,
       leaderboard_period_start(2026, 1) AS got,
       CASE WHEN leaderboard_period_start(2026, 1) = DATE '2026-01-11'
            THEN 'OK' ELSE 'FAIL' END AS status;
```

- [ ] **Step 3: Apply and confirm all eight rows read OK**

Run the apply command from Task 1 Step 4.

- [ ] **Step 4: Commit**

```bash
git add supabase/118_leaderboard_engine.sql
git commit -m "feat(leaderboard): deterministic 10-day period arithmetic"
```

---

### Task 4: The circle score

**Files:**
- Modify: `supabase/118_leaderboard_engine.sql`

**Interfaces:**
- Produces: `leaderboard_score(p_attendances INT, p_effective_members NUMERIC, p_programs_held INT, p_consistency NUMERIC) RETURNS NUMERIC` — the formula alone, so it can be asserted without fixtures.
- Produces: `leaderboard_circle_scores(p_year INT) RETURNS TABLE (circle_id UUID, score NUMERIC, consistency NUMERIC, effective_members NUMERIC, programs_held INT, attendances INT, is_ranked BOOLEAN)`.

- [ ] **Step 1: Append the scoring function**

```sql
-- ═══════════════════════════════════════════════════════════════════════════
-- §4  THE SCORE
--
--     (attendances ÷ effective_members + programs_held) × consistency
--
-- ⚠️ THE DIVISOR IS PRO-RATA, AND THAT IS THE ANTI-GAMING PROPERTY.
--
-- A plain headcount makes the divisor the obvious lever: deactivate your least
-- active members and the score rises. Here each member contributes only the
-- share of the year's programmes that fell inside their own active span, so a
-- deactivation stops future damage — honest, the person really has left — but
-- cannot erase opportunities already missed. Deactivating someone who is still
-- attending gains nothing.
--
-- Per-member rather than raw, so size is not itself a score: a 1-member and a
-- 30-member circle with equal attendance rates score equally.
--
-- Correlated subqueries throughout. This runs once per period over a handful
-- of circles; clarity is worth more than a query plan nobody will read.
-- ═══════════════════════════════════════════════════════════════════════════

-- The formula itself, as arithmetic over four numbers.
--
-- Split out on purpose: extracted like this the spec's worked example can be
-- asserted with NO FIXTURES AT ALL. Testing it through the aggregate query
-- would mean seeding circles, profiles, programmes and attendance — and
-- profiles need auth.users rows, so a formula test would end up manufacturing
-- accounts. The formula is the part that can be wrong in a subtle way; the
-- aggregation around it is plumbing that the §4 checks below cover.
CREATE OR REPLACE FUNCTION leaderboard_score(
  p_attendances       INT,
  p_effective_members NUMERIC,
  p_programs_held     INT,
  p_consistency       NUMERIC
) RETURNS NUMERIC AS $$
  SELECT ROUND(
    (COALESCE(p_attendances / NULLIF(p_effective_members, 0), 0) + p_programs_held)
    * COALESCE(p_consistency, 0), 4);
$$ LANGUAGE sql IMMUTABLE;

GRANT EXECUTE ON FUNCTION leaderboard_score(INT, NUMERIC, INT, NUMERIC) TO authenticated;

DROP FUNCTION IF EXISTS leaderboard_circle_scores(INT);
CREATE FUNCTION leaderboard_circle_scores(p_year INT)
RETURNS TABLE (
  circle_id         UUID,
  score             NUMERIC,
  consistency       NUMERIC,
  effective_members NUMERIC,
  programs_held     INT,
  attendances       INT,
  is_ranked         BOOLEAN
) AS $$
  WITH held AS (
    SELECT c.id AS cid,
           (SELECT COUNT(*) FROM programs p
             WHERE p.circle_id = c.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year)::int AS n
    FROM circles c
  ),
  att AS (
    SELECT c.id AS cid,
           (SELECT COUNT(*) FROM attendance_records ar
              JOIN programs p ON p.id = ar.program_id
             WHERE p.circle_id = c.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year
               AND ar.entity_type = 'profile')::int AS n
    FROM circles c
  ),
  eff AS (
    SELECT c.id AS cid,
           COALESCE(SUM(
             (SELECT COUNT(*) FROM programs p
               WHERE p.circle_id = c.id
                 AND EXTRACT(YEAR FROM p.held_on) = p_year
                 AND p.held_on >= pr.created_at::date
                 AND p.held_on <= COALESCE(pr.deactivated_at::date, CURRENT_DATE)
             )::numeric
           ), 0) AS raw,
           COUNT(pr.id)::int AS headcount
    FROM circles c
    LEFT JOIN profiles pr ON pr.circle_id = c.id
    GROUP BY c.id
  ),
  cons AS (
    SELECT c.id AS cid,
           COALESCE(
             COUNT(*) FILTER (WHERE COALESCE(e.streak, 0) >= 3)::numeric
               / NULLIF(COUNT(pr.id), 0), 0) AS rate
    FROM circles c
    LEFT JOIN profiles pr ON pr.circle_id = c.id
    LEFT JOIN member_engagement e
           ON e.entity_type = 'profile' AND e.entity_id = pr.id
    GROUP BY c.id
  )
  SELECT
    h.cid,
    leaderboard_score(a.n, COALESCE(f.raw / NULLIF(h.n, 0), 0), h.n, k.rate),
    ROUND(k.rate, 4),
    ROUND(COALESCE(f.raw / NULLIF(h.n, 0), 0), 4),
    h.n,
    a.n,
    f.headcount >= 3
  FROM held h
  JOIN att  a ON a.cid = h.cid
  JOIN eff  f ON f.cid = h.cid
  JOIN cons k ON k.cid = h.cid;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_circle_scores(INT)
  FROM PUBLIC, anon, authenticated;
```

> `f.raw / h.n` converts the summed programme-counts into an effective headcount: a member present for all `n` programmes contributes `n/n = 1.0`, one present for 8 of 10 contributes `0.8`. `NULLIF(h.n, 0)` keeps a circle that has held nothing from dividing by zero — it scores 0, which is correct, not an error.

- [ ] **Step 2: Add non-destructive verification**

⚠️ **Do not seed fixture circles here.** A patch is run against the live
database, and `DO $$ ... EXCEPTION WHEN OTHERS THEN RAISE NOTICE` does *not*
roll back — it catches the exception, the block completes, and the fixtures
**commit**. The formula's arithmetic is asserted in Task 9, which uses a real
transaction it controls. This block only proves the function is total: every
circle gets a row, nothing divides by zero, and every rate is in range.

```sql
-- ── The spec's worked example, as pure arithmetic ────────────────────────
--
-- Small: 2 members, 3 programmes, both attend all 3 → 6 attendances, all
--        consistent.                     (6/2 + 3) × 1.00     = 6.0000
-- Large: 30 members, 3 programmes, 20 turn up each time → 60 attendances,
--        20 of 30 consistent.            (60/30 + 3) × 0.6667 = 3.3335
--
-- THE SMALL CIRCLE MUST WIN. That single inequality is the entire argument
-- for a per-member base; a formula that fails it is the wrong formula, and
-- the raw-base version this replaced lost 9 to 42.
SELECT '§4 the spec fixture' AS check, label, got, want,
       CASE WHEN got = want THEN 'OK' ELSE 'FAIL' END AS status
FROM (VALUES
  ('small circle scores 6',    leaderboard_score(6,  2, 3, 1.0000), 6.0000::numeric),
  ('large circle scores 3.33', leaderboard_score(60, 30, 3, 0.6667), 3.3335::numeric)
) AS t(label, got, want);

SELECT '§4 small beats large' AS check,
       leaderboard_score(6, 2, 3, 1.0) AS small,
       leaderboard_score(60, 30, 3, 0.6667) AS large,
       CASE WHEN leaderboard_score(6, 2, 3, 1.0)
               > leaderboard_score(60, 30, 3, 0.6667)
            THEN 'OK' ELSE 'FAIL — per-member base is not working' END AS status;

-- A circle that held nothing divides by zero three ways. It must score 0.
SELECT '§4 an empty circle scores zero, not NULL' AS check,
       leaderboard_score(0, 0, 0, 0) AS got,
       CASE WHEN leaderboard_score(0, 0, 0, 0) = 0
            THEN 'OK' ELSE 'FAIL' END AS status;

-- Consistency of zero zeroes the whole score: a circle where nobody has a
-- live streak has not earned a position however many programmes it held.
SELECT '§4 zero consistency zeroes the score' AS check,
       leaderboard_score(100, 10, 20, 0) AS got,
       CASE WHEN leaderboard_score(100, 10, 20, 0) = 0
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§4 every circle scores without error' AS check,
       COUNT(*) AS rows_returned,
       (SELECT COUNT(*) FROM circles) AS circles,
       CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM circles)
            THEN 'OK' ELSE 'FAIL — a circle produced no row' END AS status
FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

-- A circle that has held nothing must score 0, not NULL and not an error.
-- NULLIF guards three separate divisions and any one of them returning NULL
-- would poison the whole product silently.
SELECT '§4 no NULL scores' AS check,
       COUNT(*) FILTER (WHERE score IS NULL) AS null_scores,
       CASE WHEN COUNT(*) FILTER (WHERE score IS NULL) = 0
            THEN 'OK' ELSE 'FAIL — a division produced NULL' END AS status
FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

SELECT '§4 consistency is a rate in 0-1' AS check,
       MIN(consistency) AS lo, MAX(consistency) AS hi,
       CASE WHEN COALESCE(MIN(consistency), 0) >= 0
             AND COALESCE(MAX(consistency), 0) <= 1
            THEN 'OK' ELSE 'FAIL — multiplier out of range' END AS status
FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

SELECT '§4 size floor is 3' AS check,
       COUNT(*) FILTER (WHERE is_ranked) AS ranked,
       COUNT(*) FILTER (WHERE NOT is_ranked) AS building,
       'informational — depends on live rosters' AS status
FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);
```

- [ ] **Step 3: Apply and read the verification output**

Expected: the first three statuses read `OK`.

- [ ] **Step 4: Commit**

```bash
git add supabase/118_leaderboard_engine.sql
git commit -m "feat(leaderboard): pro-rata circle scoring"
```

---

### Task 5: The snapshot builder, self-healing

**Files:**
- Modify: `supabase/118_leaderboard_engine.sql`

**Interfaces:**
- Produces: `leaderboard_build_snapshot() RETURNS UUID` and `leaderboard_current_season() RETURNS UUID`.

- [ ] **Step 1: Append the builder**

```sql
-- ═══════════════════════════════════════════════════════════════════════════
-- §5  BUILDING A SNAPSHOT
--
-- ⚠️ SELF-HEALING, AND NOT AS A BELT-AND-BRACES FLOURISH.
--
-- 99h schedules its cron jobs inside `IF EXISTS (pg_extension 'pg_cron')`,
-- which runs ONCE at apply time. On a fresh project — exactly what the rebuild
-- file produces — enabling pg_cron after the patch runs leaves the jobs
-- unscheduled with nothing to notice it.
--
-- For the Rudad that fails safe: a missed sweep just keeps reports. Here it
-- would fail FATAL, because no cron means the dam never opens again and the
-- board is frozen forever. So the read path builds the period it needs.
-- pg_cron, where present, only makes the first read of a period faster.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION leaderboard_build_snapshot()
RETURNS UUID AS $$
DECLARE
  v_year   INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index  INT  := leaderboard_period_index(CURRENT_DATE);
  v_season UUID;
  v_prev   UUID;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  -- The season immediately before this one, for prev_rank_position. Ordering
  -- by (year, period_index) rather than closed_at: a backfilled season would
  -- have a closed_at later than the period it represents.
  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  INSERT INTO leaderboard_seasons (year, period_index, opens_on)
  VALUES (v_year, v_index, leaderboard_period_start(v_year, v_index))
  ON CONFLICT (year, period_index) DO NOTHING
  RETURNING id INTO v_season;

  -- Lost the race to a concurrent reader; theirs is as good as ours.
  IF v_season IS NULL THEN
    SELECT id INTO v_season FROM leaderboard_seasons
     WHERE year = v_year AND period_index = v_index;
    RETURN v_season;
  END IF;

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked)
  SELECT
    v_season, 'circle', NULL, s.circle_id,
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'circle'
        AND ls.entity_id = s.circle_id),
    s.consistency,
    s.is_ranked
  FROM leaderboard_circle_scores(v_year) s;

  RETURN v_season;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_build_snapshot()
  FROM PUBLIC, anon, authenticated;

-- The read path's entry point: returns the current period's season, building
-- it first if nothing has. SECURITY DEFINER because a client may not write to
-- either snapshot table and must not be able to.
CREATE OR REPLACE FUNCTION leaderboard_current_season()
RETURNS UUID AS $$
  SELECT leaderboard_build_snapshot();
$$ LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_current_season() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_current_season() TO authenticated;
```

- [ ] **Step 2: Schedule it, and let it skip cleanly like 99h does**

```sql
-- Daily at 03:00 — an hour after the Rudad sweep so two jobs are not competing
-- for the same connection. Building is idempotent: it returns the existing
-- season untouched on any day that is not the first of a period.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.unschedule('muqaddim-leaderboard-snapshot')
      WHERE EXISTS (SELECT 1 FROM cron.job
                     WHERE jobname = 'muqaddim-leaderboard-snapshot');
    PERFORM cron.schedule('muqaddim-leaderboard-snapshot', '0 3 * * *',
                          'SELECT leaderboard_build_snapshot()');
  END IF;
END $$;
```

- [ ] **Step 3: Add verification, including that a second call is a no-op**

```sql
SELECT '§5 snapshot builds' AS check,
       leaderboard_build_snapshot() IS NOT NULL AS built,
       CASE WHEN leaderboard_build_snapshot() IS NOT NULL
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§5 second call returns the SAME season' AS check,
       leaderboard_build_snapshot() = leaderboard_build_snapshot() AS same,
       CASE WHEN leaderboard_build_snapshot() = leaderboard_build_snapshot()
            THEN 'OK' ELSE 'FAIL — duplicate seasons per period' END AS status;

SELECT '§5 exactly one season for this period' AS check,
       COUNT(*) AS seasons,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM leaderboard_seasons
WHERE year = EXTRACT(YEAR FROM CURRENT_DATE)::int
  AND period_index = leaderboard_period_index(CURRENT_DATE);

SELECT '§5 cron job scheduled (or pg_cron absent)' AS check,
       (SELECT COUNT(*) FROM cron.job
         WHERE jobname = 'muqaddim-leaderboard-snapshot') AS jobs,
       'informational — self-healing covers its absence' AS status;
```

- [ ] **Step 4: Apply and confirm all statuses read OK**

Run the apply command from Task 1 Step 4.

- [ ] **Step 5: Commit**

```bash
git add supabase/118_leaderboard_engine.sql
git commit -m "feat(leaderboard): self-healing snapshot builder"
```

---

### Task 6: The three read RPCs

**Files:**
- Modify: `supabase/118_leaderboard_engine.sql`

**Interfaces:**
- Produces: `leaderboard_circles()`, `leaderboard_pockets()`, `leaderboard_members()`, each `RETURNS TABLE (rank_position INT, prev_rank_position INT, entity_id UUID, display_name TEXT, avatar_url TEXT, streak INT, consistency NUMERIC, is_ranked BOOLEAN, is_mine BOOLEAN)`.

- [ ] **Step 1: Append the circle board RPC**

```sql
-- ═══════════════════════════════════════════════════════════════════════════
-- §6  THE BOARDS
--
-- ⚠️ RULE 21 IS ENFORCED BY THE RETURN TYPE, NOT BY THE CALLER REMEMBERING.
--
-- There is no points column in any signature below, so no RPC here can send
-- one however the body is later edited. `consistency` is a 0-1 rate, not a
-- score, and `streak` is explicitly permitted by rule 21.
--
-- `rank_position`, never `position` — see 107.
--
-- Every board reads the snapshot. `leaderboard_current_season()` builds the
-- period first if cron has not.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS leaderboard_circles();
CREATE FUNCTION leaderboard_circles()
RETURNS TABLE (
  rank_position      INT,
  prev_rank_position INT,
  entity_id          UUID,
  display_name       TEXT,
  avatar_url         TEXT,
  streak             INT,
  consistency        NUMERIC,
  is_ranked          BOOLEAN,
  is_mine            BOOLEAN
) AS $$
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    c.name,
    -- The circle wears its In-Charge's face. A circle has no photo of its own,
    -- and the In-Charge is who the standing is about.
    (SELECT p.avatar_url FROM profiles p
      WHERE p.circle_id = c.id AND p.is_circle_incharge LIMIT 1),
    0,
    ls.consistency,
    ls.is_ranked,
    c.id = (SELECT circle_id FROM profiles WHERE id = auth.uid())
  FROM leaderboard_standings ls
  JOIN circles c ON c.id = ls.entity_id
  WHERE ls.season_id = leaderboard_current_season()
    AND ls.board = 'circle'
  ORDER BY ls.is_ranked DESC, ls.rank_position, c.name;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_circles() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_circles() TO authenticated;
```

- [ ] **Step 2: Append the member board RPC**

```sql
-- The member board is scoped to the caller's own circle. It does NOT read the
-- snapshot: individual streaks change the moment attendance is marked, and
-- sealing a member's own streak behind a 10-day dam would hide a number they
-- can already see on their dashboard. Only the circle and pocket boards are
-- sealed; that is the level the reveal ceremony is about.
DROP FUNCTION IF EXISTS leaderboard_members();
CREATE FUNCTION leaderboard_members()
RETURNS TABLE (
  rank_position      INT,
  prev_rank_position INT,
  entity_id          UUID,
  display_name       TEXT,
  avatar_url         TEXT,
  streak             INT,
  consistency        NUMERIC,
  is_ranked          BOOLEAN,
  is_mine            BOOLEAN
) AS $$
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid())
  SELECT
    RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int,
    NULL::int,
    p.id,
    p.full_name,
    p.avatar_url,
    COALESCE(e.streak, 0)::int,
    0::numeric,
    TRUE,
    p.id = auth.uid()
  FROM profiles p
  LEFT JOIN member_engagement e
         ON e.entity_type = 'profile' AND e.entity_id = p.id
  WHERE p.circle_id = (SELECT circle_id FROM me)
    AND p.circle_id IS NOT NULL
    AND p.is_active
  ORDER BY COALESCE(e.streak, 0) DESC, p.full_name;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_members() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_members() TO authenticated;
```

- [ ] **Step 3: Append the pocket board RPC**

```sql
-- Pockets mirror circles exactly: same snapshot, same shape, faced by the
-- Pocket In-Charge. Pocket scores are not yet written by §5 — that lands with
-- the Bazm work — so this returns no rows until then, which is an empty board
-- rather than an error.
DROP FUNCTION IF EXISTS leaderboard_pockets();
CREATE FUNCTION leaderboard_pockets()
RETURNS TABLE (
  rank_position      INT,
  prev_rank_position INT,
  entity_id          UUID,
  display_name       TEXT,
  avatar_url         TEXT,
  streak             INT,
  consistency        NUMERIC,
  is_ranked          BOOLEAN,
  is_mine            BOOLEAN
) AS $$
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    pk.name,
    (SELECT p.avatar_url FROM profiles p
      WHERE p.pocket_id = pk.id AND p.is_pocket_incharge LIMIT 1),
    0,
    ls.consistency,
    ls.is_ranked,
    pk.id = (SELECT pocket_id FROM profiles WHERE id = auth.uid())
  FROM leaderboard_standings ls
  JOIN pockets pk ON pk.id = ls.entity_id
  WHERE ls.season_id = leaderboard_current_season()
    AND ls.board = 'pocket'
  ORDER BY ls.is_ranked DESC, ls.rank_position, pk.name;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_pockets() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_pockets() TO authenticated;
```

- [ ] **Step 4: Add verification that no board can leak points**

```sql
SELECT '§6 no board returns points' AS check,
       proname, pg_get_function_result(oid) AS returns,
       CASE WHEN pg_get_function_result(oid) ILIKE '%necki%'
             OR pg_get_function_result(oid) ILIKE '%point%'
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('leaderboard_circles', 'leaderboard_pockets', 'leaderboard_members')
ORDER BY proname;

SELECT '§6 anon cannot read any board' AS check,
       proname,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       CASE WHEN has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('leaderboard_circles', 'leaderboard_pockets', 'leaderboard_members')
ORDER BY proname;

SELECT '§6 writers are not callable by clients' AS check,
       proname,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed,
       CASE WHEN has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('leaderboard_build_snapshot', 'leaderboard_circle_scores')
ORDER BY proname;
```

- [ ] **Step 5: Apply and confirm every status reads OK**

Run the apply command from Task 1 Step 4.

- [ ] **Step 6: Commit**

```bash
git add supabase/118_leaderboard_engine.sql
git commit -m "feat(leaderboard): three points-free board RPCs"
```

---

### Task 7: The Dart model, guarded by the SQL

**Files:**
- Create: `lib/models/leaderboard_standing.dart`
- Create: `test/providers/leaderboard_standing_test.dart`
- Modify: `test/providers/rpc_shape_test.dart`

**Interfaces:**
- Consumes: the three RPCs from Task 6.
- Produces: `LeaderboardStanding` with fields `rankPosition`, `prevRankPosition`, `entityId`, `displayName`, `avatarUrl`, `streak`, `consistency`, `isRanked`, `isMine`.

- [ ] **Step 1: Write the failing parser test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';

/// The keys here are copied from the RETURNS TABLE in 118, not from what the
/// Dart wishes they were. A fixture written from the parser's expectations
/// agrees with the bug — that is exactly how `position` survived from 99d to
/// 107 with every row silently ranked 0.
void main() {
  group('LeaderboardStanding.fromJson', () {
    test('parses a circle row', () {
      final s = LeaderboardStanding.fromJson({
        'rank_position': 2,
        'prev_rank_position': 5,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000001',
        'display_name': 'Circle Paposh',
        'avatar_url': 'https://example.test/a.png',
        'streak': 0,
        'consistency': 0.6667,
        'is_ranked': true,
        'is_mine': true,
      });

      expect(s.rankPosition, 2);
      expect(s.prevRankPosition, 5);
      expect(s.displayName, 'Circle Paposh');
      expect(s.consistency, closeTo(0.6667, 0.0001));
      expect(s.isRanked, isTrue);
      expect(s.isMine, isTrue);
    });

    test('a first-ever season has no previous position', () {
      final s = LeaderboardStanding.fromJson({
        'rank_position': 1,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000002',
        'display_name': 'Circle Nazimabad',
        'avatar_url': null,
        'streak': 0,
        'consistency': 1,
        'is_ranked': true,
        'is_mine': false,
      });

      // Null, not 0 — the climb animation must be able to tell "new entry"
      // from "was 0th", and there is no 0th place.
      expect(s.prevRankPosition, isNull);
      expect(s.avatarUrl, isNull);
    });

    test('a points column, if one ever appeared, is ignored', () {
      final s = LeaderboardStanding.fromJson({
        'rank_position': 1,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000003',
        'display_name': 'Circle Gulshan',
        'avatar_url': null,
        'streak': 12,
        'consistency': 0.9,
        'is_ranked': true,
        'is_mine': false,
        'necki_points': 4500,
      });

      expect(s.streak, 12);
      expect(() => (s as dynamic).neckiPoints, throwsNoSuchMethodError);
    });

    test('an unranked circle keeps its flag', () {
      final s = LeaderboardStanding.fromJson({
        'rank_position': 9,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000004',
        'display_name': 'Circle Korangi',
        'avatar_url': null,
        'streak': 0,
        'consistency': 0,
        'is_ranked': false,
        'is_mine': false,
      });

      expect(s.isRanked, isFalse);
    });
  });
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/providers/leaderboard_standing_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:muqaddim/models/leaderboard_standing.dart'`

- [ ] **Step 3: Write the model**

```dart
/// One row of any of the three leaderboards.
///
/// ⚠️ THE KEYS ARE `rank_position` AND `prev_rank_position`, NOT `position`.
/// `position` is a reserved word and a built-in Postgres function; patch 107
/// exists because that name was used once and every row read null, which
/// `?? 0` turned into rank 0 on a board nobody could tell was broken.
///
/// There is no points field and there must never be one. Rule 21 is enforced
/// in the RETURNS TABLE of the RPCs, and this class is the second wall: a
/// points value that somehow arrived would have nowhere to land.
class LeaderboardStanding {
  /// Shared rank — two circles on the same score show the same number.
  final int rankPosition;

  /// Where this row sat at the previous reveal, or null if it is new.
  ///
  /// Null rather than 0 on purpose: the climb animation has to tell a debut
  /// from a rise, and there is no zeroth place to have come from.
  final int? prevRankPosition;

  final String entityId;
  final String displayName;

  /// The In-Charge's photo on a circle or pocket row; the member's own on a
  /// member row. Null is normal and renders as initials.
  final String? avatarUrl;

  /// Populated on the member board only. Circles have no single streak.
  final int streak;

  /// Share of members with a live streak, 0–1. A rate, not a score — showing
  /// it does not breach rule 21.
  final double consistency;

  /// False for a circle below the three-member floor: shown as building,
  /// below the board, rather than given a misleading position.
  final bool isRanked;

  /// The caller's own circle, pocket, or self.
  final bool isMine;

  const LeaderboardStanding({
    required this.rankPosition,
    required this.prevRankPosition,
    required this.entityId,
    required this.displayName,
    required this.avatarUrl,
    required this.streak,
    required this.consistency,
    required this.isRanked,
    required this.isMine,
  });

  factory LeaderboardStanding.fromJson(Map<String, dynamic> json) =>
      LeaderboardStanding(
        rankPosition: (json['rank_position'] as num?)?.toInt() ?? 0,
        prevRankPosition: (json['prev_rank_position'] as num?)?.toInt(),
        entityId: json['entity_id'] as String? ?? '',
        displayName: json['display_name'] as String? ?? 'Unknown',
        avatarUrl: json['avatar_url'] as String?,
        streak: (json['streak'] as num?)?.toInt() ?? 0,
        consistency: (json['consistency'] as num?)?.toDouble() ?? 0,
        isRanked: (json['is_ranked'] as bool?) ?? true,
        isMine: (json['is_mine'] as bool?) ?? false,
      );
}
```

- [ ] **Step 4: Run the test and watch it pass**

Run: `flutter test test/providers/leaderboard_standing_test.dart`
Expected: PASS, 4 tests.

- [ ] **Step 5: Add the three RPCs to the shape guard**

Open `test/providers/rpc_shape_test.dart`. It already has `returnsTableColumns(fn)`, which reads the declared output columns from the LAST definition of a function in patch order. Add a group using it:

```dart
  group('leaderboard boards', () {
    // Every key LeaderboardStanding.fromJson reads. If 118 is edited and a
    // column renamed, this fails instead of the app silently reading null and
    // coercing it to 0 — the failure mode behind 107, monthly_report_full and
    // bazm_dashboard_summary.
    const keys = {
      'rank_position',
      'prev_rank_position',
      'entity_id',
      'display_name',
      'avatar_url',
      'streak',
      'consistency',
      'is_ranked',
      'is_mine',
    };

    for (final fn in [
      'leaderboard_circles',
      'leaderboard_pockets',
      'leaderboard_members',
    ]) {
      test('$fn returns every key the model reads', () {
        expect(returnsTableColumns(fn), containsAll(keys));
      });

      test('$fn returns no points column', () {
        final cols = returnsTableColumns(fn);
        expect(cols.where((c) => c.contains('point') || c.contains('necki')),
            isEmpty,
            reason: 'CLAUDE.md rule 21 — points are never on a leaderboard');
      });
    }
  });
```

> If `returnsTableColumns` is a local closure inside `main()`, place this group inside `main()` alongside the existing ones rather than lifting the helper out.

- [ ] **Step 6: Run the shape guard**

Run: `flutter test test/providers/rpc_shape_test.dart`
Expected: PASS, 6 new tests.

- [ ] **Step 7: Run the whole suite and commit**

```bash
flutter analyze
flutter test --exclude-tags "preview || integration"
git add lib/models/leaderboard_standing.dart test/providers/leaderboard_standing_test.dart test/providers/rpc_shape_test.dart
git commit -m "feat(leaderboard): standing model, pinned to the SQL by rpc_shape_test"
```

---

### Task 8: Providers

**Files:**
- Create: `lib/providers/leaderboard_provider.dart`
- Modify: `test/providers/leaderboard_standing_test.dart`

**Interfaces:**
- Consumes: `LeaderboardStanding`, the three RPCs.
- Produces: `circleBoardProvider`, `pocketBoardProvider`, `memberBoardProvider`, all `FutureProvider<List<LeaderboardStanding>>`.

- [ ] **Step 1: Write the provider**

```dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/leaderboard_standing.dart';

part 'leaderboard_provider.g.dart';

/// The three boards.
///
/// Each reads a snapshot the database publishes every 10 days — never a live
/// score. That is deliberate and is the feature, not a caching decision: if
/// the client could compute the standing itself the seal would be a UI lie.
///
/// The member board is the exception and is live, because a member's own
/// streak is already on their dashboard and sealing it would hide a number
/// they can see two taps away.
List<LeaderboardStanding> _parse(dynamic data) => (data as List)
    .map((e) => LeaderboardStanding.fromJson(e as Map<String, dynamic>))
    .toList();

/// Circles, org-wide. Every member can see this, not just the Nazim.
@riverpod
Future<List<LeaderboardStanding>> circleBoard(CircleBoardRef ref) async =>
    _parse(await supabase.rpc('leaderboard_circles'));

/// Pockets, org-wide. Empty until pocket scores are written.
@riverpod
Future<List<LeaderboardStanding>> pocketBoard(PocketBoardRef ref) async =>
    _parse(await supabase.rpc('leaderboard_pockets'));

/// The people in the caller's own circle, ranked on streak.
@riverpod
Future<List<LeaderboardStanding>> memberBoard(MemberBoardRef ref) async =>
    _parse(await supabase.rpc('leaderboard_members'));
```

- [ ] **Step 2: Generate the Riverpod part file**

Run: `dart run build_runner build --delete-conflicting-outputs`
Expected: `lib/providers/leaderboard_provider.g.dart` is created.

- [ ] **Step 3: Add a test that the list parser survives an empty board**

Append to `test/providers/leaderboard_standing_test.dart`:

```dart
  group('a board with no rows', () {
    test('an empty list parses to an empty board, not an error', () {
      // The pocket board returns zero rows until pocket scores are written,
      // and a circle below the size floor can leave the ranked section empty.
      // Both are ordinary states and must not look like a failure.
      final rows = <Map<String, dynamic>>[]
          .map(LeaderboardStanding.fromJson)
          .toList();
      expect(rows, isEmpty);
    });
  });
```

- [ ] **Step 4: Run tests**

Run: `flutter test test/providers/leaderboard_standing_test.dart`
Expected: PASS, 5 tests.

- [ ] **Step 5: Verify the whole suite and commit**

```bash
flutter analyze
flutter test --exclude-tags "preview || integration"
git add lib/providers/leaderboard_provider.dart lib/providers/leaderboard_provider.g.dart test/providers/leaderboard_standing_test.dart
git commit -m "feat(leaderboard): providers for the three boards"
```

---

## What this plan deliberately leaves out

- **Widgets.** Plan 2. Nothing here renders.
- **Pocket scoring.** `leaderboard_pockets()` returns an empty board until the Bazm work writes pocket rows. The RPC exists so Plan 2 can build against a real signature.
- **The reveal ceremony.** Plan 3 — countdown, overlay, Lottie, scheduled local notification.
- **Delete-requests and the champion title.** Plan 4.
- **`promote_user_to_nazim`.** See the outstanding item in the header.
