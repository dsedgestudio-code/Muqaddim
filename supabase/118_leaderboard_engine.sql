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

-- `set_profile_active` is the only writer of `profiles.is_active`, and it
-- already exists in the live database (not as a reconstruction here — this
-- keeps its deployed guard clauses and audit logging verbatim, and adds only
-- the `deactivated_at` maintenance to its UPDATE). Deactivating stamps the
-- date; reactivating clears it. Without this the column is decorative and
-- every member scores as though they never left.
CREATE OR REPLACE FUNCTION public.set_profile_active(p_profile_id uuid, p_active boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_actor UUID := auth.uid();
  v_name  TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can deactivate a profile';
  END IF;

  IF p_profile_id = v_actor THEN
    RAISE EXCEPTION 'You cannot deactivate yourself';
  END IF;

  IF NOT p_active AND EXISTS (
    SELECT 1 FROM profiles WHERE id = p_profile_id AND role = 'nazim'
  ) THEN
    RAISE EXCEPTION 'Cannot deactivate a Nazim';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles
     SET is_active      = p_active,
         deactivated_at = CASE WHEN p_active THEN NULL ELSE NOW() END
   WHERE id = p_profile_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'),
          CASE WHEN p_active THEN 'profile_reactivated' ELSE 'profile_deactivated' END,
          'profiles', p_profile_id, jsonb_build_object('is_active', p_active));
END;
$function$;

REVOKE EXECUTE ON FUNCTION set_profile_active(UUID, BOOLEAN) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_profile_active(UUID, BOOLEAN) TO authenticated;

-- `org_members.is_active` has no equivalent of `set_profile_active` — it is
-- written by a direct client UPDATE through the `om_update_scoped` RLS
-- policy. Only `sync_org_member_scope` and `accept_pocket_to_circle` touch
-- this table otherwise, and neither writes `is_active`. There is no single
-- function to add a `deactivated_at` line to, so a BEFORE INSERT OR UPDATE
-- trigger is the only door every writer of this table passes through.
--
-- This trigger is also a GUARD, not just a convenience. `org_members` carries
-- table-level INSERT and UPDATE grants to `authenticated`, with no
-- column-level limit. `om_update_scoped` admits Circle and Pocket In-Charges,
-- and `om_insert_scoped` additionally admits the Bazm In-Charge — exactly the
-- people the leaderboard ranks — and its `WITH CHECK` constrains only
-- `member_type`/`circle_id`/`pocket_id`, not the timestamps. So:
--
--   · UPDATE: without this, an In-Charge could
--     `UPDATE org_members SET deactivated_at = '2020-01-01' WHERE id = ...`
--     on a member of their own scope without ever touching `is_active`,
--     collapsing that member's active span and inflating their own score;
--     `created_at` is the other end of the same span and equally exposed.
--     So on every UPDATE: if `is_active` did not change, `deactivated_at` is
--     pinned back to its old value — it may only move as a side effect of a
--     real activation change, never a direct write. `created_at` is always
--     pinned back — no legitimate flow rewrites it.
--   · INSERT: without this, the same grant lets an In-Charge mint a row with
--     a fabricated `created_at`/`deactivated_at` straight through PostgREST,
--     stretching or shrinking a span that was never real. `created_at` is a
--     row-creation timestamp, not a business date, and nothing should ever
--     set it by hand — `joined_date` is the column an In-Charge legitimately
--     sets for when someone actually joined. So every INSERT forces
--     `created_at := NOW()` and `deactivated_at := NULL`: a member is created
--     now, and created active.
--
-- Genuine `is_active` transitions on UPDATE still stamp/clear `deactivated_at`
-- exactly as before this round. `OLD` does not exist on INSERT, so the two
-- paths are kept separate by `TG_OP` and the INSERT branch never touches it.
CREATE OR REPLACE FUNCTION stamp_org_member_deactivated_at()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.created_at     := NOW();
    NEW.deactivated_at := NULL;
    RETURN NEW;
  END IF;

  IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
    NEW.deactivated_at := CASE WHEN NEW.is_active THEN NULL ELSE NOW() END;
  ELSE
    NEW.deactivated_at := OLD.deactivated_at;
  END IF;

  NEW.created_at := OLD.created_at;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger functions are invoked by the DML statement that fires them, not
