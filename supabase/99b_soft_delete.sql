-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — SOFT DELETE FOR CIRCLES AND POCKETS
--
-- Run AFTER 99a_build08_gaps.sql. IDEMPOTENT. Adds two columns, rewrites one
-- view, touches no existing row values (both columns default TRUE, so every
-- circle and pocket that exists today stays active).
--
-- WHY NOT DELETE
--   `pockets.circle_id` and `org_members.pocket_id` are both ON DELETE CASCADE,
--   and `programs`, `attendance_records` and `expenses` hang off those in turn.
--   Deleting one circle therefore erases its pockets, every member in them, and
--   the whole attendance history that streaks are computed from — silently, in
--   one statement, with no undo. A retired circle is a normal thing to want.
--   Erasing four years of attendance is not.
--
--   `org_members.is_active` already works this way (BUILD_02), and
--   `MembersNotifier.deactivate()` already prefers it over DELETE "so
--   attendance history stays intact". This extends the same rule upward.
--
-- WHO MAY DO IT
--   Nazim, and nobody else — matching `circles_delete_nazim` and
--   `pockets_delete_nazim`, the policies this replaces in practice.
--
--   That is enforced in two layers, not by hiding a button:
--     * §2 revokes UPDATE at the TABLE level and re-grants only (name,
--       description). After this, `is_active` is unwritable through PostgREST
--       by ANY client role — including the Bazm In-Charge, who keeps rename
--       rights on pockets via `pockets_update_bazm_nazim`.
--     * §3 adds SECURITY DEFINER RPCs gated on is_nazim(), which are then the
--       only path that can flip the column at all.
--
-- ⚠️ ORDER. 99 §8's grant sweep re-grants table-wide UPDATE on `pockets` and
--    `circles`. Replaying 99 after this file undoes §2 and hands `is_active`
--    back to every In-Charge. Replay 99 → 99a → 99b, in that order, always.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  COLUMNS
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE circles ADD COLUMN IF NOT EXISTS
  is_active BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE pockets ADD COLUMN IF NOT EXISTS
  is_active BOOLEAN NOT NULL DEFAULT TRUE;

-- Every list screen filters on this, so it earns an index on the common case.
CREATE INDEX IF NOT EXISTS idx_circles_active ON circles(is_active)
  WHERE is_active;
CREATE INDEX IF NOT EXISTS idx_pockets_active ON pockets(is_active)
  WHERE is_active;

-- pockets_view must carry the flag through, or the Dart Pocket model reads
-- every pocket as active. Recreated rather than replaced: CREATE OR REPLACE
-- VIEW cannot add a column in the middle of the select list.
--
-- The JOIN to circles stays INNER and unfiltered on purpose. A pocket inside a
-- retired circle is NOT itself retired — `pockets.circle_id` is a geographic
-- grouping that confers nothing (CLAUDE.md rules 17 and 29), so retiring the
-- circle must not quietly retire the Bazm In-Charge's pockets underneath it.
DROP VIEW IF EXISTS pockets_view;
CREATE VIEW pockets_view WITH (security_invoker = true) AS
SELECT
  p.id, p.circle_id, c.name AS circle_name, p.name, p.description,
  p.is_active, p.created_at, p.updated_at,
  (SELECT COUNT(*) FROM org_members om
    WHERE om.pocket_id = p.id AND om.member_type = 'pocket' AND om.is_active)::int
    AS member_count
FROM pockets p
JOIN circles c ON c.id = p.circle_id;

GRANT SELECT ON pockets_view TO anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  is_active IS NOT CLIENT-WRITABLE
--
-- Same technique 99 §3 uses on `profiles`: revoke UPDATE at the table level,
-- then grant it back one column at a time. A client that PATCHes is_active now
-- gets "permission denied for column is_active" no matter what RLS says,
-- because column privileges are checked before policies.
-- ═══════════════════════════════════════════════════════════════════════════

REVOKE UPDATE ON circles FROM anon, authenticated;
GRANT  UPDATE (name, description) ON circles TO authenticated;

