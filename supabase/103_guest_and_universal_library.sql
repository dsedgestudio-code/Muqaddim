-- ═══════════════════════════════════════════════════════════════════════════
-- 103 — THE GUEST ACCOUNT, AND THE LIBRARY EVERYONE CAN SEE
--
-- Run AFTER 102. IDEMPOTENT. No row data is rewritten.
--
-- See BUILD_17_GUEST_AND_UNIVERSAL_LIBRARY.md for the whole design.
--
-- ⚠️ READ EVERY `status` COLUMN IN §5. Two patches in this project have sat
--    reporting FAIL for weeks because the output was not read. §5.4 is the one
--    that matters most: it fails if an ordinary member can write to `books`.
--
-- WHAT THIS DOES
--
--   §1  `role` gains a fourth value, 'guest'.
--   §2  become_guest() / guest_become_member() — role is a GUARDED column, so
--       neither direction can be a client UPDATE.
--   §3  The catalogue opens to everyone signed in. This is the whole feature.
--   §4  `anon` loses a grant that never returned a row anyway.
--   §5  Verification.
--
-- WHAT THIS DOES NOT DO
--
--   No downloads table, no trigram search, no requests. Those are phases 2
--   and 3. This patch is the unlock and nothing else.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  A FOURTH KIND OF PERSON
--
-- A guest joined the app and does not want a circle. That is a legitimate,
-- permanent state — not a member who has failed to finish something.
--
-- This CHECK has been widened once before: `99_final_patch` §11.1 took it from
-- ('nazim','roofka') to ('nazim','roofka','member'). Same move, same shape.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_role_check
  CHECK (role IN ('nazim', 'roofka', 'member', 'guest'));


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  BECOMING A GUEST, AND LEAVING
--
-- ⚠️ WHY THESE ARE FUNCTIONS AND NOT AN UPDATE.
--
-- `role` is one of the nine columns `guard_profile_privileges()` refuses to
-- let a client change, and `99` §3 grants clients UPDATE on only
-- (full_name, phone, avatar_url) anyway. Both are correct and neither should
-- be relaxed: a writable `role` column is an admin account in one PATCH
-- request, which is the exact hole that trigger exists to close.
--
-- So the transition happens where the client cannot reach, with the
-- authorisation checked inside — the same shape as approve_join_request (99w).
--
-- ⚠️ SECURITY DEFINER does NOT exempt these from the trigger. The
--    `muqaddim.privileged_op` setting must be turned on and back off, or the
--    UPDATE raises P0001. 99w failed exactly this way.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION become_guest()
RETURNS VOID AS $$
DECLARE
  me profiles;
BEGIN
  SELECT * INTO me FROM profiles WHERE id = auth.uid();

  IF me.id IS NULL THEN
    RAISE EXCEPTION 'No profile for the calling user.';
  END IF;

  -- Anyone carrying responsibility is refused. Not defensive coding: without
  -- it, a Circle In-Charge could quietly demote themselves to a guest and take
  -- their circle's only In-Charge with them, and `assign_role()` — the one
  -- place role changes are supposed to be reasoned about — would never hear
  -- about it.
  IF me.role = 'nazim'
     OR me.is_circle_incharge OR me.is_bazm_incharge OR me.is_pocket_incharge
     OR me.department IS DISTINCT FROM 'general' THEN
    RAISE EXCEPTION
      'Someone holding a responsibility cannot become a guest. Hand the role over first.';
  END IF;

  -- A placed member is refused too. Leaving a circle is a real decision with a
  -- roster and an attendance history attached to it; it is not this function's
  -- job and should not be a side effect of tapping something in onboarding.
  IF me.circle_id IS NOT NULL OR me.pocket_id IS NOT NULL THEN
    RAISE EXCEPTION
      'You are already placed in a circle or pocket. This is only for people who have not joined one.';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET role = 'guest' WHERE id = me.id;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION become_guest() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION become_guest() TO authenticated;


-- The way back. A guest may join a circle at any time and is never asked to.
--
-- This only returns them to the ordinary unplaced state; it does NOT place
-- them. Placement still happens the way it does for everyone else — they file
-- a join request and a Circle In-Charge approves it, through
-- `approve_join_request()`. One placement path for the whole app.
CREATE OR REPLACE FUNCTION guest_become_member()
RETURNS VOID AS $$
DECLARE
  me profiles;
BEGIN
  SELECT * INTO me FROM profiles WHERE id = auth.uid();

  IF me.id IS NULL THEN
    RAISE EXCEPTION 'No profile for the calling user.';
  END IF;

  IF me.role <> 'guest' THEN
    RAISE EXCEPTION 'Only a guest account can do this.';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET role = 'member' WHERE id = me.id;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION guest_become_member() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION guest_become_member() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE CATALOGUE OPENS