-- called directly by a role — so this REVOKE is not what stands between a
-- client and the trigger; Postgres does not check EXECUTE for a trigger's own
-- firing. It matters anyway because a fresh `CREATE FUNCTION` grants EXECUTE
-- to PUBLIC by default, and 117 was written specifically to condemn leaving
-- that default in place rather than trust it to be harmless case by case.
-- Confirmed live: `anon` held EXECUTE here too before this line. No matching
-- GRANT TO authenticated follows — nothing should ever call this as an RPC.
REVOKE EXECUTE ON FUNCTION stamp_org_member_deactivated_at() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS org_members_stamp_deactivated_at ON org_members;
CREATE TRIGGER org_members_stamp_deactivated_at
  BEFORE INSERT OR UPDATE ON org_members
  FOR EACH ROW
  EXECUTE FUNCTION stamp_org_member_deactivated_at();


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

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

SELECT '§1 org_members deactivation trigger is enabled' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'org_members'::regclass
  AND tgname = 'org_members_stamp_deactivated_at'
  AND tgenabled = 'O';

SELECT '§1 trigger pins deactivated_at and created_at against direct writes' AS check,
       CASE WHEN pg_get_functiondef('stamp_org_member_deactivated_at'::regproc)
                 LIKE '%NEW.deactivated_at := OLD.deactivated_at%'
             AND pg_get_functiondef('stamp_org_member_deactivated_at'::regproc)
                 LIKE '%NEW.created_at := OLD.created_at%'
            THEN 1 ELSE 0 END AS found,
       CASE WHEN pg_get_functiondef('stamp_org_member_deactivated_at'::regproc)
                 LIKE '%NEW.deactivated_at := OLD.deactivated_at%'
             AND pg_get_functiondef('stamp_org_member_deactivated_at'::regproc)
                 LIKE '%NEW.created_at := OLD.created_at%'
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§1 trigger fires on INSERT as well as UPDATE' AS check,
       CASE WHEN pg_get_triggerdef(oid) LIKE '%BEFORE INSERT OR UPDATE%' THEN 1 ELSE 0 END AS found,
       CASE WHEN pg_get_triggerdef(oid) LIKE '%BEFORE INSERT OR UPDATE%' THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'org_members'::regclass
  AND tgname = 'org_members_stamp_deactivated_at';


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
  -- `scope_id` is NULL on the circle and pocket boards by design (it is only
  -- populated for the member board), and plain UNIQUE treats NULLs as
  -- distinct from each other — so a plain UNIQUE(season_id, board, scope_id,
  -- entity_id) would silently admit two identical circle/pocket standings for
  -- the same season. NULLS NOT DISTINCT closes that hole by making NULL
  -- collide with NULL for uniqueness purposes, which is exactly what the two
  -- NULL-scope boards need. Do not "simplify" this back to plain UNIQUE.
  UNIQUE NULLS NOT DISTINCT (season_id, board, scope_id, entity_id)
);

CREATE INDEX IF NOT EXISTS idx_standings_season_board
  ON leaderboard_standings(season_id, board);
CREATE INDEX IF NOT EXISTS idx_standings_scope
  ON leaderboard_standings(board, scope_id);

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

-- ── Grants ───────────────────────────────────────────────────────────────
--
-- RLS alone is not enough: Supabase's default ACL on schema `public` hands
-- every table `postgres` creates a blanket `arwdDxtm` grant to `anon` and
-- `authenticated` (SELECT/INSERT/UPDATE/DELETE/TRUNCATE/REFERENCES/TRIGGER),
-- and CREATE TABLE never asked either of those roles' permission. RLS with
-- no INSERT/UPDATE/DELETE policy blocks those three commands, but Postgres
-- does not run row security on TRUNCATE at all — it is table-level, not
-- row-level, so it is untouched by the SELECT-only policies above. Without
-- this REVOKE, anyone holding the anon key (embedded in every build of this
-- app) can `TRUNCATE leaderboard_standings` and empty every board at once.
-- Same technique as 99q_budgets.sql §5, 99b_soft_delete.sql §2, and
-- 100_close_badge_writes.sql: revoke the table-wide grant explicitly rather
-- than trust it to be absent, then hand back only what the client needs.
-- Do not read "RLS is ON" as proof this REVOKE is redundant — it is not.
REVOKE ALL ON leaderboard_seasons, leaderboard_standings
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON leaderboard_seasons, leaderboard_standings TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

