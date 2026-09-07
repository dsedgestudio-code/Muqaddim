-- 154 — STAGE 1b: every scoped row carries its halqa.
--
-- Run AFTER 153. IDEMPOTENT. See HALQA.md.
--
-- ── STILL SEALS NOTHING ─────────────────────────────────────────────────────
--
-- Adds the column, backfills it, and defaults it on write. No policy reads it
-- yet, so the app behaves exactly as before — same reasoning as 153: the
-- schema change and the 79 policy rewrites have to be separately provable, or
-- a failure in either is indistinguishable from a failure in the other.
--
-- ── WHAT IS GLOBAL, AND WHY ─────────────────────────────────────────────────
--
-- Owner's rule is "everything is a full copy except the library". Four more
-- tables are global for the SAME reason he gave for the library — "it is a
-- global thing, anyone can put anything on it":
--
--   books, achievements     catalogues of things, not halqa data
--   expense_categories      shared vocabulary. Per-halqa taxonomies would
--   donation_types          leave a new halqa unable to file an expense on
--   ceremonial_titles       its first day, buying nothing: a category is a
--                           LABEL, and labels are not what the seal protects.
--   leaderboard_seasons     one 10-day clock for the region (owner)
--   org_settings            an Ilaqa is one city (owner)
--   app_settings            two rows of key/value app config
--
-- ⚠️ THE DATA THAT REFERENCES THEM IS NOT GLOBAL. `expenses` carries a
-- category and is per halqa; `special_causes` is a CAMPAIGN rather than a
-- label, so it is per halqa too. The line is between vocabulary and records.
--
-- Three more tables need no halqa because they are already scoped to one
-- PERSON — `prayer_log`, `user_devices`, `in_app_notifications`. A column
-- there would be a second source of truth for something `user_id` already
-- answers.
--
-- ── ⚠️ AND `audit_log` IS EXCLUDED, FOR A REASON WORTH READING ──────────────
--
-- It is APPEND-ONLY, enforced by `guard_audit_append_only()`, which raises on
-- any UPDATE with no escape hatch of any kind. Backfilling a column into it
-- means disabling a security trigger, and "briefly disable the thing that
-- stops audit history being edited" is not a migration step worth writing.
--
-- It does not need one. Every row already carries `actor_id`, and a person
-- belongs to exactly one halqa — so the audit trail's scope is derivable from
-- a fact that is already true, and its policy joins `profiles` instead. One
-- less column, no trigger touched, no historical row rewritten, and the six
-- rows that exist keep the immutability they were given.
--
-- The join costs nothing here: `audit_log` has six rows, one reader, and one
-- screen.

BEGIN;

DO $seal$
DECLARE
  -- The 42 tables that hold halqa data.
  v_tables TEXT[] := ARRAY[
    'aanat_collection', 'announcements', 'attendance_records',
    'bazms', 'book_loans', 'book_requests', 'budget_extension_requests',
    'budgets', 'circle_crowns', 'circle_join_requests', 'circles',
    'donations', 'expense_splits', 'expenses', 'finance_members',
    'finance_muawineen', 'fund_collection', 'incharge_notes',
    'leaderboard_standings', 'markaz_submissions', 'member_achievements',
    'member_engagement', 'member_medals', 'member_title_assignments',
    'month_closes', 'nazim_nudges', 'opening_balances', 'org_members',
    'pocket_to_circle_requests', 'pockets', 'problem_reports', 'programs',
    'rudad_reports', 'special_cause_collections', 'special_causes', 'tasks',
    'wall_post_responses', 'wall_posts', 'weekly_challenges',
    'zaati_aanat_collection', 'zakat_transactions'
  ];
  v_t       TEXT;
  v_paposh  UUID;
  v_added   INT := 0;
  v_filled  INT := 0;
  v_rows    INT;
