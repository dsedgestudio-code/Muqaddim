-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — PROMOTE AN ACCOUNT TO NAZIM
-- ═══════════════════════════════════════════════════════════════════════════
--
-- A TOOL, NOT A MIGRATION. Deliberately unnumbered, like `diagnose_wall.sql`
-- and `seed_library_demo.sql`. Never replay it as part of rebuilding a
-- database; run it when a specific person needs to become Nazim.
--
-- ── WHY THIS HAS TO EXIST ─────────────────────────────────────────────────
--
-- ⚠️ THERE IS NO PATH TO NAZIM INSIDE THE APP. AT ALL.
--
-- `assign_role()` is the only role-writing function the database permits from
-- a client, and reading it closely (00_schema.sql:635) shows two things:
--
--   1. Its first statement is `IF NOT is_nazim() THEN RAISE EXCEPTION`. Only a
--      Nazim may assign roles, so the FIRST Nazim can never be made this way.
--   2. It never writes `profiles.role` at all — it sets `is_circle_incharge`,
--      `is_bazm_incharge`, `is_pocket_incharge` and `department`, and nothing
--      else. So even a sitting Nazim cannot promote a successor through it.
--
-- `role` is therefore only ever written directly, by somebody holding the
-- database. That is this file. It is not a workaround for a missing screen; it
-- is the intended way, and the reason the Role Assignment screen offers six
-- offices and not seven.
--
-- ── HOW TO RUN IT ─────────────────────────────────────────────────────────
--
--   1. The person must ALREADY HAVE REGISTERED in the app. This promotes an
--      existing account; it does not create one. Registering makes the auth
--      user and, through the `on_auth_user_created` trigger, the profile row.
--   2. Put their email in §1 below. One place, marked.
--   3. Run the whole file in the Supabase SQL editor.
--   4. Read the NOTICE output and the verification table at the end.
--   5. Have them FULLY CLOSE AND REOPEN the app — not switch away from it.
--      The role is read once at startup, so a running session keeps the old
--      one and the change looks as though it did not work.
--
-- Safe to run twice. If the account is already Nazim it says so and changes
-- nothing.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 — THE ONLY LINE TO EDIT
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE
  -- ⬇⬇⬇  PUT THE EMAIL HERE  ⬇⬇⬇
  target_email  TEXT := 'change.me@example.com';
  -- ⬆⬆⬆  PUT THE EMAIL HERE  ⬆⬆⬆

  v_user_id     UUID;
  v_name        TEXT;
  v_old_role    TEXT;
  v_other_nazim INT;
