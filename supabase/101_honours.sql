-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 101 · THE HONOURS SYSTEM, FINISHED
--
-- Three things:
--   §1  Aanat badges REMOVED. The owner's call, and the right one.
--   §2  `phase` — what a badge is FOR changes as a member goes on.
--   §3  Library awards, so the book badges are actually reachable.
--
-- ── §1 IS A DELETION, AND IT IS THE MOST IMPORTANT PART ───────────────────
-- 99z added two Aanat badges. They are wrong on two counts, and the owner named
-- the better reason:
--
--   * FINANCE IS A TAX COLLECTOR. Contributing is an obligation, not an
--     accomplishment. Congratulating somebody for meeting one cheapens the
--     obligation and flatters the wrong thing.
--   * They were also unawardable. `finance_members` and `finance_muawineen`
--     are name-only lists keyed by `(roofka_id, name)` with NO link to
--     `profiles`, so nothing can tell which app account a contributor is.
--     Building that link would have been real work in service of a badge that
--     should not exist.
--
-- Removed rather than left dormant. A badge nothing can award is exactly the
-- "built at both ends, connected at neither" failure this project keeps
-- finding, and shipping one knowingly would be worse than having found it.
--
-- Run AFTER 100_close_badge_writes.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §4.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. Remove the Aanat badges ────────────────────────────────────────────
-- Awards first: `member_achievements.achievement_id` is a real FK, so deleting
-- the catalogue row while an award points at it would fail. In practice
-- nothing has been awarded — no path existed — but a patch that only works on
-- an empty table is a patch that fails the one time it matters.

DELETE FROM member_achievements
 WHERE achievement_id IN
   (SELECT id FROM achievements WHERE code IN ('aanat_3', 'aanat_12'));

DELETE FROM achievements WHERE code IN ('aanat_3', 'aanat_12');

-- And close the category, so the next person cannot add one back without
-- deciding to.
ALTER TABLE achievements DROP CONSTRAINT IF EXISTS achievements_category_check;
ALTER TABLE achievements ADD CONSTRAINT achievements_category_check
  CHECK (category IN ('belonging', 'programme', 'prayer', 'library',
                      'standing'));


-- ── §2. What a badge is FOR ────────────────────────────────────────────────
--
-- Not a tone dial — three different JOBS, and the wording follows from the job
-- rather than being set independently:
--
--   engagement  come back tomorrow. Frequent, easy, asking nothing of anyone's
--               beliefs. A habit badge that reads like one.
--   knowledge   teach something. The badge CARRIES the lesson, so nobody is
--               lectured — they are told why the thing they already did
--               matters. Nobody opens an app to be taught; everybody opens one
--               to collect what they earned.
--   character   name who they became. Rare, weighted, describing a person
--               rather than a count.
--
-- ⚠️ THE PHASE ADVANCES ON DAYS SOMEBODY SHOWED UP, NEVER ON THE CALENDAR.
-- Someone who vanishes for three months and comes back is a beginner again;
-- greeting them as a veteran is the app talking to somebody who is not in the
-- room. That rule lives in the client, which is the only place that knows what
-- a member has actually seen — this column only says which phase a badge
-- BELONGS to.

ALTER TABLE achievements
  ADD COLUMN IF NOT EXISTS phase TEXT NOT NULL DEFAULT 'engagement'
    CHECK (phase IN ('engagement', 'knowledge', 'character'));

UPDATE achievements SET phase = CASE
  -- First steps of any kind. Cheap, quick, and proof the thing responds to you.
  WHEN code IN ('first_program', 'prayer_first', 'books_1',
                'joined_circle', 'streak_3')        THEN 'engagement'
  -- The middle stretch, where the description does the teaching.
  WHEN code IN ('streak_10', 'prayer_7', 'prayer_30',
                'books_10', 'prayer_fajr_14')       THEN 'knowledge'
  -- Rare enough to mean something about the person.
  ELSE 'character'
END;

