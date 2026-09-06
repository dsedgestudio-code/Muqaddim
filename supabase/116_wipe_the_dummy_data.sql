-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 116: WIPE THE DUMMY DATA
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ ⚠️ ⚠️  THIS DESTROYS EVERY ROW OF REAL CONTENT AND EVERY LOGIN.  ⚠️ ⚠️ ⚠️
--
-- There is no undo. There is no soft delete. `is_active = FALSE` is what this
-- app uses to retire a circle; this is not that. This empties the tables.
--
-- Run it once, deliberately, to take the database from "full of test rows" to
-- "ready for the real branch". Then run `promote_to_nazim.sql` to make the
-- first real account a Nazim, because nothing else can.
--
-- ── BEFORE YOU RUN IT ─────────────────────────────────────────────────────
--
--   1. Take a backup. Supabase → Database → Backups. If this is a paid
--      project you have PITR; if it is the free tier you have whatever you
--      exported yourself, which is probably nothing.
--   2. Run §0 ON ITS OWN first and read the counts. That is what you are
--      about to destroy. If a number surprises you, stop.
--   3. Be certain you are pointed at the right project. The dashboard shows
--      the project ref in the URL. Test and production look identical in the
--      SQL editor.
--   4. EMPTY THE FOUR STORAGE BUCKETS FIRST — avatars, library-books,
--      rudad-reports, wall-images. Dashboard → Storage → each bucket → select
--      all → delete. Delete the FILES, never the BUCKETS.
--
--      This is not something SQL can do: Supabase's `storage.protect_delete()`
--      trigger refuses direct deletion, and it is right to. §4 explains why,
--      and stops the patch if you skip this. `empty_storage_buckets.mjs` does
--      it for you if four buckets by hand is too many.
--
-- ── WHAT SURVIVES, AND WHY ────────────────────────────────────────────────
--
-- Four tables are REFERENCE DATA, seeded by earlier patches, and are left
-- alone entirely:
--
--   achievements        99d + 99z seed the badge catalogue. Wiping it would
--                       leave `recalculate_engagement()` awarding nothing, and
--                       the only way back is to replay 99d.
--   expense_categories  99e seeds these. An expense form with no categories
--                       cannot be submitted.
--   donation_types      00_schema. Legacy, superseded by the five collection
--                       tables, deliberately never dropped — left alone here
--                       for the same reason.
--   org_settings        Holds `area_name`, which every generated PDF and CSV
--                       prints. Kept, but its `updated_by` is nulled in §1.
--                       CHANGE THE AREA NAME rather than deleting the row.
--
-- A fifth is reference data that could not be left alone:
--
--   ceremonial_titles   Emptied in §2 and RE-SEEDED in §3. Not because its
--                       catalogue is dummy data — because
--                       `ceremonial_titles.created_by` references
--                       `profiles(id)`, and TRUNCATE refuses while a foreign
--                       key points at a table even when no row uses it. See
--                       §1. Custom titles invented during testing
--                       (`is_custom = TRUE`) are dummy data and do not come
--                       back.
--
-- Everything else in `public` is emptied, and so is every row in `auth.users`.
-- The storage buckets are emptied by YOU, before you start — see step 4 above.
--
-- ── WHAT IS NOT TOUCHED ───────────────────────────────────────────────────
--
-- No schema, function, policy, grant, trigger, index, view or publication is
-- altered. This patch removes DATA ONLY. Patches 00 through 115 stay applied
-- and do not need replaying afterwards.
--
-- ⚠️ AND IT IS NOT A MIGRATION. Numbered 116 so it files with its siblings,
-- but it is a one-off operation. Do NOT replay it as part of rebuilding a
-- database from scratch — 00→115 is the rebuild, and running this at the end
-- of that sequence would simply empty what you just built.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §0 — THE CENSUS. RUN THIS ALONE, FIRST, AND READ IT.
--
-- Select from here to the end of the section and run only that. Everything
-- with a non-zero count is about to cease to exist.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'auth.users'        AS table_name, COUNT(*) FROM auth.users
UNION ALL SELECT 'profiles',              COUNT(*) FROM profiles
UNION ALL SELECT 'org_members',           COUNT(*) FROM org_members
UNION ALL SELECT 'circles',               COUNT(*) FROM circles
UNION ALL SELECT 'pockets',               COUNT(*) FROM pockets
UNION ALL SELECT 'programs',              COUNT(*) FROM programs
UNION ALL SELECT 'attendance_records',    COUNT(*) FROM attendance_records
UNION ALL SELECT 'rudad_reports',         COUNT(*) FROM rudad_reports
UNION ALL SELECT 'wall_posts',            COUNT(*) FROM wall_posts
UNION ALL SELECT 'aanat_collection',      COUNT(*) FROM aanat_collection
UNION ALL SELECT 'fund_collection',       COUNT(*) FROM fund_collection
UNION ALL SELECT 'zaati_aanat_collection',COUNT(*) FROM zaati_aanat_collection
UNION ALL SELECT 'expenses',              COUNT(*) FROM expenses
UNION ALL SELECT 'month_closes',          COUNT(*) FROM month_closes
UNION ALL SELECT 'books',                 COUNT(*) FROM books
UNION ALL SELECT 'book_loans',            COUNT(*) FROM book_loans
UNION ALL SELECT 'audit_log',             COUNT(*) FROM audit_log
UNION ALL SELECT 'storage objects',       COUNT(*) FROM storage.objects
       WHERE bucket_id IN ('avatars','library-books','rudad-reports','wall-images')
