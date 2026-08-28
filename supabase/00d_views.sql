-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — DISPLAY VIEWS
--
-- The models declare fields "joined for display" that no single table can
-- supply. Verified against the live project:
--
--   org_members  x  member_engagement
--     PGRST200 — no foreign key exists, because member_engagement is
--     polymorphic on (entity_type, entity_id) and must serve profiles too.
--     PostgREST therefore CANNOT embed it.
--
--   pockets.member_count
--     42703 — column does not exist. Every pocket would read "0 members",
--     which matters: the Circle In-Charge's read-only pocket view is
--     specifically name + member count (CLAUDE.md rule 17).
--
-- Doing these joins in each provider means repeating a two-query merge in
-- every screen and getting it subtly wrong somewhere. Doing them once here
-- means the models parse a flat row exactly as written.
--
-- Run AFTER 00c_column_grants.sql.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── org_members_view ───────────────────────────────────────────────────────
-- Flattens member_engagement onto each member. Column names match
-- OrgMember.fromJson exactly (streak, longest_streak, last_attended), so the
-- Dart model needs no change at all.
--
-- dormant_password is deliberately absent. That makes `select('*')` safe again
-- on this view, while 00c keeps the base table locked down — defence in depth.
--
-- necki_points is also withheld: CLAUDE.md rule 21 says points are always
-- private and never displayed. Read them explicitly where genuinely needed.
--
-- security_invoker = true so the caller's RLS applies. Without it the view
-- would run as owner and bypass every policy in PART 7.

DROP VIEW IF EXISTS org_members_view;

CREATE VIEW org_members_view WITH (security_invoker = true) AS
SELECT
  om.id,
  om.profile_id,
  om.member_type,
  om.circle_id,
  om.pocket_id,
  om.full_name,
  om.phone,
  om.address,
  om.dormant_email,
  om.joined_date,
  om.is_active,
  om.notes,
  om.created_at,
  om.updated_at,
  -- LEFT JOIN: a member with no engagement row yields NULL, and the model
  -- already defaults those to 0 / null. Never drops the member.
  COALESCE(me.streak, 0)         AS streak,
  COALESCE(me.longest_streak, 0) AS longest_streak,
  me.last_attended
FROM org_members om
LEFT JOIN member_engagement me
       ON me.entity_type = 'org_member'
      AND me.entity_id   = om.id;


-- ── pockets_view ───────────────────────────────────────────────────────────
-- Supplies circle_name and the member_count that has no column behind it.
--
-- NOTE ON THE COUNT AND RLS: security_invoker means the subquery counts only
-- members the CALLER may see. For every role that actually views pocket lists
-- this is correct — Nazim and Bazm IC see all pocket members, and Circle IC
-- has the read-only policy for pockets in their circle. A regular member has
-- no pocket-list screen, so their restricted count is never shown.
--
-- Counting only is_active members: an inactive member should not inflate the
-- roll on a dashboard.

DROP VIEW IF EXISTS pockets_view;

CREATE VIEW pockets_view WITH (security_invoker = true) AS
SELECT
  p.id,
  p.circle_id,
  c.name AS circle_name,
  p.name,
  p.description,
  p.created_at,
  p.updated_at,
  (SELECT COUNT(*)
     FROM org_members om
    WHERE om.pocket_id = p.id
      AND om.member_type = 'pocket'
      AND om.is_active)::int AS member_count
FROM pockets p
JOIN circles c ON c.id = p.circle_id;


-- ═══════════════════════════════════════════════════════════════════════════
-- VERIFY
-- ═══════════════════════════════════════════════════════════════════════════

-- Both views must report security_invoker = true. If either says false it is
-- bypassing RLS and must not be used.
SELECT c.relname AS view_name,
       COALESCE(
         (SELECT option_value
            FROM pg_options_to_table(c.reloptions)
           WHERE option_name = 'security_invoker'),
         'false') AS security_invoker
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relkind = 'v'
  AND c.relname IN ('org_members_view', 'pockets_view')
ORDER BY 1;

-- The credential must not be reachable through the view.
-- Expect zero rows.
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('org_members_view', 'pockets_view')
  AND column_name IN ('dormant_password', 'necki_points');

-- Sanity: the engagement columns the model expects must exist on the view.
-- Expect 3 rows: last_attended, longest_streak, streak.
SELECT column_name
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'org_members_view'
  AND column_name IN ('streak', 'longest_streak', 'last_attended')
ORDER BY 1;