-- Counting policies is not enough — a policy that exists but reads
-- `USING (FALSE)` would pass a plain COUNT(*) > 0 check while leaving the
-- table exactly as unreadable as `weekly_challenges` (RLS on, zero usable
-- policies). This asserts the SELECT policy's USING expression is the
-- literal `true` we wrote, i.e. it actually permits reads, not just exists.
SELECT '§2 both tables have RLS and a SELECT policy that actually permits reads' AS check,
       c.relname,
       c.relrowsecurity AS rls_on,
       (SELECT COUNT(*) FROM pg_policies pol
         WHERE pol.schemaname = 'public' AND pol.tablename = c.relname
           AND pol.cmd = 'SELECT' AND pol.qual = 'true') AS permissive_select_policies,
       CASE WHEN c.relrowsecurity
             AND (SELECT COUNT(*) FROM pg_policies pol
                   WHERE pol.schemaname = 'public' AND pol.tablename = c.relname
                     AND pol.cmd = 'SELECT' AND pol.qual = 'true') > 0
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

-- The check that would have caught the TRUNCATE hole: neither client role
-- may hold anything but SELECT on either table at the grant level, which is
-- the layer TRUNCATE actually respects (RLS does not apply to it).
SELECT '§2 anon/authenticated hold nothing but SELECT on both tables' AS check,
       STRING_AGG(DISTINCT grantee || ':' || privilege_type, ', ' ORDER BY grantee || ':' || privilege_type) AS extra_privileges,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
  AND table_name IN ('leaderboard_seasons', 'leaderboard_standings')
  AND grantee IN ('anon', 'authenticated')
  AND privilege_type <> 'SELECT';

-- The empirical NULLS NOT DISTINCT duplicate-rejection probe (BEGIN, two
-- identical NULL-scope inserts, expect the second to fail, ROLLBACK) is
-- deliberately NOT kept here: it is a guaranteed error by construction, and
-- this file is applied as one multi-statement batch. A guaranteed error left
-- in a file marked IDEMPOTENT would abort every later re-run of the whole
-- file (Task 3+ re-applies §1+§2 too) partway through, before it reaches
-- whatever those later sections add. It was run once, standalone, outside
-- this file; see the task-2 report for what was observed.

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

-- ⚠️ RAISES ON AN OUT-OF-RANGE INDEX RATHER THAN RETURNING A PLAUSIBLE DATE.
--
-- Without the guard, index 37 returns 2027-01-06 — a date in the FOLLOWING
-- year — and leaderboard_period_index() of that answers 0, not 37. A season
-- would be created carrying an identity that does not round-trip, and the
-- client's offline countdown would disagree with the server's reveal. Valid
-- indices are 0..36; day-of-year maxes at 366 and (366-1)/10 = 36.
CREATE OR REPLACE FUNCTION leaderboard_period_start(p_year INT, p_index INT)
RETURNS DATE AS $$
BEGIN
  IF p_index IS NULL OR p_index < 0 OR p_index > 36 THEN
    RAISE EXCEPTION 'leaderboard_period_start: period index % is out of range (valid 0..36)', p_index;
  END IF;
  RETURN make_date(p_year, 1, 1) + (p_index * 10);
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- ⚠️ REVOKE BEFORE GRANT, SAME AS 117 §2. A fresh `CREATE FUNCTION` grants
-- EXECUTE to PUBLIC by default, which is how `promote_user_to_nazim` ended up
-- callable by `anon` with the app's own public anon key. These two are pure
-- arithmetic with no data risk either way, but 117 was written specifically
-- to condemn "no REVOKE before the GRANT" as a pattern, not just that one
-- function — leaving it unrevoked here reproduces the exact hole 117 exists
-- to close. Confirmed live: `anon` held EXECUTE on both before this line.
REVOKE EXECUTE ON FUNCTION leaderboard_period_index(DATE)      FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION leaderboard_period_start(INT, INT)  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION leaderboard_period_index(DATE)      TO authenticated;
GRANT EXECUTE ON FUNCTION leaderboard_period_start(INT, INT)  TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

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

-- The round trip must hold, or the client's offline countdown drifts out of
-- step with the server's reveal. Index 36 is the short final period — 5 days
-- in a normal year, 6 in a leap year — and is the one case most likely to
-- break.
SELECT '§3 period_start/period_index round-trip' AS check, label, got, want,
       CASE WHEN got = want THEN 'OK' ELSE 'FAIL' END AS status
