-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99s · PROFILE PICTURES
--
-- `profiles` has carried a name since 00_schema and never a face. Every list
-- of people in this app — the roster, the wall, attendance, the leaderboard,
-- a circle's members — renders an initial in a coloured disc, which is the
-- right FALLBACK and was the only state available.
--
-- ── WHY A PUBLIC BUCKET ───────────────────────────────────────────────────
-- Same reasoning as 99i's `library-books`: an avatar is shown to everyone who
-- can already see the person's name, and a private bucket would mean a signed
-- URL per face per list — a roster of 200 would issue 200 signings to render
-- one screen. Nothing private goes in here.
--
-- ── OWNERSHIP IS BY PATH ──────────────────────────────────────────────────
-- Objects are stored as `<uid>/<random>.jpg`, so the first path segment IS
-- the owner. That is Supabase's own idiom (99i uses it for rudad-reports) and
-- it means the write policy needs no join back into `profiles`.
--
-- The random suffix matters for the same reason it does on book covers: with
-- a predictable name like `<uid>.jpg`, anyone holding a user id could fetch
-- that person's photo directly from a public bucket without ever being
-- allowed to see them in the app.
--
-- ── WHY THE COLUMN IS NOT `NOT NULL` ──────────────────────────────────────
-- Most members will never set one, and that is a normal state, not missing
-- data. NULL means "render the initial", which every list already does.
--
-- Run AFTER 99r_circle_ledger.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §4.
-- ⚠️ §2 CANNOT CREATE THE BUCKET ON A HOSTED PROJECT unless you are the
--    owner role. If §4 says the bucket is MISSING, create `avatars` by hand
--    in Storage (public = true) and re-run. The policies are the part that
--    matters and they apply either way.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. Column ─────────────────────────────────────────────────────────────

ALTER TABLE profiles ADD COLUMN IF NOT EXISTS avatar_url TEXT;

-- org_members are the dormant, non-app members a Circle In-Charge manages.
-- They have no login and cannot upload anything themselves, but an In-Charge
-- can add a photo for them — the roster is the one place their face helps.
ALTER TABLE org_members ADD COLUMN IF NOT EXISTS avatar_url TEXT;


-- ── §2. Bucket ─────────────────────────────────────────────────────────────
-- Guarded rather than assumed: on a hosted project the SQL editor may not own
-- storage.buckets, and a hard failure here would stop the policies below from
-- ever running. §4 reports what actually happened.

DO $avatars$
BEGIN
  INSERT INTO storage.buckets (id, name, public)
  VALUES ('avatars', 'avatars', true)
  ON CONFLICT (id) DO UPDATE SET public = true;
EXCEPTION WHEN insufficient_privilege OR undefined_table THEN
  RAISE WARNING 'Could not create the `avatars` bucket from SQL. Create it by '
                'hand in Storage with public = true, then re-run this file.';
END
$avatars$;


-- ── §3. Storage policies ───────────────────────────────────────────────────
-- Read is open, because the bucket is public and a face is shown wherever the
-- name already is. Write, replace and delete are the OWNER's alone, plus the
-- Nazim — who needs to be able to remove something that should not be there
-- without waiting for the person who uploaded it.

DROP POLICY IF EXISTS "avatars_read"   ON storage.objects;
DROP POLICY IF EXISTS "avatars_write"  ON storage.objects;
DROP POLICY IF EXISTS "avatars_update" ON storage.objects;
DROP POLICY IF EXISTS "avatars_delete" ON storage.objects;

CREATE POLICY "avatars_read" ON storage.objects FOR SELECT
  USING (bucket_id = 'avatars');

CREATE POLICY "avatars_write" ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'avatars'
              AND (storage.foldername(name))[1] = auth.uid()::text);

CREATE POLICY "avatars_update" ON storage.objects FOR UPDATE
  USING (bucket_id = 'avatars'
         AND (storage.foldername(name))[1] = auth.uid()::text);

CREATE POLICY "avatars_delete" ON storage.objects FOR DELETE
  USING (bucket_id = 'avatars'
         AND ((storage.foldername(name))[1] = auth.uid()::text OR is_nazim()));


-- ── §3a. The COLUMN grant — THE PART THAT IS EASY TO MISS ──────────────────
-- ⚠️ `profiles` does NOT have table-wide UPDATE. It is granted COLUMN BY
--    COLUMN: `GRANT UPDATE (full_name, phone) ON profiles TO authenticated`
--    (01_hardening §44, re-issued by 99 §326 and §861, and again by 99g §209).
--
-- That is deliberate hardening — it is what stops a member writing their own
-- `role` or `circle_id` — and it means adding a column does NOT make it
-- writable. Without the grant below, every avatar save fails with a
-- permission error on a column the app can plainly see, which is the most
-- confusing shape this bug could take.
--
-- ⚠️ REPLAY ORDER. 99, 99g and 01 all re-issue the two-column grant, and a
--    GRANT of a column list does not add to the previous one — it is the whole
--    list for that statement. Replaying any of those files silently drops
--    `avatar_url` again. **Re-run this file after any replay of 99 or 99g.**
--    §4 checks for exactly this.
GRANT UPDATE (full_name, phone, avatar_url) ON profiles TO authenticated;

-- org_members has its own scoped update policy for In-Charges; it is granted
-- table-wide UPDATE rather than per column, so the new column needs nothing.


-- ═══════════════════════════════════════════════════════════════════════════
-- §4. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'avatar_url columns' AS check, table_name,
       CASE WHEN is_nullable = 'YES' THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('profiles', 'org_members')
  AND column_name = 'avatar_url';

-- Expect 2 rows above.
SELECT 'both tables have avatar_url' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('profiles', 'org_members')
  AND column_name = 'avatar_url';

-- If this says MISSING, create the bucket by hand (Storage → New bucket →
-- name `avatars`, Public). Everything else in this file still applied.
SELECT 'avatars bucket' AS check,
       CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'avatars')
            THEN 'OK' ELSE 'MISSING — create it by hand, see §2' END AS status;

SELECT 'avatars bucket is public' AS check,
       CASE WHEN COALESCE(
              (SELECT public FROM storage.buckets WHERE id = 'avatars'), false)
            THEN 'OK'
            ELSE 'FAIL — a private bucket needs a signed URL per face' END
         AS status;

SELECT 'four storage policies' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polname IN
  ('avatars_read', 'avatars_write', 'avatars_update', 'avatars_delete');

-- Writes must be scoped to the uploader's own folder. A write policy that
-- does not mention auth.uid() would let any signed-in user overwrite any
-- other member's photo.
SELECT 'write is owner-scoped' AS check, polname,
       CASE WHEN pg_get_expr(polwithcheck, polrelid) LIKE '%auth.uid()%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polname = 'avatars_write';

-- THE ONE THAT BREAKS SILENTLY. `profiles` is granted UPDATE column by
-- column, and 99 / 99g re-issue that grant as `(full_name, phone)` — which
-- REPLACES this one. If this says FAIL, a replay has dropped avatar_url and
-- every profile-picture save is failing with a permission error. Re-run 99s.
SELECT 'avatar_url is updatable' AS check,
       CASE WHEN EXISTS (
              SELECT 1 FROM information_schema.column_privileges
               WHERE table_schema = 'public' AND table_name = 'profiles'
                 AND column_name = 'avatar_url'
                 AND privilege_type = 'UPDATE'
                 AND grantee = 'authenticated')
            THEN 'OK'
            ELSE 'FAIL — re-run 99s; a replay of 99 or 99g dropped the grant'
       END AS status;