BEGIN

  IF target_email = 'change.me@example.com' THEN
    RAISE EXCEPTION
      'Edit §1 first: target_email is still the placeholder.';
  END IF;

  -- ── Find the account ────────────────────────────────────────────────────
  -- Lower-cased on both sides: Supabase normalises what it stores, and a
  -- capital letter typed here would otherwise produce "no such account" for
  -- an account that plainly exists.
  SELECT id INTO v_user_id
  FROM auth.users
  WHERE lower(email) = lower(target_email);

  IF v_user_id IS NULL THEN
    RAISE EXCEPTION
      'No account with email %. They must REGISTER in the app first — this '
      'promotes an existing account, it does not create one.', target_email;
  END IF;

  -- ── Find their profile ──────────────────────────────────────────────────
  -- An auth user with no profile means `handle_new_user()` did not fire, which
  -- happens when the trigger was dropped and not restored. Worth saying
  -- plainly rather than failing on a null further down.
  SELECT full_name, role INTO v_name, v_old_role
  FROM profiles WHERE id = v_user_id;

  IF v_name IS NULL THEN
    RAISE EXCEPTION
      'Account % exists but has no profile row. The on_auth_user_created '
      'trigger did not fire. Restore it from 00_schema before continuing.',
      target_email;
  END IF;

  IF v_old_role = 'nazim' THEN
    RAISE NOTICE '% (%) is already Nazim. Nothing changed.', v_name, target_email;
    RETURN;
  END IF;

  -- ── Warn about a sitting Nazim, but do not remove them ──────────────────
  -- ⚠️ DEMOTING SOMEBODY IS NOT THIS SCRIPT'S DECISION. Two Nazims is a
  -- governance problem, not a database error, and silently stripping an
  -- office from a person who is not named in this file would be the worse
  -- surprise. §3 has the statement, commented out, if that is what you want.
  SELECT COUNT(*) INTO v_other_nazim
  FROM profiles WHERE role = 'nazim' AND id <> v_user_id;

  IF v_other_nazim > 0 THEN
    RAISE NOTICE
      'NOTE: % other account(s) already hold Nazim. You will have %. '
      'See §3 if only one should.', v_other_nazim, v_other_nazim + 1;
  END IF;

  -- ── Unlock the privilege columns ────────────────────────────────────────
  --
  -- ⚠️ WITHOUT THIS THE UPDATE BELOW IS REFUSED:
  --
  --     P0001: Privilege fields on profiles may only be changed via a role
  --     function — guard_profile_privileges()
  --
  -- `01_hardening.sql` §A2 puts a BEFORE UPDATE trigger on `profiles` that
  -- rejects any change to `role`, the three In-Charge flags, `department`,
  -- `circle_id`, `pocket_id`, `handover_until` or `id` unless the transaction
  -- has set `muqaddim.privileged_op`. It is defence in depth: even if the
  -- column grants were widened by accident, privilege escalation still has to
  -- come from a vetted function.
  --
  -- That is the designed door, so this uses it rather than disabling the
  -- trigger. `set_config(..., true)` is TRANSACTION-LOCAL — the third argument
  -- is `is_local` — so the flag dies with this statement and cannot leak into
  -- anything else you run afterwards. Never set it with `false`.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- ── Promote ─────────────────────────────────────────────────────────────
  -- The office flags are cleared and the scope nulled deliberately: a Nazim
  -- holds the whole Jamiyat, not a circle or a pocket inside it. Leaving a
  -- stale `circle_id` would make scoped policies read them as a member of that
  -- circle as well, which is not a state the app is designed around.
  UPDATE profiles SET
    role               = 'nazim',
    department         = 'general',
    is_circle_incharge = FALSE,
    is_bazm_incharge   = FALSE,
    is_pocket_incharge = FALSE,
    circle_id          = NULL,
    pocket_id          = NULL,
    updated_at         = NOW()
  WHERE id = v_user_id;

  -- ── Leave a trace ───────────────────────────────────────────────────────
  -- `audit_log.actor_id` is NOT NULL and references profiles, and `auth.uid()`
  -- is NULL in the SQL editor — so the only honest actor available is the
  -- person being promoted. `details` says where it came from, so nobody later
  -- reads this as something that happened inside the app.
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (
    v_user_id, v_name, 'role_assigned', 'profiles', v_user_id,
    jsonb_build_object(
      'new_role',  'nazim',
      'old_role',  v_old_role,
      'method',    'promote_to_nazim.sql — direct database write',
      'note',      'No in-app path exists: assign_role() never writes profiles.role.'
    )
  );

  RAISE NOTICE '── % (%) is now Nazim.', v_name, target_email;
  RAISE NOTICE '── Have them fully close and reopen the app before testing.';

END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 — VERIFICATION
--
-- `is_nazim` must be true for exactly the person you named, and the three
-- office flags must all be false — a Nazim who is also a Circle In-Charge
-- would appear in that circle's scoped queries as well as the branch's.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT
  u.email,
  p.full_name,
  p.role,
  p.department,
  p.is_circle_incharge,
  p.is_bazm_incharge,
  p.is_pocket_incharge,
  p.circle_id,
  p.pocket_id,
  CASE WHEN p.role = 'nazim'
        AND p.department = 'general'
        AND NOT p.is_circle_incharge
        AND NOT p.is_bazm_incharge
        AND NOT p.is_pocket_incharge
        AND p.circle_id IS NULL
        AND p.pocket_id IS NULL
       THEN 'OK' ELSE 'FAIL — read the flags above' END AS status
FROM profiles p
JOIN auth.users u ON u.id = p.id
WHERE p.role = 'nazim'
ORDER BY u.email;

-- How many Nazims exist now. Anything above 1 is a decision, not a bug — but
-- it should be a decision somebody actually made.
SELECT 'nazim count' AS check,
       COUNT(*) AS how_many,
       CASE WHEN COUNT(*) = 1 THEN 'OK'
            WHEN COUNT(*) = 0 THEN 'FAIL — the promotion did not happen'
            ELSE 'CHECK — more than one Nazim; see §3' END AS status
FROM profiles WHERE role = 'nazim';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 — DEMOTING A PREVIOUS NAZIM  (commented out on purpose)
--
-- Only if the branch has genuinely handed the office over. Removing somebody's
-- Nazim role takes away every screen they had; do it knowingly, with their
-- email typed in rather than a clever WHERE clause that catches "everyone
-- else".
--
-- `roofka` is the correct demotion target — it is the other half of the
-- CHECK constraint on profiles.role, and it means an office-holder with no
-- department, which is what a former Nazim is until they are given one.
-- ═══════════════════════════════════════════════════════════════════════════

-- It needs the same unlock as §1 — `role` is a privilege column and the
-- trigger does not care which direction it is moving.
--
-- DO $$
-- BEGIN
--   PERFORM set_config('muqaddim.privileged_op', 'on', true);
--   UPDATE profiles SET role = 'roofka', department = 'general', updated_at = NOW()
--   WHERE id = (SELECT id FROM auth.users
--               WHERE lower(email) = lower('previous.nazim@example.com'));
-- END $$;
