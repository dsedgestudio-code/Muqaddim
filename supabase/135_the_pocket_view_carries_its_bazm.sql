-- ═══════════════════════════════════════════════════════════════════════════
-- 135 · THE POCKET VIEW CARRIES ITS BAZM
--
-- Run AFTER 134. IDEMPOTENT. Rewrites one view. Nothing else.
--
-- ── WHY THIS IS ITS OWN PATCH ──────────────────────────────────────────────
-- Patch 130 added `pockets.bazm_id`. Every pocket screen in the app reads
-- `pockets_view`, not the table — and that view names its columns one by one.
-- A new column on `pockets` is INVISIBLE through it until the view is
-- rewritten, and nothing fails: `Pocket.bazmId` would simply be null forever,
-- so every pocket would look unassigned and the Bazm picker would show nothing
-- selected no matter what the database held.
--
-- ⚠️ PATCH 126 §3a HIT THIS EXACT TRAP AND LEFT A NOTE ABOUT IT. That note is
-- the only reason it was caught this time rather than found on a device:
--
--     "`circles` IS QUERIED WITH `select('*')` AND `pockets` IS NOT. Every
--      circle screen reads the table directly, so `avatar_url` reached them
--      the moment §1 added it. Pockets go through `pockets_view` ... a new
--      column on `pockets` is invisible there until the view is rewritten,
--      and nothing fails."
--
-- ── APPENDED, NEVER REORDERED ──────────────────────────────────────────────
-- `CREATE OR REPLACE VIEW` may add columns after the existing ones but may not
-- reorder or retype them. The whole definition is restated from the live view
-- rather than remembered — the same rule every DROP + CREATE in this series
-- follows.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE VIEW pockets_view WITH (security_invoker = true) AS
SELECT
  p.id, p.circle_id, c.name AS circle_name, p.name, p.description,
  p.is_active, p.created_at, p.updated_at,
  (SELECT COUNT(*) FROM org_members om
    WHERE om.pocket_id = p.id AND om.member_type = 'pocket' AND om.is_active)::int
    AS member_count,
  p.avatar_url,
  -- 135: WHO RUNS IT, as distinct from `circle_id` which is WHERE IT IS.
  p.bazm_id,
  b.name AS bazm_name
FROM pockets p
JOIN circles c ON c.id = p.circle_id
-- LEFT JOIN, not JOIN: `bazm_id` is nullable, and an INNER JOIN here would
-- make every pocket without a Bazm vanish from every screen in the app.
LEFT JOIN bazms b ON b.id = p.bazm_id;

GRANT SELECT ON pockets_view TO anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 the view carries bazm_id and bazm_name' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK'
            ELSE 'FAIL — the picker would show nothing selected, silently' END
         AS status
FROM information_schema.columns
WHERE table_name = 'pockets_view' AND column_name IN ('bazm_id', 'bazm_name');

SELECT '§1 it kept every column the app already reads' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 5 THEN 'OK'
            ELSE 'FAIL — the replace dropped a column a screen depends on' END
         AS status
FROM information_schema.columns
WHERE table_name = 'pockets_view'
  AND column_name IN ('member_count','is_active','circle_name','avatar_url','description');

-- ⚠️ THE LEFT JOIN MATTERS AND ONLY A COUNT PROVES IT. An INNER JOIN would
-- compile, pass every catalogue check above, and silently hide every pocket
-- that has no Bazm — which on a fresh database is all of them.
DO $verify$
DECLARE
  v_table INT;
  v_view  INT;
BEGIN
  SELECT COUNT(*) INTO v_table FROM pockets;
  SELECT COUNT(*) INTO v_view  FROM pockets_view;
  RAISE NOTICE '%', CASE WHEN v_table = v_view
    THEN 'OK   §2 the view returns every pocket (' || v_view || ' of '
         || v_table || ')'
    ELSE 'FAIL §2 the view hides ' || (v_table - v_view)
         || ' pocket(s) — the join is not LEFT' END;
END
$verify$;
