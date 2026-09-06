-- ═══════════════════════════════════════════════════════════════════════════
-- 117 — promote_user_to_nazim IS AN ADMIN TOOL, AND IT HAS NEVER WORKED
--
-- Run AFTER 116. IDEMPOTENT. One function replaced, one grant removed. No row
-- data is touched.
--
-- ── WHY THIS PATCH EXISTS ─────────────────────────────────────────────────
--
-- `promote_user_to_nazim(p_email text)` was created in the dashboard, not in a
-- patch, so it existed in the database and in NO FILE. A replay onto a fresh
-- project would not have created it — and on a fresh project it is the only
-- route to a first Nazim, because `assign_role()` opens with
-- `IF NOT is_nazim() THEN RAISE EXCEPTION` and never writes `profiles.role`
-- at all. Losing it means losing the bootstrap.
--
-- Two things were wrong with it.
--
--   §1  IT WAS CALLABLE BY `anon`.
--
--       SECURITY DEFINER, no REVOKE, and `anon` held EXECUTE. The anon key is
--       embedded in every shipped build and is public by design, so anyone
--       with the APK could POST to /rest/v1/rpc/promote_user_to_nazim with any
--       email and become Nazim. No login required.
--
--       Every other role-writing function is correctly closed to `anon`; this
--       one was the exception. Revoked directly against the live database on
--       2026-09-03; this file is that fix written down so a replay keeps it.
--
--   §2  IT RAISED ON EVERY REAL USE.
--
--       `01_hardening.sql` puts `guard_profile_privileges()` BEFORE UPDATE on
--       profiles. It rejects any change to `role` and eight other columns
--       unless the transaction has set `muqaddim.privileged_op`, and it has no
--       exemption for SECURITY DEFINER or for superuser — it checks the
--       setting and nothing else.
--
--       The dashboard version never set it. Confirmed by calling it inside a
--       transaction that was rolled back:
--
--           Privilege fields on profiles may only be changed via a role
--           function — guard_profile_privileges()
--
--       So it was simultaneously wide open and non-functional.
--
-- ── WHAT IT NOW DOES ──────────────────────────────────────────────────────
--
-- The semantics come from `promote_to_nazim.sql`, the hand-run DO block that
-- has always been the correct version. The dashboard function did none of
-- this: it set `role` and `full_name` and stopped.
--
--   · Uses the designed door — `set_config('muqaddim.privileged_op','on',true)`
--     — rather than disabling the trigger. The third argument is `is_local`,
--     so the flag dies with the transaction and cannot leak.
--   · Clears the three office flags and nulls `circle_id` / `pocket_id`. A
--     Nazim holds the whole Jamiyat, not a circle inside it; a stale
--     `circle_id` makes scoped policies read them as a member of that circle
--     as well, which is not a state the app is designed around.
--   · Writes an `audit_log` row saying the promotion came from the SQL editor,
--     so nobody later reads it as something that happened in the app.
--
-- ── HOW TO RUN IT ─────────────────────────────────────────────────────────
--
-- It is an ADMIN TOOL and stays revoked from every client role. Run it from
-- the Supabase SQL editor, which connects as `postgres`:
--
--     SELECT promote_user_to_nazim('someone@example.com');
--
-- The account must ALREADY HAVE REGISTERED in the app — this promotes an
-- existing account, it does not create one. Afterwards have them FULLY CLOSE
-- and reopen the app: the role is read once at startup, so a running session
-- keeps the old one and the change looks as though it did not work.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE FUNCTION
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION promote_user_to_nazim(p_email TEXT)
RETURNS TEXT AS $$
DECLARE
  v_user_id  UUID;
  v_name     TEXT;
  v_old_role TEXT;
  v_others   INT;
