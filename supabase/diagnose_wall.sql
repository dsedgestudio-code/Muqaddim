-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — WALL DIAGNOSTIC (not a patch — nothing here changes anything)
--
-- The member wall fails with "That did not load". Two guesses at the cause have
-- both been wrong, so this stops guessing and asks the database directly.
--
-- ── HOW TO USE ────────────────────────────────────────────────────────────
--   1. Run §0 alone first. It is one line and it is the single most likely
--      fix — if the wall works afterwards, stop, and tell me.
--   2. If it still fails, get the member's UUID from §1, paste it into §2 and
--      §3, and run those. Send me whatever comes back, error text included.
--
-- Run the SECTIONS SEPARATELY, not the whole file at once: §2 changes the role
-- for the rest of its transaction, and an error in one section would otherwise
-- hide the results of the others.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §0. THE CHEAP ONE — RUN THIS BY ITSELF FIRST ───────────────────────────
--
-- PostgREST caches the schema. 99u, 99v and 99w each added columns, views and
-- constraints; if the cache did not pick them up, every request naming the new
-- shape fails with a generic error that looks exactly like this one. Supabase
-- usually reloads on DDL, but it can miss.
--
-- Harmless, instant, and reversible by doing nothing.

NOTIFY pgrst, 'reload schema';


-- ── §1. Who is the member? ─────────────────────────────────────────────────
-- Copy the `id` of the account that sees the broken wall.

SELECT id, full_name, role, circle_id, pocket_id, is_active
FROM profiles
WHERE role = 'member'
ORDER BY created_at DESC;


-- ── §2. Read the wall AS that member ───────────────────────────────────────
--
-- This is the actual test. `request.jwt.claims` is what `auth.uid()` reads, so
-- setting it reproduces the member's RLS exactly — the same rows, the same
-- policies, the same failure.
--
-- ⚠️ REPLACE THE UUID on the line marked below, then run this block alone.
--    If it RAISES, the problem is in the database and the message names it.
--    If it RETURNS ROWS, the database is fine and the fault is in PostgREST or
--    the client — which narrows it to the embed.

BEGIN;
  SET LOCAL ROLE authenticated;
  SET LOCAL "request.jwt.claims" =
    '{"sub":"00000000-0000-0000-0000-000000000000","role":"authenticated"}';
    --        ^^^ REPLACE with the member id from §1

  -- a) The bare table. If this fails, it is RLS on wall_posts.
  SELECT id, wall_type, circle_id, posted_by, asks_rsvp, program_id
  FROM wall_posts
  WHERE wall_type = 'circle';

  -- b) The join the app's embed performs. If (a) works and this returns NULL
  --    author names, that is expected and harmless — `profiles_select_own`
  --    limits a member to their OWN row, so the In-Charge's name is filtered
  --    out and the card falls back to "Unknown". It is not the error.
  SELECT w.id, w.content, p.full_name AS author
  FROM wall_posts w
  LEFT JOIN profiles p ON p.id = w.posted_by
  WHERE w.wall_type = 'circle';

  -- c) The RSVP reads the wall issues alongside the posts. These touch three
  --    tables through two policies, so if anything recurses it shows here.
  SELECT * FROM wall_rsvp_counts;
  SELECT post_id, response FROM wall_post_responses;
ROLLBACK;


-- ── §3. What the policies actually say right now ───────────────────────────
-- Read rather than assumed. If a policy is missing or its expression is not
-- what the patch file says, this is where it shows.

SELECT polname AS policy,
       CASE polcmd WHEN 'r' THEN 'SELECT' WHEN 'a' THEN 'INSERT'
                   WHEN 'w' THEN 'UPDATE' WHEN 'd' THEN 'DELETE'
                   ELSE 'ALL' END AS command,
       pg_get_expr(polqual, polrelid)      AS using_expr,
       pg_get_expr(polwithcheck, polrelid) AS with_check_expr
FROM pg_policy
WHERE polrelid IN ('wall_posts'::regclass, 'wall_post_responses'::regclass)
ORDER BY polrelid::regclass::text, polname;


-- ── §4. Did every column the app selects actually land? ────────────────────
-- A missing column here means one of 99u/99v did not apply cleanly, and the
-- client's `select('*')` would still work while `asks_rsvp` read as false.

SELECT 'wall_posts columns' AS check,
       string_agg(column_name, ', ' ORDER BY column_name) AS present
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'wall_posts';

-- The two views the wall depends on. `to_regclass` returns NULL rather than
-- raising, so a missing view is reported instead of aborting the query.
SELECT 'wall_rsvp_counts' AS view,
       CASE WHEN to_regclass('public.wall_rsvp_counts') IS NULL
            THEN 'MISSING — 99u did not apply' ELSE 'present' END AS status
UNION ALL
SELECT 'program_rsvps',
       CASE WHEN to_regclass('public.program_rsvps') IS NULL
            THEN 'MISSING — 99v did not apply' ELSE 'present' END;
