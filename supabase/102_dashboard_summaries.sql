-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 102 · COUNTING BELONGS IN THE DATABASE
--
-- ⚠️ THIS IS THE LAG. Not a slow query — a slow SHAPE.
--
-- `nazimSummary` awaited SEVEN providers in series, and each one is a whole
-- table:
--
--     circlesNotifier        every circle
--     pocketsNotifier        every pocket
--     membersNotifier        EVERY org_member
--     programsNotifier       TWELVE MONTHS of programmes
--     roofkaList             every promoted profile
--     financeNotifier        the carry-forward chain
--     currentMonthRudad      every Rudad ever filed, then filtered in Dart
--
-- Seven round trips, one after another, downloading the entire organisation —
-- to produce SEVEN INTEGERS. On a phone at 200ms that is over a second of
-- latency before the first pixel, and megabytes of JSON decoded on the main
-- isolate, which is the part that actually stutters.
--
-- The circle and pocket dashboards have the same disease in smaller form.
--
-- ── WHAT CHANGES ──────────────────────────────────────────────────────────
-- One function per dashboard, returning one row of numbers. Postgres counts
-- rows for a living; it does it against an index without sending them
-- anywhere. Roughly 200 bytes and one round trip instead of megabytes and
-- seven.
--
-- ⚠️ SECURITY INVOKER — these are plain functions, NOT definers. Every count
-- therefore runs under the caller's own RLS and reports exactly what that
-- person may see. A definer here would have been faster to write and would
-- have leaked the whole organisation's numbers to anyone who called it.
--
-- Run AFTER 101_honours.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §4.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. The Nazim's cockpit ────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION nazim_summary()
RETURNS TABLE (
  circle_count        INT,
  pocket_count        INT,
  member_count        INT,
  roofka_count        INT,
  programs_this_month INT,
  expected_rudad      INT,
  filed_rudad         INT,
  finance_balance     NUMERIC
) AS $$
  SELECT
    (SELECT COUNT(*)::INT FROM circles      WHERE is_active),
    (SELECT COUNT(*)::INT FROM pockets      WHERE is_active),
    (SELECT COUNT(*)::INT FROM org_members  WHERE is_active),
    (SELECT COUNT(*)::INT FROM profiles     WHERE role = 'roofka' AND is_active),
    (SELECT COUNT(*)::INT FROM programs
      WHERE held_on >= date_trunc('month', CURRENT_DATE)
        AND held_on <  date_trunc('month', CURRENT_DATE) + INTERVAL '1 month'),
    -- One Rudad expected per active circle and per active pocket.
    (SELECT COUNT(*)::INT FROM circles WHERE is_active)
      + (SELECT COUNT(*)::INT FROM pockets WHERE is_active),
    (SELECT COUNT(*)::INT FROM rudad_reports
      WHERE month = EXTRACT(MONTH FROM CURRENT_DATE)::INT
        AND year  = EXTRACT(YEAR  FROM CURRENT_DATE)::INT
        AND status <> 'draft'),
    -- The running balance as of the latest month that has any movement.
    COALESCE((SELECT cumulative_balance FROM carry_forward_balance
               ORDER BY year DESC, month DESC LIMIT 1), 0);
$$ LANGUAGE sql STABLE SET search_path = public, pg_temp;

GRANT EXECUTE ON FUNCTION nazim_summary() TO authenticated;


-- ── §2. The Circle In-Charge's ─────────────────────────────────────────────
--
-- No circle filter is written here and none is needed: `prog_select_*`,
-- `om_select_*` and `cjr_select_circle_ic` already restrict every one of these
-- tables to the caller's own circle. Adding a `WHERE circle_id = my_circle_id()`
-- would put the rule in a second place where it can drift from the first.

CREATE OR REPLACE FUNCTION circle_summary()
RETURNS TABLE (
  member_count        INT,
  programs_this_month INT,
  pending_requests    INT
) AS $$
  SELECT
    (SELECT COUNT(*)::INT FROM org_members
      WHERE is_active AND circle_id = my_circle_id()),
    (SELECT COUNT(*)::INT FROM programs
      WHERE circle_id = my_circle_id()
        AND held_on >= date_trunc('month', CURRENT_DATE)
        AND held_on <  date_trunc('month', CURRENT_DATE) + INTERVAL '1 month'),
    (SELECT COUNT(*)::INT FROM circle_join_requests
      WHERE status = 'pending' AND circle_id = my_circle_id());
$$ LANGUAGE sql STABLE SET search_path = public, pg_temp;

GRANT EXECUTE ON FUNCTION circle_summary() TO authenticated;


-- ── §3. The Pocket In-Charge's ─────────────────────────────────────────────
--
-- Carries the last programme's id and name as well as the counts: the pocket
-- dashboard's "who missed the last gathering" list hangs off it, and fetching
-- every programme just to read the newest one is the same waste in miniature.

