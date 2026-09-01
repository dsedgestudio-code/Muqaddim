-- ═══════════════════════════════════════════════════════════════════════════
-- 108 — MOVING SOMEONE MOVES THEIR ROSTER ROW
--
-- Run AFTER 107. IDEMPOTENT. ⚠️ §3 REPAIRS EXISTING DATA — read §4 after.
--
-- ── THE BUG, FOUND IN THE LIVE DATABASE ───────────────────────────────────
--
-- `assign_role()` (99 §?) sets `profiles.circle_id` and `profiles.pocket_id`
-- and never touches `org_members`. So when somebody moves between circles,
-- their PROFILE moves and their ROSTER ROW stays behind.
--
-- Live proof at the time of writing: `roofka2` was made Circle In-Charge of
-- **makki**. Their profile says makki. Their `org_members` row still says
-- **jama**.
--
-- What that costs, all of it silent:
--
--   · the old circle's roster still lists somebody who has left
--   · the new circle's roster does not list them at all
--   · attendance, streaks and `rank_counts()` follow `org_members`, so the
--     person is counted into the WRONG circle's Rudad
--   · the Nazim's circle detail reads `profiles` and says one thing; the
--     In-Charge's roster reads `org_members` and says another
--
-- That last one is the failure this project keeps having: two descriptions of
-- the same fact, drifting apart, with nothing in the app to say which is right.
--
-- ── WHY A TRIGGER AND NOT A CHANGE TO `assign_role` ───────────────────────
--
-- `assign_role` is not the only way a scope changes. `approve_join_request`
-- sets `circle_id` when somebody is approved, and `guest_become_member` and
-- any future placement path will too. Fixing the one function that happens to
-- have been caught would leave the same bug behind every other door.
--
-- A trigger on the column is the rule itself: wherever a person's scope
-- changes, their roster row follows.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE SYNC
--
-- ⚠️ UPDATE ONLY, NEVER INSERT. A Roufka or a Nazim may legitimately have no
--    `org_members` row at all — the roster is the branch's membership list,
--    not a copy of `profiles`. Inventing a row here would put people on
--    rosters they were never on.
--
--    `approve_join_request` inserts the row when somebody is actually placed.
--    This trigger fires on the same UPDATE, finds nothing yet, and does
--    nothing — then the insert lands correctly. Order is safe either way.
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ IT FOLLOWS WHICH COLUMN CHANGED, AND NOTHING ELSE.
--
-- The obvious rule — "a pocket placement wins when both are set" — is WRONG
-- against this data, and would have moved a Circle In-Charge onto a pocket
-- roster. Three live profiles carry BOTH scopes:
--
--     Anos     circle jama    pocket 5da03685   pocket in-charge  (legitimate)
--     roofka3  circle jama    pocket 5da03685   no role           (leftover)
--     roofka2  circle makki   pocket c59eb451   circle in-charge  (STALE)
--
-- They exist because `assign_role()` writes
-- `pocket_id = COALESCE(p_pocket_id, pocket_id)`: passing NULL means "leave
-- it", so **a scope can never be cleared once set**. Somebody moved from a
-- pocket to a circle keeps their old pocket id forever.
--
-- So the only trustworthy signal is which column this UPDATE actually
-- touched. That is exactly what the placement intended, and it needs no guess
-- about a stale value nobody wrote on purpose.
CREATE OR REPLACE FUNCTION sync_org_member_scope() RETURNS TRIGGER AS $$
BEGIN
  IF NEW.pocket_id IS DISTINCT FROM OLD.pocket_id
     AND NEW.pocket_id IS NOT NULL THEN
    UPDATE org_members
       SET pocket_id   = NEW.pocket_id,
           circle_id   = NULL,
           member_type = 'pocket'
     WHERE profile_id = NEW.id;

  ELSIF NEW.circle_id IS DISTINCT FROM OLD.circle_id
        AND NEW.circle_id IS NOT NULL THEN
    UPDATE org_members
       SET circle_id   = NEW.circle_id,
           pocket_id   = NULL,
           member_type = 'circle'
     WHERE profile_id = NEW.id;
  END IF;

  -- Deliberately no ELSE. Clearing somebody's scope does NOT strip them from
  -- the roster: attendance and streak history hang off that row, and deleting
  -- it to reflect a null column would erase a year of somebody's record.
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS profiles_sync_org_member_scope ON profiles;
CREATE TRIGGER profiles_sync_org_member_scope
  AFTER UPDATE OF circle_id, pocket_id ON profiles
  FOR EACH ROW EXECUTE FUNCTION sync_org_member_scope();


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  REPAIR WHAT HAS ALREADY DRIFTED
--
-- ⚠️ THIS REWRITES DATA, AND ONLY WHERE THE ANSWER IS NOT A GUESS.
--
-- A profile with exactly ONE scope set says unambiguously where that person
-- belongs, and the roster row is simply the copy nobody updated. Those are
-- repaired.
--
-- A profile with BOTH scopes set is ambiguous — see §1 — and is LEFT ALONE.
-- Moving those on a guess would put a Circle In-Charge on a pocket roster,
-- and attendance, streaks and `rank_counts()` all follow the roster. §3.4
-- lists them for a person to decide.
--
-- Only rows WITH a profile are touched. An accountless member has no profile
-- to disagree with and stays exactly where they are (rule 20).
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE org_members om
   SET pocket_id   = p.pocket_id,
       circle_id   = NULL,
       member_type = 'pocket'
  FROM profiles p
 WHERE om.profile_id = p.id
   AND p.pocket_id IS NOT NULL
   AND p.circle_id IS NULL              -- unambiguous: pocket only
   AND om.pocket_id IS DISTINCT FROM p.pocket_id;