FROM (VALUES
  ('index 0 round-trips',
     leaderboard_period_index(leaderboard_period_start(2026, 0)), 0),
  ('index 1 round-trips',
     leaderboard_period_index(leaderboard_period_start(2026, 1)), 1),
  ('index 36 round-trips, normal year',
     leaderboard_period_index(leaderboard_period_start(2026, 36)), 36),
  ('index 36 round-trips, leap year',
     leaderboard_period_index(leaderboard_period_start(2024, 36)), 36)
) AS t(label, got, want);

-- The last day of either year must land in the final period, and the day
-- before a period's start must fall in the previous period.
SELECT '§3 final period boundaries' AS check, label, got, want,
       CASE WHEN got = want THEN 'OK' ELSE 'FAIL' END AS status
FROM (VALUES
  ('31 Dec 2026 is in period 36', leaderboard_period_index(DATE '2026-12-31'), 36),
  ('31 Dec 2024 is in period 36', leaderboard_period_index(DATE '2024-12-31'), 36),
  ('day before period 36 starts is 35',
     leaderboard_period_index(leaderboard_period_start(2026, 36) - 1), 35)
) AS t(label, got, want);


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

-- REVOKE before GRANT — see the note at leaderboard_period_index/_start above.
-- Confirmed live: `anon` held EXECUTE on this one too before this line.
REVOKE EXECUTE ON FUNCTION leaderboard_score(INT, NUMERIC, INT, NUMERIC) FROM PUBLIC, anon;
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
  WITH active_circles AS (
    -- A soft-deleted circle must not score or rank (`set_circle_active()`,
    -- 99b_soft_delete.sql). Filtered once, here, so every CTE below sources
    -- this instead of `circles` directly — a deactivated circle is invisible
    -- to the whole computation, not filtered out of a result afterwards.
    SELECT id FROM circles WHERE is_active
  ),
  held AS (
    SELECT c.id AS cid,
           (SELECT COUNT(*) FROM programs p
             WHERE p.circle_id = c.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year)::int AS n
    FROM active_circles c
  ),
  att AS (
    SELECT c.id AS cid,
           (SELECT COUNT(*) FROM attendance_records ar
              JOIN programs p ON p.id = ar.program_id
             WHERE p.circle_id = c.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year
               AND ar.entity_type = 'profile')::int AS n
    FROM active_circles c
  ),
  eff AS (
    SELECT c.id AS cid,
           COALESCE(SUM(
             (SELECT COUNT(*) FROM programs p
               WHERE p.circle_id = c.id
                 AND EXTRACT(YEAR FROM p.held_on) = p_year
                 -- 120: span starts at `circle_joined_at` (when they joined
                 -- THIS circle — patch 120), not `created_at` (when the
                 -- ACCOUNT was created). Someone who registered in January
                 -- and joined in October must only be charged from October;
                 -- `created_at` alone charged them the whole year and
                 -- systematically depressed every circle that recruits
                 -- existing app users. COALESCE keeps a profile with no join
                 -- date (pre-120 direct placements the backfill could not
                 -- date any better than `created_at`) scoring rather than
                 -- vanishing — do not "simplify" this back to bare
                 -- `pr.created_at`.
                 AND p.held_on >= COALESCE(pr.circle_joined_at, pr.created_at)::date
                 AND p.held_on <= COALESCE(pr.deactivated_at::date, CURRENT_DATE)
             )::numeric
           ), 0) AS raw,
           -- RULING (task 4): the size floor below counts ACTIVE members only.
           -- This headcount is deliberately a different population from
           -- `raw` above — `raw` sums pro-rata over EVERY profile the circle
           -- ever had, active or not, because a departure must not erase
           -- opportunities already missed. This headcount answers a
           -- different question — is there a real circle to rank right now —
           -- so it counts only who is still here.
           COUNT(pr.id) FILTER (WHERE pr.is_active)::int AS headcount
    FROM active_circles c
    LEFT JOIN profiles pr ON pr.circle_id = c.id
    GROUP BY c.id
  ),
  cons AS (
    SELECT c.id AS cid,
           COALESCE(
             COUNT(pr.id) FILTER (WHERE COALESCE(e.streak, 0) >= 3)::numeric
               / NULLIF(COUNT(pr.id), 0), 0) AS rate
    FROM active_circles c
    -- ⚠️ SPAN OVERLAP, NOT is_active, AND NOT ALL-TIME.
    --
    -- is_active alone would hand every In-Charge a one-click score raise:
    -- deactivate your least consistent member and the multiplier rises. That is
    -- the lever the pro-rata divisor was built to remove, coming back through
    -- the multiplier. All-time has no lever but never sheds anyone, because
    -- circle_id survives departure — a member who left years ago would hold
    -- their frozen streak against the circle forever.
    --
    -- Overlapping the scoring year is the same population `eff` already
    -- reasons about: someone deactivated today still counts for the rest of
    -- this year, and the annual reset drops them next year.
    LEFT JOIN profiles pr
           ON pr.circle_id = c.id
          -- 120: same substitution as `eff` above, and for the same reason —
          -- this predicate answers "were they on the roster for any part of
          -- p_year", and that has to be judged from when they joined THIS
          -- circle, not when the account was created. COALESCE again so a
          -- profile with no join date still participates instead of being
          -- silently dropped from the consistency population.
          AND EXTRACT(YEAR FROM COALESCE(pr.circle_joined_at, pr.created_at)) <= p_year
          AND (pr.deactivated_at IS NULL
               OR EXTRACT(YEAR FROM pr.deactivated_at) >= p_year)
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
-- `held_on` is a DATE and timezone-immune, but the active-span columns
-- (`profiles.created_at`, `profiles.deactivated_at`) are TIMESTAMPTZ, and
-- every `::date` cast and `EXTRACT(YEAR FROM ...)` on them resolves against
-- the CALLING SESSION's `TimeZone` GUC, not a fixed one — nothing in
-- pg_db_role_setting or pg_roles.rolconfig pins it. Task 5's snapshot
-- builder runs under pg_cron as `postgres`; client RPCs run through
-- PostgREST. Left unpinned, a member created at 2026-12-31 23:30 UTC falls
-- in 2026 for one caller and 2027 for another, and the same circle scores
-- differently depending on who asked. Pinned here so the function's answer
-- does not depend on who is asking.
$$ LANGUAGE sql STABLE SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

REVOKE EXECUTE ON FUNCTION leaderboard_circle_scores(INT)
  FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION
--
-- ⚠️ Do not seed fixture circles here. A patch is run against the live
-- database, and `DO $$ ... EXCEPTION WHEN OTHERS THEN RAISE NOTICE` does not
-- roll back — it catches the exception, the block completes, and any
-- fixtures commit. The formula's arithmetic is asserted here with NO
-- fixtures at all, through the pure `leaderboard_score` function. This
-- section only proves the aggregate is total: every circle gets a row,
-- nothing divides by zero, and every rate is in range.
-- ═══════════════════════════════════════════════════════════════════════════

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

-- A soft-deleted circle must NOT get a row — that is the fix in this round,
-- so the comparison population is active circles, not every circle.
SELECT '§4 every active circle scores without error' AS check,
       COUNT(*) AS rows_returned,
       (SELECT COUNT(*) FROM circles WHERE is_active) AS active_circles,
       CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM circles WHERE is_active)
            THEN 'OK' ELSE 'FAIL — an active circle produced no row' END AS status
FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);

SELECT '§4 a soft-deleted circle scores no row' AS check,
       COUNT(*) AS inactive_rows_returned,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — an inactive circle was ranked' END AS status
FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int) s
JOIN circles c ON c.id = s.circle_id AND NOT c.is_active;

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

SELECT '§4 size floor is 3 active members' AS check,
       COUNT(*) FILTER (WHERE is_ranked) AS ranked,
       COUNT(*) FILTER (WHERE NOT is_ranked) AS building,
       'informational — depends on live rosters' AS status
FROM leaderboard_circle_scores(EXTRACT(YEAR FROM CURRENT_DATE)::int);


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

-- ⚠️ TIMEZONE CONVENTION FOR THIS FILE: any function whose result depends on
-- CURRENT_DATE/NOW()/CURRENT_TIMESTAMP or on EXTRACT/a ::date cast applied to
-- a TIMESTAMPTZ column pins `SET TimeZone = 'UTC'`, the same way §4 pinned
-- leaderboard_circle_scores. A plain NOW() written straight into a
-- TIMESTAMPTZ column is an absolute instant and needs no pin — this rule is
-- only for values that get INTERPRETED against the session's clock (a day
-- number, a year, a date comparison). Without the pin here specifically: a
-- pg_cron build (role `postgres`) and a PostgREST-driven build (role
-- `authenticated`) can resolve CURRENT_DATE to different calendar days near
-- midnight UTC if their session TimeZone GUCs differ, so
-- leaderboard_period_index(CURRENT_DATE) returns two different indices and
-- the two callers create TWO SEASONS for what should be one period —
-- UNIQUE(year, period_index) does not catch this because the indices
-- genuinely differ. Pinned so "today" means the same day to every caller.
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
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, pg_temp
   SET TimeZone = 'UTC';

