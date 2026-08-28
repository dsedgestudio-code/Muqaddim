-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — COLUMN-LEVEL GRANT: hide org_members.dormant_password
--
-- Problem: RLS controls which ROWS a client may read. It does not hide
-- COLUMNS. Verified against the live project:
--
--     GET /rest/v1/org_members?select=dormant_password   ->  HTTP 200
--
-- So every client permitted to read org_members also receives the stored
-- credential of every unactivated pocket member. BUILD_03's standard provider
-- pattern is `.select('*')`, which would ship them on every member list.
--
-- Fix: revoke table-wide SELECT from the client roles and re-grant it on an
-- explicit column list that omits dormant_password. Enforced by Postgres, so
-- it cannot be forgotten in a query.
--
-- INSERT/UPDATE are deliberately left table-wide: the add-member flow must be
-- able to WRITE dormant_password. Writing it is fine; reading it back is not.
--
-- service_role and postgres keep full access for admin/backend use.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── 1. Revoke the blanket SELECT ───────────────────────────────────────────
REVOKE SELECT ON org_members FROM anon, authenticated;


-- ── 2. Re-grant every column EXCEPT dormant_password ───────────────────────
-- dormant_email is kept readable: an In-Charge needs to tell a member which
-- address to sign in with. Only the credential is withheld.
GRANT SELECT (
  id,
  profile_id,
  member_type,
  circle_id,
  pocket_id,
  full_name,
  phone,
  address,
  dormant_email,
  joined_date,
  is_active,
  notes,
  created_at,
  updated_at
) ON org_members TO anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- ⚠️ CONSEQUENCE — READ BEFORE RUNNING
--
-- After this, `SELECT *` on org_members FAILS for client roles with
-- "permission denied for column dormant_password". Postgres errors on a
-- column-level denial; it does not silently omit the column.
--
-- That is intentional — it fails loudly in development instead of leaking
-- quietly in production. But it means every org_members query must name its
-- columns. Providers should use this list:
--
--   id,profile_id,member_type,circle_id,pocket_id,full_name,phone,address,
--   dormant_email,joined_date,is_active,notes,created_at,updated_at
--
-- Supabase inserts that request a representation back (`.insert(...).select()`)
-- must also name columns, for the same reason.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- VERIFY
-- ═══════════════════════════════════════════════════════════════════════════

-- Expect exactly 14 columns per role, and dormant_password absent from both.
SELECT grantee, COUNT(*) AS selectable_columns
FROM information_schema.column_privileges
WHERE table_name = 'org_members'
  AND privilege_type = 'SELECT'
  AND grantee IN ('anon', 'authenticated')
GROUP BY grantee
ORDER BY grantee;

-- Expect ZERO rows. Any row here means the credential is still readable.
SELECT grantee, column_name
FROM information_schema.column_privileges
WHERE table_name = 'org_members'
  AND column_name = 'dormant_password'
  AND privilege_type = 'SELECT'
  AND grantee IN ('anon', 'authenticated');