UPDATE org_members om
   SET circle_id   = p.circle_id,
       pocket_id   = NULL,
       member_type = 'circle'
  FROM profiles p
 WHERE om.profile_id = p.id
   AND p.circle_id IS NOT NULL
   AND p.pocket_id IS NULL              -- unambiguous: circle only
   AND om.circle_id IS DISTINCT FROM p.circle_id;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- 3.1  The trigger is armed.
SELECT '3.1 sync trigger exists' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger WHERE tgname = 'profiles_sync_org_member_scope';

-- 3.2  ⚠️ THE ONE THAT MATTERS. No UNAMBIGUOUSLY placed account-holder may sit
--      on a roster that disagrees with their own profile. Expect 0.
SELECT '3.2 no roster row contradicts a single-scope profile' AS check,
       COUNT(*) AS drifted,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM org_members om
JOIN profiles p ON p.id = om.profile_id
WHERE (p.pocket_id IS NOT NULL AND p.circle_id IS NULL
       AND om.pocket_id IS DISTINCT FROM p.pocket_id)
   OR (p.circle_id IS NOT NULL AND p.pocket_id IS NULL
       AND om.circle_id IS DISTINCT FROM p.circle_id);

-- 3.2a ⚠️ FOR A PERSON TO DECIDE, NOT A PATCH. Profiles carrying BOTH a circle
--      and a pocket. Legitimate for a Pocket In-Charge, who belongs to the
--      circle their pocket sits in; a leftover for anybody else, because
--      `assign_role()` can never clear a scope once it is set. Not a failure —
--      a list to look at.
SELECT '3.2a profiles with both scopes' AS check,
       p.full_name, c.name AS circle, pk.name AS pocket,
       p.is_pocket_incharge, p.is_circle_incharge,
       CASE WHEN p.is_pocket_incharge THEN 'expected — pocket In-Charge'
            ELSE 'REVIEW — probably a leftover scope' END AS note
FROM profiles p
LEFT JOIN circles c  ON c.id  = p.circle_id
LEFT JOIN pockets pk ON pk.id = p.pocket_id
WHERE p.circle_id IS NOT NULL AND p.pocket_id IS NOT NULL
ORDER BY p.full_name;

-- 3.3  Accountless members were not touched. These are pocket members with no
--      app account (rule 20) and people promoted from a pocket into a circle.
SELECT '3.3 accountless members untouched' AS check,
       COUNT(*) AS without_a_profile
FROM org_members WHERE profile_id IS NULL;

-- 3.4  Who moved, and where to. Informational — run it to see the repair.
SELECT '3.4 roster after repair' AS check,
       om.full_name, om.member_type,
       c.name AS circle, pk.name AS pocket
FROM org_members om
LEFT JOIN circles c  ON c.id  = om.circle_id
LEFT JOIN pockets pk ON pk.id = om.pocket_id
WHERE om.profile_id IS NOT NULL
ORDER BY om.full_name;