ORDER BY 1;


-- ═══════════════════════════════════════════════════════════════════════════
-- §0b — WILL THE TRUNCATE SUCCEED? ASK BEFORE FINDING OUT.
--
-- ⚠️ WRITTEN AFTER §2 FAILED TWICE, EACH TIME NAMING ONE TABLE.
--
-- Postgres reports only the FIRST blocker it meets, so a wipe with three
-- problems takes three round trips to discover. This asks the database for all
-- of them at once: every table that is NOT in the truncate list but holds a
-- foreign key pointing at one that IS.
--
-- **Zero rows means §2 will succeed.** Any row is a decision to make first —
-- either that table's rows should die too (add it to §2 and re-seed anything
-- worth keeping, as §3 does for ceremonial_titles), or its reference should be
-- released (add an UPDATE to §1). Never reach for `CASCADE`, which decides for
-- you and always chooses death.
-- ═══════════════════════════════════════════════════════════════════════════

WITH wiped(t) AS (
  SELECT unnest(ARRAY[
    'profiles','org_members','circles','pockets','circle_join_requests',
    'pocket_to_circle_requests','programs','attendance_records',
    'member_engagement','member_achievements','member_title_assignments',
    'prayer_log','rudad_reports','incharge_notes','tasks','wall_posts',
    'wall_post_responses','announcements','in_app_notifications','nazim_nudges',
    'aanat_collection','fund_collection','zaati_aanat_collection',
    'special_cause_collections','special_causes','finance_members',
    'finance_muawineen','expenses','expense_splits','budgets',
    'budget_extension_requests','month_closes','opening_balances',
    'markaz_submissions','zakat_transactions','donations','books','book_loans',
    'book_requests','audit_log','weekly_challenges','ceremonial_titles'])
)
SELECT src.relname  AS blocking_table,
       tgt.relname  AS it_references,
       c.conname    AS constraint_name
FROM pg_constraint c
JOIN pg_class     src ON src.oid = c.conrelid
JOIN pg_class     tgt ON tgt.oid = c.confrelid
JOIN pg_namespace n   ON n.oid   = src.relnamespace
WHERE c.contype = 'f'
  AND n.nspname = 'public'
  AND tgt.relname IN (SELECT t FROM wiped)
  AND src.relname NOT IN (SELECT t FROM wiped)
