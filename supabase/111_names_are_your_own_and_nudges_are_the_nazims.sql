-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 111: A NAME IS YOUR OWN, AND A NUDGE IS THE NAZIM'S
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Two write surfaces that were wider than anybody intended. Both were found by
-- the forensic audit rather than by anything failing, which is the point:
-- neither throws, neither logs, and neither is visible to `flutter analyze` or
-- to a test that only asks "can this role do its job".
--
--   §1  BUILD_18 item 8 — the Nazim can change other people's names
--   §2  audit A56      — any signed-in user can rewrite an org-wide nudge
--
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. A NAME IS THE PERSON'S OWN ─────────────────────────────────────────
--
-- The owner reported that the Nazim can edit other people's profile names.
-- That is not a leak and not a bug in the Dart — it is `00_schema.sql:834`
-- doing exactly what it says:
--
--     CREATE POLICY "profiles_update_nazim" ON profiles
--       FOR UPDATE USING (is_nazim());
--
-- ⚠️ AND NO LATER PATCH EVER DROPPED IT. The hardening that followed narrowed
-- WHICH COLUMNS anyone may write — `99y` §69 / `99s` §109 grant UPDATE on
-- `(full_name, phone, avatar_url)` and nothing else, and
-- `guard_profile_privileges()` refuses the nine privilege columns — but
-- `full_name` is inside that grant, and this policy admits the Nazim to
-- ANYBODY'S ROW. The two together mean the Nazim may rename any member.
--
-- Correcting a typo in somebody's name is a real need, and it is not worth the
-- power to rewrite anybody's identity. The person can already edit their own
-- name from their own profile screen, which is the honest place for it.
--
-- ⚠️ WHAT THIS DOES NOT BREAK:
--   * `profiles_update_own` (`00_schema.sql:833`, `USING (auth.uid() = id)`)
--     is untouched — everyone keeps editing their own name, phone and avatar.
--   * Every privileged path is SECURITY DEFINER and does not rely on this
--     policy: `assign_role()`, `set_profile_active()`, `set_member_rank()`,
--     `approve_join_request()`, `become_guest()`.
--   * The only client code that used it is
--     `organization_repository.updateProfileDetails`, reached from
--     `nazim_provider.ProfileAdmin.updateDetails` — which is precisely the
--     capability being removed. The Dart is left in place and will simply
--     affect zero rows; the screen that calls it is being retired separately.

DROP POLICY IF EXISTS "profiles_update_nazim" ON profiles;


-- ── §2. A NUDGE IS THE NAZIM'S WORDS ───────────────────────────────────────
--
-- `99n_nudges.sql` §44-52 grants UPDATE to anyone who can SELECT the row, and
-- says so in its own comment:
--
--     "standard postgres array update is hard to restrict perfectly in RLS
--      UPDATE CHECK … So we allow UPDATE if they can SELECT."
--
-- The honesty is appreciated and the consequence is not: `target_scope = 'all'`
-- is selectable by every authenticated user, so **every authenticated user
-- could UPDATE any org-wide nudge — including its `message`** — and the banner
-- renders it as coming from the Nazim. That is a forgery surface, not a
-- convenience.
--
-- ⚠️ THE COLUMN GRANT IS WHAT ACTUALLY FIXES THIS, NOT THE POLICY. A policy can
-- say which ROWS you may touch; only a grant can say which COLUMNS. Postgres
-- checks column privileges when it PLANS the statement, so revoking table-wide
-- UPDATE and granting back only `read_by` makes a message rewrite fail before
-- any row is examined.
--
-- This is the same technique `99` §3 uses on `profiles` and `99u` uses on
-- `wall_post_responses`, and it comes with the same consequence, which is
-- worth stating loudly:
--
-- ⚠️ `.upsert()` IS NOW UNUSABLE ON `nazim_nudges`. A plain upsert compiles to
-- `INSERT ... ON CONFLICT DO UPDATE SET` naming every column of the payload,
-- and two of those are no longer writable. `nudge_provider.markRead` does a
-- read-then-update of `read_by` alone, which is correct and must stay that way.

REVOKE UPDATE ON nazim_nudges FROM anon, authenticated;
GRANT  UPDATE (read_by) ON nazim_nudges TO authenticated;

-- The row rule stays as it was — you may mark read what you may read — but it
-- can now only ever reach `read_by`.
DROP POLICY IF EXISTS "nazim_nudges_update" ON nazim_nudges;
CREATE POLICY "nazim_nudges_update" ON nazim_nudges FOR UPDATE
USING (
  is_nazim() OR
  target_scope = 'all' OR
  (target_scope = 'circle_incharges' AND is_circle_incharge()) OR
  (target_scope = 'bazm_incharge' AND is_bazm_incharge()) OR
  (target_scope = 'specific' AND target_id = auth.uid())
);


-- ── §3. VERIFICATION — every status column must read OK ────────────────────

SELECT 'nazim cannot update other profiles' AS check,
       COUNT(*) AS policies_found,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename = 'profiles'
  AND policyname = 'profiles_update_nazim';

SELECT 'members can still update their own profile' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename = 'profiles'
  AND policyname = 'profiles_update_own';

-- The whole point of §2: `read_by` writable, `message` not.
SELECT 'nudge message is not client-writable' AS check,
       string_agg(column_name, ', ' ORDER BY column_name) AS writable_columns,
       CASE WHEN COUNT(*) FILTER (WHERE column_name <> 'read_by') = 0
             AND COUNT(*) FILTER (WHERE column_name = 'read_by') = 1
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public'
  AND table_name = 'nazim_nudges'
  AND grantee = 'authenticated'
  AND privilege_type = 'UPDATE';

SELECT 'nudges are still readable and insertable' AS check,
       string_agg(DISTINCT privilege_type, ', ') AS granted,
       CASE WHEN COUNT(*) FILTER (WHERE privilege_type = 'SELECT') > 0
             AND COUNT(*) FILTER (WHERE privilege_type = 'INSERT') > 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
  AND table_name = 'nazim_nudges'
  AND grantee = 'authenticated';
