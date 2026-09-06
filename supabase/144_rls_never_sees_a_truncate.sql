-- ═══════════════════════════════════════════════════════════════════════════
-- 144 · RLS NEVER SEES A TRUNCATE
--
-- Run AFTER 143. IDEMPOTENT. Revokes TRUNCATE, REFERENCES and TRIGGER from
-- `anon` and `authenticated` on every table in `public`. No policy is touched
-- and no SELECT/INSERT/UPDATE/DELETE grant changes, so nothing the app does
-- can break — see §3, which proves that rather than asserting it.
--
-- This is bugv2.md SQL-05.
--
-- ── ⚠️ WHAT WAS ACTUALLY REACHABLE, MEASURED RATHER THAN REASONED ──────────
-- Postgres grants the full ACL to `anon` and `authenticated` on every new
-- table unless something takes it away. 99 did a sweeping REVOKE; every table
-- created after it did not get one, and each patch had to remember. Several
-- did. Eighteen did not.
--
-- Probed live on 2026-09-06 by setting the role and issuing a real TRUNCATE
-- inside a rolled-back transaction:
--
--   as `anon` — the key COMPILED INTO THE SHIPPED APK:
--     wall_post_responses, prayer_log, in_app_notifications,
--     nazim_nudges, book_requests            → TRUNCATE ALLOWED
--
--   as `authenticated` — any member with a login:
--     all of the above, plus zakat_transactions, expense_splits,
--     month_closes, aanat_collection, expense_categories, finance_members,
--     finance_muawineen, fund_collection, markaz_submissions,
--     opening_balances, special_causes, special_cause_collections,
--     zaati_aanat_collection → TRUNCATE ALLOWED
--
-- Every SELECT in the same probe was correctly denied or returned zero rows.
-- RLS is working perfectly and is entirely beside the point:
--
--   ⚠️ TRUNCATE IS NOT A DML STATEMENT AND ROW-LEVEL SECURITY NEVER RUNS FOR
--   IT. There are no rows to filter — the whole table goes. A policy cannot
--   refuse it, cannot narrow it, and cannot log it. The table privilege is the
--   only thing standing in the way, and on these tables there was nothing.
--
-- So the organisation's entire financial history could be erased by any member
-- with an account, and five tables by anybody who extracted the anon key from
-- the APK — which is a five-minute job and is why that key is called public.
--
-- ── WHY THIS IS THE WHOLE FIX, AND WHY IT IS SAFE ──────────────────────────
-- PostgREST only ever issues SELECT, INSERT, UPDATE and DELETE. It has no
-- syntax for TRUNCATE, none for REFERENCES, none for TRIGGER. So these three
-- privileges are never used by any client, and removing them cannot change
-- what the app can do — while DML stays exactly as it was, still filtered by
-- the policies that were already doing their job.
--
-- REFERENCES and TRIGGER go too. Neither is exploitable the way TRUNCATE is,
-- but both let a client role attach something to a table it does not own, and
-- neither has any legitimate use from a phone.
--
-- ⚠️ NOT NARROWING DML HERE, DELIBERATELY. Several of these tables grant
-- `anon` INSERT or DELETE, which looks alarming and is inert: every policy on
-- them resolves through `auth.uid()` or through `is_nazim()` /
-- `is_library_roofka()`, which do the same internally. Tightening those is a
-- separate change with real breakage risk, and it would fix nothing that is
-- currently reachable. This patch closes the hole that is actually open.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 A SNAPSHOT, SO §3 CAN PROVE NOTHING ELSE MOVED
--
-- ⚠️ THE REAL RISK IN THIS PATCH IS OVER-REVOKING. A blanket `REVOKE ALL`
-- would also close the hole and would silently break every screen in the app.
-- This records what the two client roles can do BEFORE the change, so §3 can
-- compare rather than trust the wording of §2.
-- ═══════════════════════════════════════════════════════════════════════════