BEGIN
  SELECT id INTO v_paposh FROM halqas ORDER BY created_at LIMIT 1;
  IF v_paposh IS NULL THEN
    RAISE EXCEPTION 'no halqa exists — run 153 first';
  END IF;

  FOREACH v_t IN ARRAY v_tables LOOP
    IF NOT EXISTS (SELECT 1 FROM information_schema.tables
                    WHERE table_schema = 'public' AND table_name = v_t) THEN
      RAISE NOTICE 'SKIP % — no such table', v_t;
      CONTINUE;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                    WHERE table_name = v_t AND column_name = 'halqa_id') THEN
      EXECUTE format(
        'ALTER TABLE %I ADD COLUMN halqa_id UUID REFERENCES halqas(id)', v_t);
      v_added := v_added + 1;
    END IF;

    -- ⚠️ THE DEFAULT IS WHAT KEEPS THIS TRUE WITHOUT TOUCHING THE CLIENT.
    -- Every insert from the app carries the writer's own halqa whether or not
    -- the Dart knows halqas exist. Without it, stage 2 would have to find and
    -- edit every insert in the codebase, and the one it missed would write an
    -- unscoped row that no policy could ever return.
    EXECUTE format(
      'ALTER TABLE %I ALTER COLUMN halqa_id SET DEFAULT my_halqa_id()', v_t);

    -- Backfill. There is exactly one halqa, so there is no judgement here and
    -- no row that could belong anywhere else.
    EXECUTE format('UPDATE %I SET halqa_id = $1 WHERE halqa_id IS NULL', v_t)
      USING v_paposh;
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    v_filled := v_filled + v_rows;

    -- Every policy is about to filter on this column on every read.
    EXECUTE format(
      'CREATE INDEX IF NOT EXISTS %I ON %I(halqa_id)', v_t || '_halqa_idx', v_t);
  END LOOP;

  RAISE NOTICE 'columns added: %, rows backfilled: %', v_added, v_filled;
END;
$seal$;

-- ── Proof ───────────────────────────────────────────────────────────────────
DO $verify$
DECLARE
  v_missing TEXT;
  v_nulls   TEXT;
  v_nodef   TEXT;
BEGIN
  -- (a) Every table that should have the column, has it.
  SELECT string_agg(t, ', ') INTO v_missing FROM (
    SELECT cls.relname AS t
      FROM pg_class cls JOIN pg_namespace n ON n.oid = cls.relnamespace
     WHERE n.nspname = 'public' AND cls.relkind = 'r' AND cls.relrowsecurity
       AND cls.relname NOT IN ('halqas', 'achievements', 'books',
                               'leaderboard_seasons', 'org_settings',
                               'app_settings', 'expense_categories',
                               'donation_types', 'ceremonial_titles',
                               'prayer_log', 'user_devices',
                               'in_app_notifications', 'profiles', 'audit_log')
       AND NOT EXISTS (SELECT 1 FROM information_schema.columns co
                        WHERE co.table_name = cls.relname
                          AND co.column_name = 'halqa_id')
  ) x;
  IF v_missing IS NULL THEN
    RAISE NOTICE 'OK   every scoped table carries halqa_id';
  ELSE
    RAISE NOTICE 'FAIL these have no halqa_id: %', v_missing;
  END IF;

  -- (b) ⚠️ AND NOT ONE ROW IS UNSCOPED. A NULL here survives the backfill and
  --     then becomes invisible to everybody the moment policies filter on the
  --     column — data loss shaped like a permissions bug, which is the worst
  --     kind to diagnose later.
  SELECT string_agg(format('%s(%s)', t, n), ', ') INTO v_nulls FROM (
    SELECT co.table_name AS t,
           (xpath('/row/c/text()',
              query_to_xml(format('SELECT count(*) AS c FROM %I WHERE halqa_id IS NULL',
                                  co.table_name), false, true, '')))[1]::text::int AS n
      FROM information_schema.columns co
      JOIN pg_class cls ON cls.relname = co.table_name
     WHERE co.column_name = 'halqa_id' AND co.table_schema = 'public'
       AND cls.relkind = 'r'
  ) x WHERE n > 0;
  IF v_nulls IS NULL THEN
    RAISE NOTICE 'OK   no row anywhere is left without a halqa';
  ELSE
    RAISE NOTICE 'FAIL rows with no halqa: %', v_nulls;
  END IF;

  -- (c) The default is set everywhere, or stage 2 writes unscoped rows.
  SELECT string_agg(co.table_name, ', ') INTO v_nodef
    FROM information_schema.columns co
    JOIN pg_class cls ON cls.relname = co.table_name
   WHERE co.column_name = 'halqa_id' AND co.table_schema = 'public'
     AND cls.relkind = 'r' AND co.table_name <> 'profiles'
     AND (co.column_default IS NULL
          OR co.column_default NOT LIKE '%my_halqa_id%');
  IF v_nodef IS NULL THEN
    RAISE NOTICE 'OK   every halqa_id defaults to the writer''s own halqa';
  ELSE
    RAISE NOTICE 'FAIL no default on: %', v_nodef;
  END IF;
END;
$verify$;

COMMIT;