ORDER BY 1, 2;


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 — RELEASE THE REFERENCE THAT §5 WOULD TRIP OVER
--
-- `org_settings` is kept, and `org_settings.updated_by` references
-- `auth.users(id)` with NO on-delete clause — so it means NO ACTION, and §5's
-- `DELETE FROM auth.users` would fail on a foreign-key violation naming a
-- table nobody was thinking about. The column is nullable and means nothing
-- once the person it names no longer exists.
--
-- ⚠️ THIS TRICK DOES NOT WORK FOR TRUNCATE, AND TWO DRAFTS OF THIS PATCH GOT
-- THAT WRONG.
--
-- `DELETE` checks ROWS: null the column, and the delete is satisfied.
-- `TRUNCATE` checks CONSTRAINTS: it refuses while any foreign key POINTS AT
-- the table, whether or not a single row uses it — an entirely empty
-- referencing table still blocks it.
--
-- So `ceremonial_titles.created_by → profiles(id)` could not be nulled out of
-- the way. It had to join the truncate in §2 and be re-seeded in §3. That is
-- the whole reason those two sections look the way they do.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE org_settings SET updated_by = NULL WHERE updated_by IS NOT NULL;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 — EMPTY THE TABLES
--
-- ⚠️ ONE TRUNCATE, AND DELIBERATELY WITHOUT `CASCADE`.
--
-- Truncating a list of tables together satisfies the foreign keys between
-- them, so no delete order has to be worked out and nothing is left orphaned.
-- `CASCADE` is omitted on purpose: with it, a table missing from this list
-- would be silently emptied too. Without it, Postgres REFUSES and names the
-- table that still references one of these.
--
-- So if this errors with `cannot truncate a table referenced in a foreign key
-- constraint`, that is the patch working. Read the table it names, satisfy
-- yourself it should be wiped, add it to this list, and run again.
--
-- `RESTART IDENTITY` resets any sequence, so the first real row is number 1
-- rather than continuing from wherever the test data stopped.
-- ═══════════════════════════════════════════════════════════════════════════

TRUNCATE TABLE
  -- People and structure. `profiles` goes here rather than by cascade from
  -- auth.users, so this statement is complete on its own.
  profiles,
  org_members,
  circles,
  pockets,
  circle_join_requests,
  pocket_to_circle_requests,

  -- Programmes and the record they leave
  programs,
  attendance_records,
  member_engagement,
  member_achievements,
  member_title_assignments,
  prayer_log,

  -- Rudad
  rudad_reports,
  incharge_notes,
  tasks,

  -- The walls
  wall_posts,
  wall_post_responses,
  announcements,
  in_app_notifications,
  nazim_nudges,

  -- Finance: the four collection streams
  aanat_collection,
  fund_collection,
  zaati_aanat_collection,
  special_cause_collections,
  special_causes,

  -- Finance: rosters, outflow, ceilings and the close
  finance_members,
  finance_muawineen,
  expenses,
  expense_splits,
  budgets,
  budget_extension_requests,
  month_closes,
  opening_balances,
  markaz_submissions,
  zakat_transactions,
  donations,

  -- Library
  books,
  book_loans,
  book_requests,

  -- Everything anybody did
  audit_log,

  -- Deny-all and deferred to a later build; empty either way
  weekly_challenges,

  -- ⚠️ HERE UNWILLINGLY. This is a seeded catalogue and the patch would rather
  -- keep it, but `ceremonial_titles.created_by` references `profiles(id)` and
  -- TRUNCATE refuses while that constraint exists — see §1. Truncating it
  -- together with `profiles` is the only way to satisfy Postgres without
  -- `CASCADE`, so §3 puts the seeded row back immediately afterwards. Any
  -- title somebody invented during testing (`is_custom = TRUE`) is dummy data
  -- and is meant to go.
  ceremonial_titles