REVOKE EXECUTE ON FUNCTION leaderboard_build_snapshot()
  FROM PUBLIC, anon, authenticated;

-- The read path's entry point: returns the current period's season, building
-- it first if nothing has. SECURITY DEFINER because a client may not write to
-- either snapshot table and must not be able to.
--
-- No TimeZone pin needed HERE: this function body contains no date logic of
-- its own, only a call to leaderboard_build_snapshot(). A function-level SET
-- applies for the duration of that function's own execution regardless of
-- who calls it, so build_snapshot's pin above already governs every
-- CURRENT_DATE evaluation that happens on this path, cron or client. Adding
-- a second pin here would be decorative, not load-bearing — skipped per the
-- convention comment above: pin only where a function's own body needs it.
CREATE OR REPLACE FUNCTION leaderboard_current_season()
RETURNS UUID AS $$
  SELECT leaderboard_build_snapshot();
$$ LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION leaderboard_current_season() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_current_season() TO authenticated;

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


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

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
DECLARE
  v_season UUID;
BEGIN
  -- ⚠️ RESOLVED IN ITS OWN STATEMENT, AND THAT IS THE WHOLE POINT.
  --
  -- This used to read `WHERE ls.season_id = leaderboard_current_season()`.
  -- That function WRITES — it builds the period's snapshot when none exists —
  -- and calling it from inside the WHERE meant two failures. With rows present
  -- for other seasons, the INSERT happened but the same statement could not see
  -- its own writes, so the call that triggered the heal returned an empty board.
  -- With no rows at all, the scan had no candidate rows to filter, so the
  -- function was never called and the heal never fired. Assigning it first
  -- makes the call unconditional, and the RETURN QUERY below is a separate
  -- statement that can see what it wrote. This also resolves the season once
  -- per call instead of once per candidate row.
  v_season := leaderboard_current_season();

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    c.name,
    -- The circle wears its In-Charge's face. A circle has no photo of its own,
    -- and the In-Charge is who the standing is about.
    --
    -- `one_incharge_role` constrains a PROFILE to a single office, but nothing
    -- constrains a CIRCLE to a single In-Charge — two profiles can both carry
    -- `is_circle_incharge = TRUE` for the same circle. Without an ORDER BY,
    -- LIMIT 1 picks whichever row the planner happens to hand back first,
    -- which can differ call to call for no reason a user could explain: the
    -- face on the board would flicker between two people on refresh.
    -- `created_at` is a real, always-populated tie-break (the longer-tenured
    -- In-Charge wins), and `id` is appended only to force a strict total
    -- order in the near-impossible case two rows share a timestamp.
    (SELECT p.avatar_url FROM profiles p
      WHERE p.circle_id = c.id AND p.is_circle_incharge
      ORDER BY p.created_at, p.id LIMIT 1),
    0,
    ls.consistency,
    ls.is_ranked,
    -- COALESCE'd to FALSE: a Guest or a Nazim with no circle_id makes the bare
    -- comparison NULL, not FALSE. The guarantee belongs here, not in the Dart
    -- `?? false` that happens to cover it today.
    COALESCE(c.id = (SELECT circle_id FROM profiles WHERE id = auth.uid()), FALSE)
  FROM leaderboard_standings ls
  JOIN circles c ON c.id = ls.entity_id
  WHERE ls.season_id = v_season
    AND ls.board = 'circle'
  ORDER BY ls.is_ranked DESC, ls.rank_position, c.name;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, pg_temp;
-- VOLATILE, not STABLE, and deliberately so. This calls
-- `leaderboard_current_season()`, which INSERTs when the period has no snapshot
-- yet. PostgREST selects read-only transaction mode from a function's declared
-- volatility, not from the HTTP verb — a STABLE function is wrapped in
-- `SET TRANSACTION READ ONLY` even for POST, and the insert then fails with
-- 25006. SECURITY DEFINER does not help; it changes role, not transaction
-- access mode. The cost of VOLATILE is losing GET and read-replica eligibility,
-- neither of which this app uses.

