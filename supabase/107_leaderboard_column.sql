-- ═══════════════════════════════════════════════════════════════════════════
-- 107 — `circle_leaderboard` SAYS WHAT IT ACTUALLY RETURNS
--
-- Run AFTER 106. IDEMPOTENT. No row data is touched. One function, one column
-- name, no behaviour change.
--
-- ── THE FILES AND THE DATABASE HAD DRIFTED ────────────────────────────────
--
-- `99d` §? declares:
--
--     RETURNS TABLE (position INT, full_name TEXT, streak INT, is_me BOOLEAN)
--
-- The DEPLOYED function returns `rank_position`. Somebody renamed it in the
-- dashboard and the patch was never updated — almost certainly because
-- `position` is a reserved word in the SQL standard and a built-in Postgres
-- function (`position(substring in string)`). It is legal as a column name and
-- a bad idea as one.
--
-- ⚠️ THIS IS THE USUAL DRIFT RUNNING BACKWARDS. The handover's rule is that the
--    database and the client are two descriptions of the same thing and must
--    not disagree. Here it was the SQL FILES that had fallen out of step with
--    the database — which is worse, because the files are what gets replayed.
--    Replaying `99d` as written would have recreated the function with
--    `position` and broken the member leaderboard, silently, months later,
--    with nothing in the diff to explain it.
--
-- ── WHAT IT COST WHILE IT LASTED ──────────────────────────────────────────
--
-- `member_provider.dart` read `json['position']` — matching the file, not the
-- database. That key does not exist, so it read null, and `?? 0` turned it
-- into a zero. EVERY row on the member leaderboard was ranked 0.
--
-- The Dart now reads `rank_position`, and this makes the repo agree with the
-- database so a replay cannot undo it.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS circle_leaderboard();
CREATE FUNCTION circle_leaderboard()
RETURNS TABLE (rank_position INT, full_name TEXT, streak INT, is_me BOOLEAN) AS $$
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid())
  SELECT
    RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int,
    p.full_name,
    COALESCE(e.streak, 0)::int,
    p.id = auth.uid()
  FROM profiles p
  LEFT JOIN member_engagement e
         ON e.entity_type = 'profile' AND e.entity_id = p.id
  WHERE p.circle_id = (SELECT circle_id FROM me)
    AND p.circle_id IS NOT NULL
    AND p.is_active
  ORDER BY COALESCE(e.streak, 0) DESC, p.full_name;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

-- SECURITY DEFINER because a regular member cannot read another member's
-- engagement row and should not be able to. They get exactly this projection,
-- for exactly their own circle, and nothing else. Unchanged from `99d`.
REVOKE EXECUTE ON FUNCTION circle_leaderboard() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION circle_leaderboard() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- 2.1  The output column is named what the app reads.
SELECT '2.1 returns rank_position' AS check,
       pg_get_function_result(oid) AS signature,
       CASE WHEN pg_get_function_result(oid) LIKE '%rank_position%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'circle_leaderboard';

-- 2.2  Still SECURITY DEFINER, and still not callable anonymously. The whole
--      reason it exists is that a member may not read another member's
--      engagement row directly.
SELECT '2.2 privileges unchanged' AS check,
       prosecdef AS security_definer,
       has_function_privilege('anon', oid, 'EXECUTE') AS anon_may_call,
       CASE WHEN prosecdef
             AND NOT has_function_privilege('anon', oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc WHERE proname = 'circle_leaderboard';

-- 2.3  It still ranks. Run as a member with a circle — expect their circle's
--      rows, position 1 upward, exactly one with is_me true.
SELECT '2.3 sample' AS check, * FROM circle_leaderboard() LIMIT 5;
