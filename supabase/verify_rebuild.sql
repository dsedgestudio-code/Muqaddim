-- ═══════════════════════════════════════════════════════════════════════════
-- verify_rebuild.sql — did DATABASE.sql actually rebuild the database?
--
-- Run this on a FRESH project immediately after DATABASE.sql. Every row should
-- read OK. Read-only: it inspects and counts, it changes nothing.
--
-- ⚠️ WHY COUNTS AND NOT "IT RAN WITHOUT ERROR". `DATABASE.sql` runs inside a
-- transaction, so a failure rolls the whole thing back and is loud. What is
-- NOT loud is a section that was silently empty — a policy block that created
-- nothing, a grant loop that emitted nothing. Counting is what catches that.
--
-- The expected numbers below are the live database as of 2026-09-05. If you
-- have added tables since, update them — a stale expectation that always fails
-- is worse than no check, because people learn to ignore it.
-- ═══════════════════════════════════════════════════════════════════════════

WITH expected(what, n) AS (VALUES
  ('tables',            50),
  ('views',             18),
  ('functions (ours)', 100),
  ('triggers (public)',  37),
  ('policies (public)', 148),
  ('policies (storage)', 18),
  ('storage buckets',     5),
  ('cron jobs',           3)
),
actual(what, n) AS (
  SELECT 'tables', COUNT(*)::int FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'public' AND c.relkind = 'r'
  UNION ALL
  SELECT 'views', COUNT(*)::int FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'public' AND c.relkind = 'v'
  UNION ALL
  -- Extension-owned functions excluded, the same way DATABASE.sql excludes
  -- them: pg_trgm lives in `public` and its 31 C functions are not ours.
  SELECT 'functions (ours)', COUNT(*)::int FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.prokind IN ('f','p')
     AND NOT EXISTS (SELECT 1 FROM pg_depend d
                      WHERE d.objid = p.oid AND d.deptype = 'e')
  UNION ALL
  SELECT 'triggers (public)', COUNT(*)::int FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE NOT t.tgisinternal AND n.nspname = 'public'
  UNION ALL
  SELECT 'policies (public)', COUNT(*)::int FROM pg_policies WHERE schemaname = 'public'
  UNION ALL
  SELECT 'policies (storage)', COUNT(*)::int FROM pg_policies WHERE schemaname = 'storage'
  UNION ALL
  SELECT 'storage buckets', COUNT(*)::int FROM storage.buckets
  UNION ALL
  SELECT 'cron jobs', COUNT(*)::int FROM cron.job
)
SELECT e.what,
       e.n AS expected,
       a.n AS found,
       CASE WHEN a.n = e.n THEN 'OK'
            WHEN a.n > e.n THEN 'INFO — more than expected; schema has grown?'
            ELSE 'FAIL — something did not rebuild' END AS status
  FROM expected e JOIN actual a USING (what)
 ORDER BY e.what;


-- ── The one trigger that lives outside `public` ────────────────────────────
-- ⚠️ ITS ABSENCE IS SILENT AND TOTAL. Without `on_auth_user_created`, a fresh
-- database accepts a sign-up and never creates the profile row behind it, so
-- every new account is stranded with no profile and no role — and nothing
-- reports an error. It is emitted in DATABASE.sql §7 as a special case
-- precisely because a `public`-scoped sweep misses it.
SELECT 'auth.users profile hook' AS check,
       COUNT(*)::int AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK'
            ELSE 'FAIL — sign-up will create no profile' END AS status
  FROM pg_trigger t
  JOIN pg_class c ON c.oid = t.tgrelid
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE NOT t.tgisinternal AND n.nspname = 'auth'
   AND c.relname = 'users' AND t.tgname = 'on_auth_user_created';


-- ── RLS enabled with no policy is DENY-ALL, not open ──────────────────────
-- Two tables are deliberately in that state: `app_settings` (definer-only
-- reads; it holds the service-role key) and `weekly_challenges` (built, never
-- wired — bugv2.md SQL-10). Anything ELSE listed here is a table nobody can
-- read, and the feature behind it is silently dead.
SELECT 'RLS on, zero policies' AS check,
       string_agg(c.relname, ', ' ORDER BY c.relname) AS tables,
       CASE WHEN COUNT(*) <= 2 THEN 'OK — the two known deliberate ones'
            ELSE 'REVIEW — a table nobody can read' END AS status
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
   AND NOT EXISTS (SELECT 1 FROM pg_policies p
                    WHERE p.schemaname = 'public' AND p.tablename = c.relname);


-- ── The library bucket's name ─────────────────────────────────────────────
-- Postgres compares bucket ids case-sensitively. The live project's bucket is
-- `Library-books` while every policy and the Dart client say `library-books`,
-- so cover and PDF upload 404 (bugv2.md SQL-01). On a rebuild you get to
-- choose — this check tells you which you chose.
SELECT 'library bucket matches its policies' AS check,
       COALESCE((SELECT id FROM storage.buckets WHERE lower(id) = 'library-books'),
                '(missing)') AS bucket_id,
       CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'library-books')
            THEN 'OK — matches the policies'
            WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE lower(id) = 'library-books')
            THEN 'MISMATCH — uploads will 404; rename it to library-books'
            ELSE 'MISSING — create it' END AS status;


-- ── Push is configured, or deliberately not ───────────────────────────────
-- Absent is a legitimate state: the trigger no-ops and the app works. This
-- says which state you are in rather than judging it.
SELECT 'push settings' AS check,
       COUNT(*)::int AS rows_found,
       CASE WHEN COUNT(*) = 2 THEN 'OK — push is live'
            ELSE 'INFO — not configured; the trigger is a quiet no-op' END AS status
  FROM app_settings WHERE key IN ('push_function_url', 'push_function_key');
