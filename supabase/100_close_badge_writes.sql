-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 100 · AN IN-CHARGE COULD AWARD THEMSELVES ANY BADGE
--
-- ⚠️ THIS HAS BEEN FAILING SINCE 99d WAS WRITTEN, AND ITS OWN VERIFICATION
--    SAID SO. 99d §6 asserts `member_achievements has no write policy`. It has
--    reported FAIL on every run since, because `99_final_patch` §6.12 creates
--    two, and nobody read the column.
--
-- Second time this exact thing has cost something here — the handover already
-- records a lost round trip because 99q's verification said FAIL and was not
-- read. The checks work. They only work if somebody looks.
--
-- ── WHAT WAS OPEN ─────────────────────────────────────────────────────────
--     member_ach_insert_staff  →  INSERT for any In-Charge or the Nazim
--     member_ach_delete_staff  →  DELETE for the same
--
-- Neither carries a scope check, so the hole is wider than it first looks. A
-- Pocket In-Charge could award ANY badge to ANY person in the organisation,
-- including themselves, and could strip badges from anyone at all.
--
-- ── WHY IT MATTERS MORE NOW ───────────────────────────────────────────────
-- When the catalogue was six attendance badges this was untidy. It is now the
-- record of whether somebody prayed a hundred consecutive days — self-reported,
-- and worth something precisely because nobody can hand it out. A badge an
-- In-Charge can grant is a badge that means nothing, and the whole honours
-- system rests on it meaning something.
--
-- ── NOTHING BREAKS ────────────────────────────────────────────────────────
-- No client code writes this table; every consumer only reads it. All three
-- award paths are SECURITY DEFINER and bypass RLS by design:
--     recalculate_engagement()      attendance streaks and their badges
--     award_achievement()           the shared helper
--     award_prayer_achievements()   99z §5
--
-- Run AFTER 99z_prayer_log.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §2.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. Close them ─────────────────────────────────────────────────────────
--
-- Dropped rather than narrowed. There is no correct client write here: an
-- award is a statement about what somebody actually did, and the only thing
-- qualified to make it is the code that measured it.

DROP POLICY IF EXISTS "member_ach_insert_staff" ON member_achievements;
DROP POLICY IF EXISTS "member_ach_delete_staff" ON member_achievements;

-- ⚠️ REPLAY HAZARD, and it is the same class as the `profiles` column grant.
-- `99_final_patch` §6.12 RE-CREATES both policies. Replaying 99 — or 00b, which
-- created them first — silently reopens this. **Re-run this file after any
-- replay of 99 or 00b.** §2 checks for exactly that.

-- The grant is belt to that braces: with no policy AND no grant, two things
-- have to go wrong before anyone can write here again.
REVOKE INSERT, UPDATE, DELETE ON member_achievements FROM anon, authenticated;
GRANT SELECT ON member_achievements TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- The one 99d has been failing on. It should finally read OK.
SELECT 'no write policy on member_achievements' AS check,
       COUNT(*) AS write_policies,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — badges can still be handed out' END AS status
FROM pg_policy
WHERE polrelid = 'member_achievements'::regclass AND polcmd <> 'r';

SELECT 'reading your own badges still works' AS check,
       COUNT(*) AS select_policies,
       CASE WHEN COUNT(*) >= 1 THEN 'OK'
            ELSE 'FAIL — nobody can see their own honours' END AS status
FROM pg_policy
WHERE polrelid = 'member_achievements'::regclass AND polcmd = 'r';

SELECT 'no client write grant' AS check,
       COALESCE(string_agg(DISTINCT privilege_type, ', '), '(none)') AS granted,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.table_privileges
WHERE table_schema = 'public' AND table_name = 'member_achievements'
  AND grantee IN ('anon', 'authenticated')
  AND privilege_type IN ('INSERT', 'UPDATE', 'DELETE');

-- The award paths must survive, or badges stop being granted at all — which
-- would be a quieter failure than the one this file fixes and harder to spot.
SELECT 'award functions are SECURITY DEFINER' AS check,
       COUNT(*) FILTER (WHERE prosecdef) AS definer,
       CASE WHEN COUNT(*) = COUNT(*) FILTER (WHERE prosecdef) AND COUNT(*) > 0
            THEN 'OK'
            ELSE 'FAIL — awards will now be refused by RLS' END AS status
FROM pg_proc
WHERE proname IN ('recalculate_engagement', 'award_achievement',
                  'award_prayer_achievements');

-- Informational: badges awarded so far, by category. A category nobody has
-- earned is either too hard or not wired to an award path yet.
SELECT 'badges awarded' AS check,
       a.category,
       COUNT(m.id) AS awarded,
       'INFO' AS status
FROM achievements a
LEFT JOIN member_achievements m ON m.achievement_id = a.id
GROUP BY a.category ORDER BY 3 DESC;