REVOKE UPDATE ON pockets FROM anon, authenticated;
GRANT  UPDATE (name, description) ON pockets TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE ONLY WAY TO FLIP IT
-- ═══════════════════════════════════════════════════════════════════════════

-- Retire or restore a circle.
--
-- Deliberately does NOT cascade to the circle's pockets. See the note on the
-- view above: the grouping is geographic, and the Bazm In-Charge's authority
-- over those pockets does not run through the circle. Cascading would also be
-- irreversible in practice — restoring the circle could not know which pockets
-- were already retired beforehand.
CREATE OR REPLACE FUNCTION set_circle_active(p_circle_id UUID, p_active BOOLEAN)
RETURNS VOID AS $$
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can retire or restore a circle';
  END IF;

  UPDATE circles SET is_active = p_active, updated_at = NOW()
   WHERE id = p_circle_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such circle';
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Retire or restore a pocket. Nazim only, matching pockets_delete_nazim — the
-- Bazm In-Charge manages every pocket but does not decide which ones exist.
CREATE OR REPLACE FUNCTION set_pocket_active(p_pocket_id UUID, p_active BOOLEAN)
RETURNS VOID AS $$
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can retire or restore a pocket';
  END IF;

  UPDATE pockets SET is_active = p_active, updated_at = NOW()
   WHERE id = p_pocket_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such pocket';
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION set_circle_active(UUID, BOOLEAN) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION set_pocket_active(UUID, BOOLEAN) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_circle_active(UUID, BOOLEAN) TO authenticated;
GRANT  EXECUTE ON FUNCTION set_pocket_active(UUID, BOOLEAN) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- Both columns exist, NOT NULL, defaulting to active.
SELECT table_name, column_name, is_nullable, column_default,
       CASE WHEN is_nullable = 'NO' AND column_default = 'true'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND column_name = 'is_active'
  AND table_name IN ('circles', 'pockets')
ORDER BY table_name;

-- Nothing existing was retired by the migration. Expect 0 in both inactive
-- columns.
SELECT 'circles' AS relation, COUNT(*) FILTER (WHERE NOT is_active) AS inactive,
       COUNT(*) AS total FROM circles
UNION ALL
SELECT 'pockets', COUNT(*) FILTER (WHERE NOT is_active), COUNT(*) FROM pockets;

-- No client role may UPDATE is_active. Expect ZERO rows — a row here means §2
-- was undone, most likely by replaying 99 afterwards.
SELECT grantee, table_name, column_name
FROM information_schema.column_privileges
WHERE table_schema = 'public'
  AND table_name IN ('circles', 'pockets')
  AND column_name = 'is_active'
  AND privilege_type = 'UPDATE'
  AND grantee IN ('anon', 'authenticated');

-- Rename must still work: (name, description) stay updatable. Expect 4 rows.
SELECT table_name, column_name, grantee,
       CASE WHEN grantee = 'authenticated' THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public'
  AND table_name IN ('circles', 'pockets')
  AND column_name IN ('name', 'description')
  AND privilege_type = 'UPDATE'
  AND grantee = 'authenticated'
ORDER BY table_name, column_name;

-- Both RPCs exist, SECURITY DEFINER, closed to anon.
SELECT proname, prosecdef AS security_definer,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       has_function_privilege('anon', oid, 'EXECUTE')          AS anon_may_call,
       CASE WHEN prosecdef
             AND has_function_privilege('authenticated', oid, 'EXECUTE')
             AND NOT has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('set_circle_active', 'set_pocket_active')
ORDER BY proname;

-- The view must expose the flag, or Dart reads everything as active.
SELECT 'pockets_view.is_active' AS check,
       CASE WHEN EXISTS (
         SELECT 1 FROM information_schema.columns
         WHERE table_schema = 'public' AND table_name = 'pockets_view'
           AND column_name = 'is_active')
       THEN 'OK' ELSE 'FAIL' END AS status;