CREATE OR REPLACE FUNCTION pocket_summary()
RETURNS TABLE (
  member_count         INT,
  programs_this_month  INT,
  last_program_id      UUID,
  last_program_name    TEXT,
  last_program_on      DATE
) AS $$
  SELECT
    (SELECT COUNT(*)::INT FROM org_members
      WHERE is_active AND pocket_id = my_pocket_id()),
    (SELECT COUNT(*)::INT FROM programs
      WHERE pocket_id = my_pocket_id()
        AND held_on >= date_trunc('month', CURRENT_DATE)
        AND held_on <  date_trunc('month', CURRENT_DATE) + INTERVAL '1 month'),
    p.id, p.name, p.held_on
  FROM (SELECT id, name, held_on FROM programs
         WHERE pocket_id = my_pocket_id()
         ORDER BY held_on DESC LIMIT 1) p
  -- A pocket with no programme yet must still return its counts, so the
  -- single-row join has to survive an empty right side.
  RIGHT JOIN (SELECT 1) AS always ON TRUE;
$$ LANGUAGE sql STABLE SET search_path = public, pg_temp;

GRANT EXECUTE ON FUNCTION pocket_summary() TO authenticated;


-- ── §3a. The prayer streak, without the loop ───────────────────────────────
--
-- `my_prayer_streak()` (99z §2) walked backwards one day at a time, running an
-- EXISTS per day. A hundred-day streak was a hundred index scans inside the
-- function, and it is called on every dashboard build.
--
-- One pass instead. The trick is the classic gaps-and-islands shape: number the
-- complete days most-recent-first, subtract the row number from the date, and
-- every consecutive run collapses to the same constant. Count the run that
-- contains the starting day.
--
-- ⚠️ TODAY STILL NEVER BREAKS A STREAK, and that rule is why the anchor is
-- computed rather than assumed: at 9am nobody has prayed Isha, and a streak
-- that read zero every morning would be the least useful kind of accurate.
CREATE OR REPLACE FUNCTION my_prayer_streak()
RETURNS INT AS $$
  WITH complete AS (
    SELECT prayed_on
      FROM prayer_log
     WHERE user_id = auth.uid()
     GROUP BY prayed_on
    HAVING COUNT(*) = 5
  ),
  anchor AS (
    SELECT CASE
             WHEN EXISTS (SELECT 1 FROM complete WHERE prayed_on = CURRENT_DATE)
             THEN CURRENT_DATE ELSE CURRENT_DATE - 1
           END AS day
  ),
  runs AS (
    SELECT c.prayed_on,
           c.prayed_on - (ROW_NUMBER() OVER (ORDER BY c.prayed_on DESC))::INT
             AS grp
      FROM complete c, anchor a
     WHERE c.prayed_on <= a.day
  )
  SELECT COALESCE(COUNT(*)::INT, 0)
    FROM runs
   WHERE grp = (SELECT r.grp FROM runs r, anchor a
                 WHERE r.prayed_on = a.day);
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION my_prayer_streak() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION my_prayer_streak() TO authenticated;


-- ── §3b. Indexes the new counts lean on ────────────────────────────────────
-- Counting programmes in a month is now the hottest query on three dashboards.

CREATE INDEX IF NOT EXISTS idx_programs_circle_held
  ON programs(circle_id, held_on) WHERE circle_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_programs_pocket_held
  ON programs(pocket_id, held_on) WHERE pocket_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_rudad_period
  ON rudad_reports(year, month);

-- Pending requests are a tiny slice of a growing table; the partial index keeps
-- the badge count off a sequential scan forever.
CREATE INDEX IF NOT EXISTS idx_cjr_pending
  ON circle_join_requests(circle_id) WHERE status = 'pending';


-- ═══════════════════════════════════════════════════════════════════════════
-- §4. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'all three summaries exist' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('nazim_summary', 'circle_summary', 'pocket_summary');

-- ⚠️ THE SECURITY ONE. These must NOT be SECURITY DEFINER: they count rows
-- across circles, members and finance, and a definer would report the whole
-- organisation's numbers to whoever called it regardless of role.
SELECT 'summaries run as the caller' AS check,
       COUNT(*) FILTER (WHERE prosecdef) AS definers,
       CASE WHEN COUNT(*) FILTER (WHERE prosecdef) = 0 THEN 'OK'
            ELSE 'FAIL — these leak across roles' END AS status
FROM pg_proc
WHERE proname IN ('nazim_summary', 'circle_summary', 'pocket_summary');

-- The streak must have stopped looping. A plpgsql body here means the old
-- day-by-day version is still installed.
SELECT 'prayer streak is a single query' AS check,
       prolang::regtype::text AS lang,
       CASE WHEN prosrc NOT LIKE '%LOOP%' THEN 'OK'
            ELSE 'FAIL — still one scan per day' END AS status
FROM pg_proc WHERE proname = 'my_prayer_streak';

SELECT 'supporting indexes' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN ('idx_programs_circle_held', 'idx_programs_pocket_held',
                    'idx_rudad_period', 'idx_cjr_pending');

-- Informational: what the Nazim's dashboard now costs. This whole row is what
-- used to be seven full-table downloads.
SELECT 'nazim cockpit, in one row' AS check, * FROM nazim_summary();