REVOKE EXECUTE ON FUNCTION leaderboard_circles() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_circles() TO authenticated;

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
DECLARE
  v_season UUID;
BEGIN
  -- ⚠️ RESOLVED IN ITS OWN STATEMENT, AND THAT IS THE WHOLE POINT.
  --
  -- This used to read `WHERE ls.season_id = leaderboard_current_season()`.
  -- That function WRITES — it builds the period's snapshot when none exists —
  -- and calling it from inside the WHERE meant two failures. With rows present
  -- for other seasons, the INSERT happened but the same statement could not see
  -- its own writes, so the call that triggered the heal returned an empty board.
  -- With no rows at all, the scan had no candidate rows to filter, so the
  -- function was never called and the heal never fired. Assigning it first
  -- makes the call unconditional, and the RETURN QUERY below is a separate
  -- statement that can see what it wrote. This also resolves the season once
  -- per call instead of once per candidate row.
  v_season := leaderboard_current_season();

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    pk.name,
    -- Same non-determinism risk as the circle board's avatar pick, same fix:
    -- `created_at` (longer-tenured Pocket In-Charge wins), `id` appended only
    -- to force a strict total order on a timestamp tie.
    (SELECT p.avatar_url FROM profiles p
      WHERE p.pocket_id = pk.id AND p.is_pocket_incharge
      ORDER BY p.created_at, p.id LIMIT 1),
    0,
    ls.consistency,
    ls.is_ranked,
    -- COALESCE'd to FALSE: a Guest or a Nazim with no pocket_id makes the bare
    -- comparison NULL, not FALSE. The guarantee belongs here, not in the Dart
    -- `?? false` that happens to cover it today.
    COALESCE(pk.id = (SELECT pocket_id FROM profiles WHERE id = auth.uid()), FALSE)
  FROM leaderboard_standings ls
  JOIN pockets pk ON pk.id = ls.entity_id
  WHERE ls.season_id = v_season
    AND ls.board = 'pocket'
  ORDER BY ls.is_ranked DESC, ls.rank_position, pk.name;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, pg_temp;
-- VOLATILE, not STABLE, and deliberately so. This calls
-- `leaderboard_current_season()`, which INSERTs when the period has no snapshot
-- yet. PostgREST selects read-only transaction mode from a function's declared
-- volatility, not from the HTTP verb — a STABLE function is wrapped in
-- `SET TRANSACTION READ ONLY` even for POST, and the insert then fails with
-- 25006. SECURITY DEFINER does not help; it changes role, not transaction
-- access mode. The cost of VOLATILE is losing GET and read-replica eligibility,
-- neither of which this app uses.

REVOKE EXECUTE ON FUNCTION leaderboard_pockets() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION leaderboard_pockets() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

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


-- ═══════════════════════════════════════════════════════════════════════════
-- §7  REVOKE-BEFORE-GRANT HYGIENE
--
-- The four checks below are what a review of this file's own §3/§4 grants
-- should have caught: `leaderboard_period_index`, `leaderboard_period_start`
-- and `leaderboard_score` each got a `GRANT ... TO authenticated` with no
-- preceding `REVOKE ... FROM PUBLIC` above it, and `stamp_org_member_
-- deactivated_at` got no REVOKE at all. A fresh `CREATE FUNCTION` grants
-- EXECUTE to PUBLIC by default — the exact mechanism 117 exists to condemn
-- for `promote_user_to_nazim` — so `anon` held EXECUTE on all four before this
-- section was added. Zero data risk in practice (three are pure arithmetic
-- and the fourth is a trigger function nobody can invoke as an RPC — see its
-- own comment above), but the pattern is the thing 117 §2 was written to
-- rule out, not just that one function.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§7 anon holds EXECUTE on none of the previously-open functions' AS check,
       proname,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       CASE WHEN has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('leaderboard_period_index', 'leaderboard_period_start',
                   'leaderboard_score', 'stamp_org_member_deactivated_at')
ORDER BY proname;

-- The three read-only helpers must still work for a real client — only the
-- PUBLIC/anon hole closes, not the legitimate authenticated path.
SELECT '§7 authenticated can still call the three read-only helpers' AS check,
       proname,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authed,
       CASE WHEN has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('leaderboard_period_index', 'leaderboard_period_start', 'leaderboard_score')
ORDER BY proname;