BEGIN
  -- Lower-cased on both sides: Supabase normalises what it stores, and a
  -- capital letter typed here would otherwise report "not found" for an
  -- account that plainly exists.
  SELECT id INTO v_user_id
    FROM auth.users WHERE lower(email) = lower(p_email);

  IF v_user_id IS NULL THEN
    RETURN 'No account with email ' || p_email ||
           '. They must REGISTER in the app first — this promotes an '
           'existing account, it does not create one.';
  END IF;

  -- An auth user with no profile means handle_new_user() did not fire, which
  -- happens when the trigger was dropped and not restored. Worth saying
  -- plainly rather than failing on a null further down.
  SELECT full_name, role INTO v_name, v_old_role
    FROM profiles WHERE id = v_user_id;

  IF v_name IS NULL THEN
    RETURN 'Account ' || p_email || ' exists but has no profile row. The '
           'on_auth_user_created trigger did not fire. Restore it from '
           '00_schema before continuing.';
  END IF;

  IF v_old_role = 'nazim' THEN
    RETURN v_name || ' (' || p_email || ') is already Nazim. Nothing changed.';
  END IF;

  SELECT COUNT(*) INTO v_others
    FROM profiles WHERE role = 'nazim' AND id <> v_user_id;

  -- ⚠️ WITHOUT THIS THE UPDATE BELOW IS REFUSED. This is the whole reason the
  -- dashboard version never worked. See §2 of the header.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  UPDATE profiles SET
    role               = 'nazim',
    department         = 'general',
    is_circle_incharge = FALSE,
    is_bazm_incharge   = FALSE,
    is_pocket_incharge = FALSE,
    circle_id          = NULL,
    pocket_id          = NULL,
    full_name          = COALESCE(NULLIF(full_name, ''), 'Admin Nazim'),
    updated_at         = NOW()
  WHERE id = v_user_id;

  -- `audit_log.actor_id` is NOT NULL and references profiles, and `auth.uid()`
  -- is NULL in the SQL editor — so the only honest actor available is the
  -- person being promoted. `details` records where it came from.
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (
    v_user_id, COALESCE(v_name, 'unknown'), 'role_assigned', 'profiles', v_user_id,
    jsonb_build_object(
      'new_role', 'nazim',
      'old_role', v_old_role,
      'method',   'promote_user_to_nazim() — SQL editor, admin tool',
      'note',     'No in-app path exists: assign_role() never writes profiles.role.'
    )
  );

  RETURN v_name || ' (' || p_email || ') is now Nazim.'
         || CASE WHEN v_others > 0
                 THEN ' NOTE: ' || v_others || ' other account(s) also hold '
                      'Nazim. See promote_to_nazim.sql §3 if only one should.'
                 ELSE '' END
         || ' Have them fully close and reopen the app before testing.';
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  NO CLIENT MAY CALL IT
--
-- ⚠️ `CREATE OR REPLACE FUNCTION` DOES NOT RESET GRANTS, but a fresh CREATE on
-- a new project grants EXECUTE to PUBLIC by default — which is how the
-- original became callable by anon. So this runs unconditionally rather than
-- only when the function is new.
-- ═══════════════════════════════════════════════════════════════════════════

REVOKE EXECUTE ON FUNCTION promote_user_to_nazim(TEXT)
  FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- The hole. Both must be false.
SELECT '§2 no client role may promote' AS check,
       has_function_privilege('anon',          p.oid, 'EXECUTE') AS anon,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated,
       CASE WHEN has_function_privilege('anon', p.oid, 'EXECUTE')
              OR has_function_privilege('authenticated', p.oid, 'EXECUTE')
            THEN 'FAIL — privilege escalation is reachable'
            ELSE 'OK' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'promote_user_to_nazim';

-- It must actually unlock the guard, or it raises like the old one did.
SELECT '§1 it sets muqaddim.privileged_op' AS check,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%muqaddim.privileged_op%'
            THEN 'OK' ELSE 'FAIL — will raise on every real use' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'promote_user_to_nazim';

-- It must clear the office flags, or the new Nazim stays scoped to a circle.
SELECT '§1 it clears office flags and scope' AS check,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%is_circle_incharge = FALSE%'
             AND pg_get_functiondef(p.oid) LIKE '%circle_id          = NULL%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'promote_user_to_nazim';

-- The guard it depends on must still be there and enabled. If a replay ever
-- drops this trigger, the function keeps working and the defence is gone.
SELECT '§1 guard_profile_privileges is enabled' AS check,
       tgenabled,
       CASE WHEN tgenabled = 'O' THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'public.profiles'::regclass
  AND tgname = 'profiles_guard_privileges';

-- How many Nazims exist. More than one is a decision, not a bug — but it
-- should be a decision somebody actually made.
SELECT 'nazim count' AS check, COUNT(*) AS how_many,
       CASE WHEN COUNT(*) = 1 THEN 'OK'
            WHEN COUNT(*) = 0 THEN 'none yet — run the function'
            ELSE 'CHECK — more than one Nazim' END AS status
FROM profiles WHERE role = 'nazim';
