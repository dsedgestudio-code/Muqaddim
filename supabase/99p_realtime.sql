-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — REALTIME PUBLICATION
--
-- Run AFTER 99o_org_settings.sql. IDEMPOTENT — safe to replay.
--
-- ⚠️ BUILD_16 §6 asks for realtime wall posts and announcements, and NOTHING
-- was subscribed: `in_app_notifications` (added by 99h §1) was the only table
-- in the `supabase_realtime` publication, and the app made zero `.stream()` or
-- channel subscriptions of any kind. A new wall post appeared only after a
-- manual pull-to-refresh.
--
-- A table must be in the publication before Postgres will emit its changes.
-- Membership alone does NOT bypass RLS: Supabase Realtime applies the same
-- SELECT policies to the change feed, so a member still only receives posts on
-- a wall they could already read. Nothing here widens access.
--
-- REPLICA IDENTITY stays DEFAULT (primary key only). The app treats every
-- change as "something moved, re-read the query" rather than applying payloads
-- directly, so old-row values are never needed — and FULL replica identity
-- would put whole rows, including a deleted post's content, into the WAL.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── §1. Add the two tables ─────────────────────────────────────────────────

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname = 'supabase_realtime'
       AND schemaname = 'public'
       AND tablename = 'wall_posts'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE wall_posts;
    RAISE NOTICE 'wall_posts added to supabase_realtime';
  ELSE
    RAISE NOTICE 'wall_posts already published — nothing to do';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname = 'supabase_realtime'
       AND schemaname = 'public'
       AND tablename = 'announcements'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE announcements;
    RAISE NOTICE 'announcements added to supabase_realtime';
  ELSE
    RAISE NOTICE 'announcements already published — nothing to do';
  END IF;
END $$;

-- ── §2. Verification ───────────────────────────────────────────────────────
-- Every status column must read OK.

SELECT 'realtime tables' AS check,
       string_agg(tablename, ', ' ORDER BY tablename) AS published,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_publication_tables
WHERE pubname = 'supabase_realtime'
  AND schemaname = 'public'
  AND tablename IN ('in_app_notifications', 'wall_posts', 'announcements');

-- Realtime respects RLS, so both tables must still HAVE policies. A published
-- table with RLS off would broadcast every row to every subscriber.
SELECT 'rls still on' AS check, c.relname AS table,
       CASE WHEN c.relrowsecurity THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_class c
WHERE c.relname IN ('wall_posts', 'announcements');