-- The middle phase earns its name or it is just a label. These descriptions
-- carry the reason, not the rule.
UPDATE achievements SET description =
  'Ten gatherings without missing one. Consistency is the part almost nobody '
  'manages, which is why it is the part that counts.'
 WHERE code = 'streak_10';

UPDATE achievements SET description =
  'A full week with all five logged. The Prophet ﷺ was asked which deed is '
  'most beloved to Allah, and said: the one done consistently, even if small.'
 WHERE code = 'prayer_7';

UPDATE achievements SET description =
  'Thirty days without a gap. A habit is not what you do once — it is what you '
  'no longer decide about.'
 WHERE code = 'prayer_30';


-- ── §3. Library awards ─────────────────────────────────────────────────────
--
-- The book badges were in the catalogue with nothing to grant them. This is
-- the path, and it counts RETURNED loans only: taking a book out is an
-- intention, bringing it back is the act.
--
-- `borrower_type = 'profile'` matters — `book_loans` is polymorphic and an
-- `org_member` borrower has no app account to award anything to.
CREATE OR REPLACE FUNCTION award_library_achievements()
RETURNS VOID AS $$
DECLARE
  v_me       UUID := auth.uid();
  v_returned INT;
  v_ontime   INT;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT COUNT(*),
         -- A loan with no due date cannot be late, so it counts as on time.
         COUNT(*) FILTER (WHERE due_date IS NULL OR returned_at <= due_date)
    INTO v_returned, v_ontime
    FROM book_loans
   WHERE borrower_type = 'profile'
     AND borrower_id = v_me
     AND is_returned;

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', v_me, a.id
  FROM achievements a
  WHERE (a.code = 'books_1'  AND v_returned >= 1)
     -- Bookworm says "every one of them on time", so it checks that.
     OR (a.code = 'books_10' AND v_returned >= 10 AND v_ontime >= 10)
     OR (a.code = 'books_25' AND v_returned >= 25)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_library_achievements() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION award_library_achievements() TO authenticated;


-- ── §3a. One call the client can make ──────────────────────────────────────
-- The Honours screen should not have to know which award routines exist, and
-- adding a track later should not mean editing Dart. One entry point.
CREATE OR REPLACE FUNCTION refresh_my_achievements()
RETURNS VOID AS $$
BEGIN
  PERFORM award_prayer_achievements();
  PERFORM award_library_achievements();
  -- Attendance badges are granted by `recalculate_engagement()` on every
  -- attendance insert, so they are already current and nothing is called here.
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION refresh_my_achievements() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION refresh_my_achievements() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'aanat badges are gone' AS check,
       COUNT(*) AS remaining,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — an unawardable badge is still listed' END AS status
FROM achievements WHERE category = 'aanat' OR code LIKE 'aanat%';

SELECT 'phase column' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'achievements'
  AND column_name = 'phase';

-- Every badge must be reachable by SOME award path, or it is decoration. This
-- lists the codes no function mentions — the check this project keeps failing
-- in other forms.
SELECT 'every badge has an award path' AS check,
       COALESCE(string_agg(a.code, ', ' ORDER BY a.code), '(none)') AS orphans,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — these can never be earned' END AS status
FROM achievements a
WHERE a.category <> 'standing'
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
     WHERE p.proname IN ('award_prayer_achievements',
                         'award_library_achievements',
                         'recalculate_engagement',
                         'award_achievement')
       AND p.prosrc LIKE '%' || a.code || '%');

SELECT 'all three award paths exist' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('award_prayer_achievements', 'award_library_achievements',
                  'refresh_my_achievements');

-- Still no client write path — 100 closed it and nothing here reopens it.
SELECT 'awards remain server-side' AS check,
       COUNT(*) AS write_policies,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid = 'member_achievements'::regclass AND polcmd <> 'r';

SELECT 'catalogue by phase' AS check,
       phase, category, COUNT(*) AS badges, 'INFO' AS status
FROM achievements GROUP BY phase, category ORDER BY 2, 3;