DROP TABLE IF EXISTS _acl_before;
CREATE TEMP TABLE _acl_before AS
SELECT c.relname::text AS tbl, r.rolname::text AS role, p.priv,
       has_table_privilege(r.rolname, c.oid, p.priv) AS held
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
CROSS JOIN (SELECT unnest(ARRAY['anon','authenticated']) AS rolname) r
CROSS JOIN (SELECT unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE']) AS priv) p
WHERE c.relkind = 'r';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE REVOKE
--
-- Generated over every table rather than a hand-written list: a list is a
-- thing to forget to add to, which is exactly how eighteen tables ended up
-- here in the first place.
-- ═══════════════════════════════════════════════════════════════════════════

DO $revoke$
DECLARE
  r      RECORD;
  v_hits INT := 0;
BEGIN
  FOR r IN
    SELECT c.oid, c.relname
      FROM pg_class c
      JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
     WHERE c.relkind = 'r'
  LOOP
    IF has_table_privilege('anon', r.oid, 'TRUNCATE')
       OR has_table_privilege('authenticated', r.oid, 'TRUNCATE')
       OR has_table_privilege('anon', r.oid, 'REFERENCES')
       OR has_table_privilege('authenticated', r.oid, 'REFERENCES')
       OR has_table_privilege('anon', r.oid, 'TRIGGER')
       OR has_table_privilege('authenticated', r.oid, 'TRIGGER')
    THEN
      v_hits := v_hits + 1;
    END IF;

    EXECUTE format(
      'REVOKE TRUNCATE, REFERENCES, TRIGGER ON public.%I FROM anon, authenticated',
      r.relname);
  END LOOP;

  RAISE NOTICE 'OK   §2 swept % table(s); % held at least one of the three',
               (SELECT COUNT(*) FROM pg_class c
                  JOIN pg_namespace n ON n.oid=c.relnamespace AND n.nspname='public'
                 WHERE c.relkind='r'),
               v_hits;
END
$revoke$;

-- ⚠️ AND FOR TABLES CREATED AFTER TODAY. The default ACL is what put the app
-- here; without this, patch 145 adds a table and the hole is back.
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLES FROM anon, authenticated;

-- ── ⚠️ AND IT DOES NOT COVER EVERYTHING. READ THIS BEFORE TRUSTING IT ──────
-- Default privileges are recorded PER CREATING ROLE, and this only binds
-- `postgres` — the role that owns every patch applied through the SQL editor
-- or a direct connection, which is how this project has always worked.
--
-- The Supabase dashboard's table editor creates tables as `supabase_admin`,
-- whose defaults still read `anon=arwdDxtm` — the D is TRUNCATE. Narrowing
-- those was attempted on 2026-09-06 and refused:
--
--     permission denied to change default privileges (42501)
--
-- `postgres` is not a member of `supabase_admin` on a hosted project and
-- cannot be made one, so this cannot be fixed from SQL at all.
--
-- WHAT THAT MEANS IN PRACTICE: a table created by running SQL is safe from
-- now on. A table created by clicking "New table" in the dashboard is NOT,
-- and will silently arrive with anon TRUNCATE exactly as these eighteen did.
-- §4 is the check to run if anyone ever does that.


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§2 no client role can truncate anything in public' AS check,
       COUNT(*) AS still_open,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
WHERE c.relkind = 'r'
  AND (has_table_privilege('anon', c.oid, 'TRUNCATE')
    OR has_table_privilege('authenticated', c.oid, 'TRUNCATE'));

SELECT '§2 REFERENCES and TRIGGER are gone too' AS check,
       COUNT(*) AS still_open,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
WHERE c.relkind = 'r'
  AND (has_table_privilege('anon', c.oid, 'REFERENCES')
    OR has_table_privilege('authenticated', c.oid, 'REFERENCES')
    OR has_table_privilege('anon', c.oid, 'TRIGGER')
    OR has_table_privilege('authenticated', c.oid, 'TRIGGER'));

-- ⚠️ THE CHECK THAT MATTERS MORE THAN THE TWO ABOVE. Closing the hole is easy;
-- closing it without taking a working app down with it is the actual job. Any
-- row here is a permission the app had before this patch and does not have
-- now, which would present as a screen that silently returns nothing.
SELECT '§3 not one SELECT/INSERT/UPDATE/DELETE grant changed' AS check,
       COUNT(*) AS lost,
       string_agg(DISTINCT b.tbl || '.' || b.role || ':' || b.priv, ', ') AS what,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — the app lost a privilege it was using' END AS status
FROM _acl_before b
JOIN pg_class c ON c.relname = b.tbl
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
WHERE b.held
  AND NOT has_table_privilege(b.role, c.oid, b.priv);

-- And the reverse: nothing was quietly ADDED either.
SELECT '§3 and none was added' AS check,
       COUNT(*) AS gained,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM _acl_before b
JOIN pg_class c ON c.relname = b.tbl
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
WHERE NOT b.held
  AND has_table_privilege(b.role, c.oid, b.priv);

DROP TABLE IF EXISTS _acl_before;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 THE CHECK TO RE-RUN
--
-- Safe to run on its own at any time, and worth running after anybody creates
-- a table from the Supabase dashboard — see the note in §2 about
-- `supabase_admin`. Any row it returns is a table a member (or, worse, anyone
-- holding the anon key from the APK) can empty in one statement.
--
-- Re-running this whole patch is the fix; it is idempotent.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§4 tables a client role could still truncate' AS check,
       COALESCE(string_agg(c.relname, ', ' ORDER BY c.relname), '(none)') AS tables,
       CASE WHEN COUNT(*) = 0 THEN 'OK — nothing open'
            ELSE 'FAIL — re-run this patch' END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'public'
WHERE c.relkind = 'r'
  AND (has_table_privilege('anon', c.oid, 'TRUNCATE')
    OR has_table_privilege('authenticated', c.oid, 'TRUNCATE'));