--
-- ⚠️ THIS IS THE WHOLE FEATURE, AND IT IS ONE POLICY.
--
-- `books_access` was `FOR ALL USING (is_library_roofka() OR is_nazim())` — the
-- only policy on the table. Every member, on every screen, read zero books.
-- `books_availability` is `security_invoker`, so it inherited that and returned
-- nothing despite being granted to `anon, authenticated`: a grant promising
-- rows the policy would never return.
--
-- ⚠️ SPLITTING A `FOR ALL` POLICY IS WHERE THIS PATCH CAN GO WRONG.
--    Dropping it removes INSERT, UPDATE and DELETE protection at the same
--    time as SELECT. All three have to be written back explicitly — a policy
--    replaces the whole expression, it does not inherit what it does not say.
--    §5.4 fails if any of them is missed.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "books_access"      ON books;
DROP POLICY IF EXISTS "books_select_all"  ON books;
DROP POLICY IF EXISTS "books_insert_lib"  ON books;
DROP POLICY IF EXISTS "books_update_lib"  ON books;
DROP POLICY IF EXISTS "books_delete_lib"  ON books;

-- ── Read: everyone signed in ───────────────────────────────────────────────
-- Guests and people still on the waiting screen included. That is the point:
-- a book is not a privilege of membership, and the library is the first thing
-- this app can do FOR someone before it asks anything OF them.
--
-- Signed OUT is still nothing. `auth.uid() IS NOT NULL` keeps `anon` out, so
-- the catalogue is not a public website.
CREATE POLICY "books_select_all" ON books FOR SELECT
  USING (auth.uid() IS NOT NULL);

-- ── Write: unchanged, and stated three times because it must be ────────────
CREATE POLICY "books_insert_lib" ON books FOR INSERT
  WITH CHECK (is_library_roofka() OR is_nazim());

CREATE POLICY "books_update_lib" ON books FOR UPDATE
  USING       (is_library_roofka() OR is_nazim())
  WITH CHECK  (is_library_roofka() OR is_nazim());

CREATE POLICY "books_delete_lib" ON books FOR DELETE
  USING (is_library_roofka() OR is_nazim());


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  ANON LOSES A GRANT IT COULD NEVER USE
--
-- `books_availability` was granted to `anon`, which read as "the catalogue is
-- public". It never was: the view is `security_invoker`, so an anonymous
-- caller got zero rows. Revoking it makes the grant tell the truth.
--
-- Storage is deliberately NOT touched. `library_books_read` is already
-- `USING (bucket_id = 'library-books')` with no role test, so the files have
-- always been world-readable — only the catalogue that points at them was shut.
-- ═══════════════════════════════════════════════════════════════════════════

REVOKE SELECT ON books_availability FROM anon;
GRANT  SELECT ON books_availability TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- 5.1  The fourth role exists.
SELECT '5.1 role accepts guest' AS check,
       pg_get_constraintdef(oid) AS definition,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%guest%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_constraint
WHERE conrelid = 'profiles'::regclass AND conname = 'profiles_role_check';

-- 5.2  Both transitions exist and are SECURITY DEFINER.
SELECT '5.2 role transition functions' AS check,
       proname, prosecdef AS security_definer,
       CASE WHEN prosecdef THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('become_guest', 'guest_become_member');

-- 5.3  The catalogue is readable by everyone signed in.
SELECT '5.3 books has a SELECT policy for all' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'books'::regclass AND polname = 'books_select_all';

-- 5.4  ⚠️ THE ONE THAT MATTERS. Splitting a FOR ALL policy is how a table
--      quietly becomes writable by everyone. All three write policies must be
--      present, and every one of them must still name the In-Charge or Nazim.
--      Expect 3.
SELECT '5.4 books writes are still In-Charge only' AS check,
       COUNT(*) AS write_policies,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'books'::regclass
  AND polname IN ('books_insert_lib', 'books_update_lib', 'books_delete_lib')
  AND pg_get_expr(COALESCE(polqual, polwithcheck), polrelid)
      LIKE '%is_library_roofka%';

-- 5.5  No policy on `books` may still grant a write to anyone else. Expect 0.
SELECT '5.5 no unrestricted write policy remains' AS check,
       COUNT(*) AS bad_policies,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'books'::regclass
  AND polcmd <> 'r'                                   -- anything but SELECT
  AND pg_get_expr(COALESCE(polqual, polwithcheck), polrelid)
      NOT LIKE '%is_library_roofka%';

-- 5.6  Anon can no longer select the catalogue view. Expect 0.
SELECT '5.6 anon cannot read the catalogue' AS check,
       COUNT(*) AS grants_to_anon,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.role_table_grants
WHERE table_schema = 'public' AND table_name = 'books_availability'
  AND grantee = 'anon';

-- 5.7  Nobody has been turned into a guest by this patch. Expect 0 — this
--      patch creates the possibility, it does not move anyone.
SELECT '5.7 no existing profile was changed' AS check,
       COUNT(*) FILTER (WHERE role = 'guest') AS guests,
       CASE WHEN COUNT(*) FILTER (WHERE role = 'guest') = 0
            THEN 'OK' ELSE 'CHECK — someone is already a guest' END AS status
FROM profiles;
