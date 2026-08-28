-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — PRE-WIPE DATA SNAPSHOT
--
-- RUN THIS BEFORE 00_schema.sql PART 1. It only reads — it changes nothing.
--
-- Returns every existing row as JSON in a single result cell. Copy the whole
-- output and save it (and paste it back to me), and nothing is unrecoverable
-- even after the wipe.
--
-- This is NOT a substitute for a real backup. For that, use
-- Dashboard → Database → Backups. This is the fast belt-and-braces version.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT jsonb_pretty(jsonb_build_object(

  -- ── THE CRITICAL ONE ────────────────────────────────────────────────────
  -- Role flags live here and CANNOT be reconstructed from auth.users.
  -- Whoever is Nazim, and every in-charge assignment, is in this array.
  'profiles', (
    SELECT COALESCE(jsonb_agg(to_jsonb(p) ORDER BY p.created_at), '[]'::jsonb)
    FROM profiles p
  ),

  -- Auth accounts (id + email only — never export password hashes).
  -- Used to match profiles back to people after the rebuild.
  'auth_users', (
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'id', u.id, 'email', u.email, 'created_at', u.created_at,
      'meta', u.raw_user_meta_data
    ) ORDER BY u.created_at), '[]'::jsonb)
    FROM auth.users u
  ),

  -- ── ORG STRUCTURE ───────────────────────────────────────────────────────
  'circles', (SELECT COALESCE(jsonb_agg(to_jsonb(c) ORDER BY c.created_at), '[]'::jsonb) FROM circles c),
  'pockets', (SELECT COALESCE(jsonb_agg(to_jsonb(k) ORDER BY k.created_at), '[]'::jsonb) FROM pockets k),

  -- ── CONTENT ─────────────────────────────────────────────────────────────
  'programs',       (SELECT COALESCE(jsonb_agg(to_jsonb(g) ORDER BY g.created_at), '[]'::jsonb) FROM programs g),
  'books',          (SELECT COALESCE(jsonb_agg(to_jsonb(b) ORDER BY b.created_at), '[]'::jsonb) FROM books b),
  'book_loans',     (SELECT COALESCE(jsonb_agg(to_jsonb(l) ORDER BY l.created_at), '[]'::jsonb) FROM book_loans l),

  -- 6 rows, but the rebuild seeds only 3 — the extra 3 are yours and would be lost.
  'donation_types', (SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.created_at), '[]'::jsonb) FROM donation_types t),
  'donations',      (SELECT COALESCE(jsonb_agg(to_jsonb(d) ORDER BY d.created_at), '[]'::jsonb) FROM donations d),

  -- ── LEGACY (dropped by PART 1, no new home unless migrated) ─────────────
  'legacy_members',       (SELECT COALESCE(jsonb_agg(to_jsonb(m)), '[]'::jsonb) FROM members m),
  'legacy_reports',       (SELECT COALESCE(jsonb_agg(to_jsonb(r)), '[]'::jsonb) FROM reports r),
  'legacy_join_requests', (SELECT COALESCE(jsonb_agg(to_jsonb(j)), '[]'::jsonb) FROM join_requests j)

)) AS muqaddim_snapshot;


-- ═══════════════════════════════════════════════════════════════════════════
-- QUICK LOOK — who currently holds which role?
-- Run this too. Screenshot it. It is the one thing you must be able to restore
-- by hand if everything else fails.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT
  p.id,
  p.full_name,
  u.email,
  p.role,
  p.is_circle_incharge,
  p.is_pocket_incharge,
  p.department,
  p.circle_id,
  p.pocket_id
FROM profiles p
LEFT JOIN auth.users u ON u.id = p.id
ORDER BY (p.role = 'nazim') DESC, p.full_name;