RESTART IDENTITY;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 — PUT THE SEEDED TITLE BACK
--
-- `ceremonial_titles` was emptied in §2 only to satisfy TRUNCATE, not because
-- its catalogue is dummy data. This restores exactly what `00_schema.sql:995`
-- seeds, and nothing else — `is_custom = FALSE` is what marks a row as part of
-- the shipped catalogue rather than something a Nazim added later.
--
-- `created_by` stays NULL: the account that would have owned it no longer
-- exists, and the seeded row was never owned by anybody in the first place.
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO ceremonial_titles (name, description, is_custom) VALUES
  ('Rawabit', 'Pre-defined ceremonial title — display only, no system effect', FALSE)
ON CONFLICT (name) DO NOTHING;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 — THE UPLOADED FILES ARE **NOT** DELETED HERE. THIS ONLY CHECKS THEM.
--
-- ⚠️ SQL CANNOT DELETE FROM STORAGE ON SUPABASE, AND SHOULD NOT.
--
-- An earlier draft ran `DELETE FROM storage.objects` and was refused:
--
--     42501: Direct deletion from storage tables is not allowed.
--     Use the Storage API instead.
--     CONTEXT: PL/pgSQL function storage.protect_delete()
--
-- That trigger is correct and worth leaving alone. A row in `storage.objects`
-- is only the INDEX of a file; the file itself lives in object storage, which
-- no SQL statement can reach. Deleting the row would strand the bytes — billed
-- forever, referenced by nothing, invisible to every dashboard. That is the
-- "orphaned objects" the hint warns about, and it is unrecoverable in the
-- sense that nothing left in the database knows the files exist.
--
-- ── SO EMPTY THE BUCKETS FIRST, BY HAND ───────────────────────────────────
--
-- Supabase dashboard → Storage → each of these four buckets → select all →
-- delete:
--
--     avatars · library-books · rudad-reports · wall-images
--
-- ⚠️ DELETE THE FILES, NEVER THE BUCKETS. `99i` writes the Storage policies
-- against those exact bucket ids and nothing here recreates them. A deleted
-- bucket means replaying 99i.
--
-- `promote_to_nazim.sql`'s sibling script `empty_storage_buckets.mjs` does the
-- same thing through the Storage API if four buckets by hand is too many.
--
-- ── AND IT MUST HAPPEN BEFORE §5 ──────────────────────────────────────────
--
-- `storage.objects.owner` references `auth.users(id)`. Depending on the
-- Supabase version that foreign key is either `ON DELETE SET NULL` or plain
-- `NO ACTION`, and if it is the latter then §5 fails while any object survives
-- — with a foreign-key error naming a schema this patch otherwise never
-- touches. Rather than depend on which version you are on, the check below
-- simply refuses to continue.
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE
  v_left INT;
BEGIN
  SELECT COUNT(*) INTO v_left
  FROM storage.objects
  WHERE bucket_id IN ('avatars', 'library-books', 'rudad-reports', 'wall-images');

  IF v_left > 0 THEN
    RAISE EXCEPTION
      'STOP — % file(s) still in the storage buckets. Empty avatars, '
      'library-books, rudad-reports and wall-images from the dashboard (or run '
      'empty_storage_buckets.mjs), then run this patch again. Deleting the '
      'accounts in §5 while these exist can fail on storage.objects.owner.',
      v_left;
  END IF;

  RAISE NOTICE 'Storage buckets are empty. Continuing.';
END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 — THE LOGINS
--
-- Every account, including yours. After this runs nobody can sign in until
-- somebody signs up again through the app.
--
-- ⚠️ THE ORDER OF WORK AFTER THIS PATCH:
--
--   1. Open the app and REGISTER the real Nazim's account normally.
--   2. Run `promote_to_nazim.sql` against that email.
--   3. Fully close and reopen the app — the role is read at startup.
--   4. Create the real circles and pockets, then assign the other offices
--      from inside the app.
--
-- Step 2 is not optional and cannot be done from the app. `assign_role()`
-- sets the In-Charge and department flags but NEVER writes `profiles.role`,
-- and it refuses anybody who is not already a Nazim. There is no first Nazim
-- without a direct write.
--
-- `ON DELETE CASCADE` on `profiles.id` clears any profile row that somehow
-- survived §2, along with everything hanging off it.
-- ═══════════════════════════════════════════════════════════════════════════

