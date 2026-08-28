-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99y · MEMBERS CAN SEE THE PEOPLE THEY SIT WITH
--
-- Two live bugs, both reported from the running app.
--
-- ── 1. EVERY WALL POST SAID "Unknown" ─────────────────────────────────────
-- A member's only SELECT policy on `profiles` is `profiles_select_own`
-- (`auth.uid() = id`) — their OWN row and nothing else. So when the wall
-- embeds the author, RLS filters the In-Charge's row out, PostgREST returns a
-- null embed rather than an error, and `WallPost.fromJson` falls back to
-- 'Unknown'. It degrades instead of failing, which is why it survived this
-- long: nothing broke, the app just quietly stopped knowing anybody's name.
--
-- The same gap silently emptied the circle leaderboard, every member list a
-- member can reach, and the RSVP names on an announcement.
--
-- ⚠️ WHY THIS IS A NARROW POLICY AND NOT A WIDE ONE. `GRANT SELECT ON profiles`
-- is table-wide, so a row-level policy exposes EVERY column of the rows it
-- admits. That is acceptable here and worth stating rather than assuming:
-- `profiles` holds name, phone, role, the In-Charge flags, department, scope
-- ids and timestamps. No secret lives on this table — Necki points are on
-- `member_engagement`, which keeps its own `eng_select_policy` and is NOT
-- touched by this file (CLAUDE.md rule 21 still holds by construction).
--
-- Scoped to people who share your circle or your pocket: exactly the set whose
-- names already appear on your walls, your rosters and your leaderboard.
--
-- ── 2. PROFILE PICTURES WOULD NOT UPLOAD ──────────────────────────────────
-- §2 re-asserts the column grant. It is the hazard 99s §3a documents at length:
-- `profiles` is granted UPDATE COLUMN BY COLUMN, and a column-list GRANT
-- REPLACES the previous list rather than adding to it. 01_hardening, 99 (twice)
-- and 99g all issue `GRANT UPDATE (full_name, phone)`, so replaying any of them
-- silently drops `avatar_url` and every avatar save starts failing.
--
-- Re-issuing it is free if it is already right. §4 also reports whether the two
-- storage buckets exist, because a missing bucket produces the identical
-- symptom and SQL cannot always create one on a hosted project.
--
-- Run AFTER 99x_wall_replies.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §4.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. See the people in your own circle and pocket ───────────────────────
--
-- Additive: RLS policies are OR'd, so this widens what a member may read and
-- takes nothing from the Nazim or the In-Charges, whose own policies stand.
--
-- ⚠️ THE `IS NOT NULL` GUARDS ARE LOAD-BEARING. `NULL = NULL` is NULL, not
-- true — but without the guard an unplaced member (circle_id NULL) would be
-- compared against every other unplaced member's NULL, and while three-valued
-- logic makes that fail closed today, the guard says what is meant instead of
-- relying on it.

DROP POLICY IF EXISTS "profiles_select_peers" ON profiles;
CREATE POLICY "profiles_select_peers" ON profiles FOR SELECT
  USING (
    (my_circle_id() IS NOT NULL AND circle_id = my_circle_id())
    OR
    (my_pocket_id() IS NOT NULL AND pocket_id = my_pocket_id())
  );


-- ── §2. The avatar column grant, re-asserted ───────────────────────────────
-- See the header. Free if already correct; the whole fix if it was replayed
-- away.

GRANT UPDATE (full_name, phone, avatar_url) ON profiles TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'peer visibility policy' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK'
            ELSE 'FAIL — wall posts will still say Unknown' END AS status
FROM pg_policy
WHERE polrelid = 'profiles'::regclass AND polname = 'profiles_select_peers';

-- It must stay NARROW. A policy that admits everyone would hand every member
-- the whole organisation's directory.
SELECT 'peer policy is scoped' AS check,
       CASE WHEN pg_get_expr(polqual, polrelid) LIKE '%my_circle_id%'
             AND pg_get_expr(polqual, polrelid) LIKE '%my_pocket_id%'
            THEN 'OK' ELSE 'FAIL — too wide' END AS status
FROM pg_policy
WHERE polrelid = 'profiles'::regclass AND polname = 'profiles_select_peers';

-- THE AVATAR ONE. Three columns, and `avatar_url` must be among them.
SELECT 'profiles update grant' AS check,
       COALESCE(string_agg(column_name, ', ' ORDER BY column_name), '(none)')
         AS columns,
       CASE WHEN COUNT(*) FILTER (WHERE column_name = 'avatar_url') = 1
            THEN 'OK'
            ELSE 'FAIL — profile pictures cannot be saved' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public' AND table_name = 'profiles'
  AND grantee = 'authenticated' AND privilege_type = 'UPDATE';

-- ...and nothing privileged may have crept in. `circle_id` here would let any
-- member PATCH themselves into any circle.
SELECT 'update grant is still narrow' AS check,
       CASE WHEN COUNT(*) = 3 THEN 'OK'
            ELSE 'FAIL — a privileged column is client-writable' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public' AND table_name = 'profiles'
  AND grantee = 'authenticated' AND privilege_type = 'UPDATE';

-- ⚠️ THE LIKELIEST CAUSE OF THE UPLOAD FAILURE, and one SQL cannot always fix:
-- creating a bucket needs the storage owner role, so 99s and 99t both fall back
-- to a WARNING. If either says MISSING, create it BY HAND in the Supabase
-- dashboard → Storage → New bucket, with the exact name below and Public
-- ticked, then re-run 99s (avatars) or 99t (wall-images) for the policies.
SELECT 'avatars bucket' AS check,
       CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'avatars')
            THEN 'OK'
            ELSE 'MISSING — create it by hand, Public = true' END AS status
UNION ALL
SELECT 'wall-images bucket',
       CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'wall-images')
            THEN 'OK'
            ELSE 'MISSING — create it by hand, Public = true' END;

-- Both buckets must be PUBLIC. A private bucket accepts the upload and then
-- serves a 400 for the URL, so the photo saves and never appears — which reads
-- as a broken image rather than a broken setting.
SELECT 'buckets are public' AS check,
       COALESCE(string_agg(id || '=' || public::text, ', '), '(none)') AS state,
       CASE WHEN COUNT(*) FILTER (WHERE public) = COUNT(*) AND COUNT(*) > 0
            THEN 'OK' ELSE 'FAIL — images will not load' END AS status
FROM storage.buckets WHERE id IN ('avatars', 'wall-images');

SELECT 'avatar storage policies' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL — re-run 99s' END AS status
FROM pg_policy
WHERE polname IN
  ('avatars_read', 'avatars_write', 'avatars_update', 'avatars_delete');
