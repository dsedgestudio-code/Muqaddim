-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 109: REALTIME FOR ROSTERS, PROGRAMMES AND ATTENDANCE
-- ═══════════════════════════════════════════════════════════════════════════
--
-- BUILD_18 items 1 and 6: "have to reopen the app every time to add a new
-- member", "for every update, have to reload the app itself".
--
-- The cause was not the writes. It was that this app has a working refresh
-- mechanism — `refreshOnChange` in `lib/core/realtime.dart` — and it was wired
-- for the WALL ONLY, because the wall was the one feature that asked for it in
-- so many words (BUILD_16 §6). Every other list refreshed only when a writer
-- remembered to invalidate it, and the writers call `ref.invalidateSelf()`,
-- which refreshes the notifier that NO SCREEN WATCHES while the screens read
-- sibling providers that are never told.
--
-- So `99p` published `wall_posts` and `announcements` and stopped there. These
-- are the three tables behind the lists people actually change during a
-- meeting.
--
-- ⚠️ REPLICA IDENTITY STAYS DEFAULT, for the reason `99p` gives: FULL would put
-- whole rows into the WAL. The consequence is that a DELETE event carries only
-- the primary key, so Realtime cannot evaluate RLS against the old row and may
-- withhold it. That is fine here and deliberate:
--
--   * `org_members` is never deleted — `deactivate()` is an UPDATE of
--     `is_active`, which publishes normally.
--   * `programs` deletes are a Nazim correcting a mistake, and the screen that
--     did the deleting invalidates locally anyway.
--   * `attendance_records` deletes happen inside `saveProgramAttendance`,
--     which already invalidates its own marks provider on the device that did
--     it. Another device unticking is not a case this app has.
--
-- Realtime applies RLS to the change feed, so a subscriber is told only about
-- rows it could already SELECT. Publishing these widens nothing.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── §1. Publish ────────────────────────────────────────────────────────────

-- Written out one statement per table, rather than as a loop over an array,
-- because `test/realtime_publication_test.dart` greps these files for
-- `ADD TABLE` to prove that every table named in a `refreshOnChange` call is
-- actually published. A subscription to an unpublished table is the worst kind
-- of bug this app has: nothing errors, no test fails, the screen simply never
-- updates — which is precisely how items 1 and 6 got shipped.

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.org_members;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'org_members already published — nothing to do';
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.programs;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'programs already published — nothing to do';
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.attendance_records;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'attendance_records already published — nothing to do';
END $$;

-- ── §2. Verification ───────────────────────────────────────────────────────
-- Every status column must read OK.

SELECT 'realtime tables' AS check,
       string_agg(tablename, ', ' ORDER BY tablename) AS published,
       CASE WHEN COUNT(*) FILTER (
              WHERE tablename IN ('wall_posts', 'announcements',
                                  'wall_post_responses', 'in_app_notifications',
                                  'org_members', 'programs', 'attendance_records')
            ) = 7
            THEN 'OK' ELSE 'FAIL — see published column' END AS status
FROM pg_publication_tables
WHERE pubname = 'supabase_realtime'
  AND schemaname = 'public';