DELETE FROM auth.users;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6 — VERIFICATION
--
-- ⚠️ ONE QUERY, AND THAT IS THE POINT.
--
-- This was three separate SELECTs and it was a mistake. The Supabase SQL
-- editor renders only the LAST result set of a multi-statement run, so the two
-- checks that matter — did everything actually empty, did the reference data
-- survive — were computed and then thrown away. All you saw was `tables
-- intact`, which is the least interesting of the three: it confirms the schema
-- was not damaged by a patch that never touches the schema.
--
-- A verification block you cannot read is not a verification block. The three
-- checks are now one result set with one row each.
--
-- EVERY status COLUMN MUST READ OK. A FAIL means the wipe was partial, which
-- is worse than either full or none — read the `detail` column and finish it
-- by hand before letting anybody register.
-- ═══════════════════════════════════════════════════════════════════════════

WITH remaining AS (
  SELECT (SELECT COUNT(*) FROM auth.users)               AS n_auth,
         (SELECT COUNT(*) FROM profiles)
       + (SELECT COUNT(*) FROM org_members)
       + (SELECT COUNT(*) FROM circles)
       + (SELECT COUNT(*) FROM pockets)
       + (SELECT COUNT(*) FROM programs)
       + (SELECT COUNT(*) FROM attendance_records)
       + (SELECT COUNT(*) FROM rudad_reports)
       + (SELECT COUNT(*) FROM wall_posts)
       + (SELECT COUNT(*) FROM aanat_collection)
       + (SELECT COUNT(*) FROM fund_collection)
       + (SELECT COUNT(*) FROM zaati_aanat_collection)
       + (SELECT COUNT(*) FROM special_cause_collections)
       + (SELECT COUNT(*) FROM expenses)
       + (SELECT COUNT(*) FROM month_closes)
       + (SELECT COUNT(*) FROM opening_balances)
       + (SELECT COUNT(*) FROM books)
       + (SELECT COUNT(*) FROM book_loans)
       + (SELECT COUNT(*) FROM audit_log)                AS n_public,
         (SELECT COUNT(*) FROM storage.objects
          WHERE bucket_id IN ('avatars','library-books',
                              'rudad-reports','wall-images')) AS n_files,
         (SELECT COUNT(*) FROM achievements)             AS n_ach,
         (SELECT COUNT(*) FROM expense_categories)       AS n_cat,
         (SELECT COUNT(*) FROM ceremonial_titles
          WHERE NOT is_custom)                           AS n_titles,
         (SELECT COUNT(*) FROM org_settings)             AS n_settings,
         (SELECT COUNT(*) FROM information_schema.tables
          WHERE table_schema = 'public'
            AND table_type = 'BASE TABLE')               AS n_tables
)
SELECT '1 · emptied' AS check,
       format('auth %s · public rows %s · files %s', n_auth, n_public, n_files) AS detail,
       CASE WHEN n_auth + n_public + n_files = 0
            THEN 'OK' ELSE 'FAIL — something survived' END AS status
FROM remaining
UNION ALL
SELECT '2 · reference data',
       format('achievements %s · categories %s · seeded titles %s · settings %s',
              n_ach, n_cat, n_titles, n_settings),
       CASE WHEN n_ach > 0 AND n_cat > 0 AND n_titles > 0
            THEN 'OK' ELSE 'FAIL — replay 99d / 99e, or re-run §3' END
FROM remaining
UNION ALL
SELECT '3 · schema intact',
       format('%s tables in public', n_tables),
       CASE WHEN n_tables >= 46
            THEN 'OK' ELSE 'FAIL — a table is missing; this patch drops none' END
FROM remaining
ORDER BY 1;
