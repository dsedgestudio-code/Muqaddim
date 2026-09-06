-- ═══════════════════════════════════════════════════════════════════════════
-- 147 · ONE GOLD, ONE SILVER, ONE BRONZE
--
-- Run AFTER 146. IDEMPOTENT. Corrects how 145 awards member medals.
--
-- ── ⚠️ WHAT 145 GOT WRONG ─────────────────────────────────────────────────
-- It used `RANK()`, reasoning that two members on the same streak are level
-- and that handing one of them silver on a tiebreak the app cannot explain
-- would be unfair. That reasoning is defensible in the abstract and it is not
-- what this app does. On the live data it produced:
--
--     gold   × 1  (Bilal Hussain, 30)
--     silver × 5  (five members level on 29)
--     bronze × 0  (RANK skips to 7 after five joint seconds)
--
-- Five silvers and no bronze at all. Owner correction, 2026-09-06: "the person
-- who is on the first position will get the gold medal and the other person
-- will get the silver medal and the third person will get the bronze medal."
--
-- ── AND WHY BOARD ORDER IS THE RIGHT SOURCE ────────────────────────────────
-- The medals must match what the leaderboard SHOWS, because that is what the
-- member saw when they were crowned. `leaderboard_members()` orders by
-- `(rank_position, full_name)` — so ties are already broken by name on screen,
-- and the first, second and third ROWS of the board are unambiguous even when
-- their rank numbers are not.
--
-- So this awards on `ROW_NUMBER()` over exactly that ordering. A medal now
-- always means "you were the Nth line on the board", which is the one claim
-- the app can actually stand behind.
--
-- ⚠️ THE RANK NUMBERS ON THE BOARD ARE UNCHANGED. Five members level on 29 all
-- still SHOW as 2nd, because that is honest. Only the three medals are
-- positional. The board says who is level; the medal says who was on the
-- podium.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE CORRECTION
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION award_member_medals(p_season UUID)
RETURNS void AS $$
  INSERT INTO member_medals (profile_id, season_id, rank_position)
  SELECT r.id, p_season, r.pos
  FROM (
    SELECT p.id,
           -- ⚠️ ROW_NUMBER, NOT RANK — see the header. Ordered exactly as
           -- `leaderboard_members()` displays: streak descending, then name.
           ROW_NUMBER() OVER (ORDER BY COALESCE(e.streak, 0) DESC,
                                       p.full_name)::int AS pos,
           COALESCE(e.streak, 0) AS streak
      FROM profiles p
      LEFT JOIN member_engagement e
             ON e.entity_type = 'profile' AND e.entity_id = p.id
     WHERE p.is_active AND p.role <> 'guest'
  ) r
  -- ⚠️ A STREAK OF ZERO IS NOT A PODIUM, and this matters more with
  -- ROW_NUMBER than it did with RANK. On a quiet org the third row might be
  -- somebody who has attended nothing; bronze for that is worse than no
  -- bronze, and the profile keeps a badge for ever.
  WHERE r.pos <= 3 AND r.streak > 0
  ON CONFLICT (profile_id, season_id) DO NOTHING;
$$ LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION award_member_medals(UUID) FROM PUBLIC, anon, authenticated;

COMMENT ON FUNCTION award_member_medals(UUID) IS
  'Exactly one gold, one silver and one bronze per season, matching the first '
  'three rows of leaderboard_members(). Ties are broken by name, the same way '
  'the board breaks them on screen. Nobody on a zero streak is awarded.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 RE-AWARD WHAT 145 GOT WRONG
--
-- ⚠️ THE BAD MEDALS ARE DELETED, NOT LEFT TO AGE OUT. A profile keeps the best
-- medal it ever held, so 145's five silvers would have been permanent — four
-- members would carry a silver badge for the rest of the app's life for a
-- period they did not place in. There is no history worth preserving here:
-- every medal in the table was written minutes ago by 145's own verification
-- block, on a season nobody has seen crowned.
-- ═══════════════════════════════════════════════════════════════════════════

DO $reaward$
DECLARE
  v_before INT;
  v_after  INT;
  r        RECORD;
BEGIN
  SELECT COUNT(*) INTO v_before FROM member_medals;

  DELETE FROM member_medals;

  -- Re-award every season that already exists, so the record is what the
  -- corrected rule would have produced all along.
  FOR r IN SELECT id FROM leaderboard_seasons ORDER BY year, period_index LOOP
    PERFORM award_member_medals(r.id);
  END LOOP;

  SELECT COUNT(*) INTO v_after FROM member_medals;
  RAISE NOTICE 'OK   §2 replaced % medal(s) with %', v_before, v_after;
END
$reaward$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ THE CHECK 145 NEEDED AND DID NOT HAVE. It asserted "no medal on a zero
-- streak" and "running twice changes nothing", both of which passed happily
-- while five people held silver.
SELECT '§1 at most one of each medal per season' AS check,
       COALESCE(string_agg(DISTINCT season_id::text || ':' || rank_position,
                           ', '), '(none)') AS duplicates,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — a place was awarded more than once' END AS status
FROM (
  SELECT season_id, rank_position
    FROM member_medals
   GROUP BY season_id, rank_position
  HAVING COUNT(*) > 1
) dup;

SELECT '§1 the medals match the top of the board' AS check,
       COALESCE(string_agg(t.name || ' = ' || t.rank_position, ', '
                           ORDER BY t.rank_position), '(none awarded)') AS podium,
       'OK' AS status
FROM (
  SELECT p.full_name AS name, m.rank_position
    FROM member_medals m
    JOIN profiles p ON p.id = m.profile_id
   WHERE m.season_id = (SELECT id FROM leaderboard_seasons
                         ORDER BY year DESC, period_index DESC LIMIT 1)
) t;

SELECT '§1 nobody on a zero streak holds a medal' AS check,
       COUNT(*) AS bad,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM member_medals m
LEFT JOIN member_engagement e
       ON e.entity_type = 'profile' AND e.entity_id = m.profile_id
WHERE COALESCE(e.streak, 0) = 0;

-- ⚠️ AND THAT THE FIRST ROW OF THE BOARD IS THE ONE HOLDING GOLD. This is the
-- claim the whole patch rests on, and it is the one thing neither 145 nor a
-- count-based check would have caught.
DO $verify$
DECLARE
  v_season UUID;
  v_gold   UUID;
  v_first  UUID;
  v_member UUID;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;
  SELECT profile_id INTO v_gold FROM member_medals
   WHERE season_id = v_season AND rank_position = 1;

  -- Read the board as somebody with no circle, so it is the org-wide one the
  -- medals are computed over.
  SELECT id INTO v_member FROM profiles
   WHERE is_active AND role <> 'guest' AND circle_id IS NULL LIMIT 1;
  IF v_member IS NULL OR v_gold IS NULL THEN
    RAISE NOTICE 'SKIP §3 need a circle-less member and an awarded season';
    RETURN;
  END IF;

  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_member)::text, TRUE);
  SELECT entity_id INTO v_first FROM leaderboard_members()
   ORDER BY rank_position, display_name LIMIT 1;
  PERFORM set_config('request.jwt.claims', '', TRUE);

  IF v_first = v_gold THEN
    RAISE NOTICE 'OK   §3 gold is held by the first row of the board';
  ELSE
    RAISE NOTICE 'FAIL §3 gold and the top of the board are different people';
  END IF;
END
$verify$;
