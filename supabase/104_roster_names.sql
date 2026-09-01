-- ═══════════════════════════════════════════════════════════════════════════
-- 104 — THE ROSTER SHOWS THE NAME THE PERSON ACTUALLY HAS
--
-- Run AFTER 103. IDEMPOTENT. No row data is rewritten.
--
-- ── THE BUG, FOUND IN THE LIVE DATABASE ───────────────────────────────────
--
-- `org_members.full_name` is a copy of the name taken when the row was
-- created, and nothing has ever refreshed it. In circle jama, two of the seven
-- names on the In-Charge's roster were already wrong:
--
--     org_members.full_name     profiles.full_name
--     ---------------------     ------------------
--     "Unknown"                 "New User"
--     "New User"                "Anos"
--
-- Anos set their name after being approved. The roster still says "New User"
-- and always will. The In-Charge is looking at a list of people they are
-- supposed to recognise, and it is stale by construction.
--
-- ── WHY A VIEW AND NOT A TRIGGER ──────────────────────────────────────────
--
-- The obvious fix is a trigger on `profiles` that writes the new name across
-- to `org_members`. That is a second copy kept in step by a second mechanism —
-- more moving parts, a data rewrite, and it can still drift if the trigger is
-- ever dropped or a row is inserted around it.
--
-- The view already exists and every screen reads it. Preferring the live name
-- there means there is nothing to keep in step: the copy stops being read
-- rather than starting to be maintained.
--
-- ⚠️ `org_members.full_name` IS STILL THE RIGHT COLUMN, AND STAYS.
--    A pocket member usually has no app account at all (rule 20). For them the
--    stored name is the ONLY name, which is exactly why COALESCE and not a
--    join that would drop them.
--
-- ⚠️ `security_invoker` MAKES THE FALLBACK FREE. The join to `profiles` runs
--    under the CALLER's RLS. Where a caller may not read the profile, the join
--    yields NULL and COALESCE returns the stored name — a quieter answer, not
--    an error, and never somebody else's name.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE VIEW
--
-- Column list and order are unchanged: the Dart model parses by name, and
-- `99g` §3 notes that a column absent here is invisible to the app.
-- ═══════════════════════════════════════════════════════════════════════════

DROP VIEW IF EXISTS org_members_view;
CREATE VIEW org_members_view WITH (security_invoker = true) AS
SELECT
  om.id, om.profile_id, om.member_type, om.rank, om.circle_id, om.pocket_id,
  -- The live name when there is an account behind the row, the stored one
  -- when there is not.
  COALESCE(pr.full_name, om.full_name)  AS full_name,
  -- Same reasoning for the phone: a member who corrects their number in the
  -- app should not have to tell their In-Charge twice.
  COALESCE(pr.phone, om.phone)          AS phone,
  om.address, om.dormant_email, om.joined_date,
  om.is_active, om.notes, om.created_at, om.updated_at,
  COALESCE(me.streak, 0)         AS streak,
  COALESCE(me.longest_streak, 0) AS longest_streak,
  me.last_attended
FROM org_members om
LEFT JOIN profiles pr
       ON pr.id = om.profile_id
LEFT JOIN member_engagement me
       ON me.entity_type = 'org_member' AND me.entity_id = om.id;

GRANT SELECT ON org_members_view TO anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- 2.1  The view still carries every column the app parses. Expect 17.
SELECT '2.1 view column count' AS check,
       COUNT(*) AS columns,
       CASE WHEN COUNT(*) = 17 THEN 'OK' ELSE 'FAIL — a column was lost' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'org_members_view';

-- 2.2  Still SECURITY INVOKER. If this ever came back as a definer view, the
--      new join would hand every caller every profile name in the
--      organisation — the roster would become a directory.
SELECT '2.2 view is security_invoker' AS check,
       c.reloptions::text AS options,
       CASE WHEN c.reloptions::text LIKE '%security_invoker=true%'
            THEN 'OK' ELSE 'FAIL — DO NOT SHIP THIS' END AS status
FROM pg_class c WHERE c.relname = 'org_members_view';

-- 2.3  Nobody lost their name. A row with neither a profile name nor a stored
--      one would render as blank. Expect 0.
SELECT '2.3 no member without a name' AS check,
       COUNT(*) AS nameless,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM org_members_view WHERE full_name IS NULL OR full_name = '';

-- 2.4  How many names this actually corrected. Informational, not pass/fail —
--      run it as the Nazim to see the drift that had accumulated.
SELECT '2.4 names corrected by this patch' AS check,
       COUNT(*) AS rows_now_showing_a_different_name
FROM org_members om
JOIN profiles pr ON pr.id = om.profile_id
WHERE pr.full_name IS DISTINCT FROM om.full_name;

-- 2.5  Accountless members are untouched and still visible. These are real
--      people — a pocket member promoted into a circle keeps a NULL
--      profile_id (rule 20, and `accept_pocket_to_circle` carries it across).
SELECT '2.5 accountless members still listed' AS check,
       COUNT(*) AS without_an_app_account
FROM org_members_view WHERE profile_id IS NULL;
