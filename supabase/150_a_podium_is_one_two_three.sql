-- 150 — STRICT PLACEMENT. A podium is 1 · 2 · 3, never 2 · 1 · 2.
--
-- Run AFTER 149. IDEMPOTENT.
--
-- ── WHAT WAS WRONG, AND HOW IT LOOKED ────────────────────────────────────────
--
-- Every board ranked with RANK(), so tied entities shared a position. Four
-- members level on a 29-day streak were all "2", and the podium rendered its
-- three plinths as
--
--     2  ·  1  ·  2
--
-- with the bronze plinth labelled 2. Owner, on seeing it: that is impossible to
-- represent as a podium, and it contradicted the medal rule — gold to first,
-- silver to second, bronze to third — because `award_member_medals` already
-- used ROW_NUMBER and handed bronze to somebody the board called joint-second.
--
-- ── THE DECISION ─────────────────────────────────────────────────────────────
--
-- Owner's ruling: medals represent strict UNIQUE placement, and ties in the
-- underlying score are resolved by deterministic tie-breakers so exactly one
-- entity occupies each of 1st, 2nd and 3rd.
--
--     primary      the board's score
--     tie-break    consistency
--     last resort  the entity's id — arbitrary, but STABLE
--
-- The last resort matters more than it looks. A tie-break that is not total
-- leaves the order up to the planner, which is free to return equal rows in a
-- different sequence on any call — so the podium would reshuffle between two
-- refreshes with no data change behind it, and the medal awarded at crowning
-- would not match the board anyone saw. An id is meaningless to a reader and
-- perfectly stable, which is exactly what the last tie-break has to be.
--
-- ⚠️ CONSISTENCY, FOR A MEMBER, IS `longest_streak`. The members board returns
-- `consistency` as a hardcoded 0 — there is no such measure for a person — so
-- the nearest real signal is the longest run they have ever held. Someone who
-- reached 40 days once and is on 29 today has been more consistent than
-- someone whose 29 is their best ever. `consistency` keeps returning 0 so the
-- client contract is untouched; this is the ORDER BY only.
--
-- ── ⚠️ THE ORDERING IS WRITTEN TWICE AND MUST NOT DRIFT ──────────────────────
--
-- §1 ranks the board a member reads; §3 awards the medals. They cannot share a
-- function: the board is SCOPED to the caller's circle (patch 139) while
-- medals are org-wide, so the same positions do not serve both. §5 therefore
-- PROVES they agree rather than trusting that two copies stayed identical.

BEGIN;

-- ── §1 · The members board ──────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.leaderboard_members()
RETURNS TABLE(rank_position integer, prev_rank_position integer,
              entity_id uuid, display_name text, avatar_url text,
              streak integer, consistency numeric,
              is_ranked boolean, is_mine boolean)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid()),
  ranked AS (
    SELECT
      -- ⚠️ ROW_NUMBER, NOT RANK — 150. Ties no longer share a position, so
      -- the podium is always 1 · 2 · 3. Keep this ORDER BY identical to the
      -- one in `award_member_medals`, or the medal contradicts the board.
      ROW_NUMBER() OVER (ORDER BY COALESCE(e.streak, 0)         DESC,
                                  COALESCE(e.longest_streak, 0) DESC,
                                  p.id)::int AS pos,
      p.id,
      p.full_name,
      p.avatar_url,
      COALESCE(e.streak, 0)::int AS streak,
      p.id = auth.uid() AS mine
    FROM profiles p
    LEFT JOIN member_engagement e
           ON e.entity_type = 'profile' AND e.entity_id = p.id
    WHERE p.is_active
      AND p.role <> 'guest'
      AND CASE
            WHEN (SELECT circle_id FROM me) IS NOT NULL
              THEN p.circle_id = (SELECT circle_id FROM me)
            ELSE TRUE
          END
  )
  SELECT r.pos, NULL::int, r.id, r.full_name, r.avatar_url,
         r.streak, 0::numeric, TRUE, r.mine
    FROM ranked r
   -- Exactly ten rows now, plus the reader if they fall outside them. Under
   -- RANK this could return more than ten — six people level on second were
   -- all second, and cutting at ten ROWS would have dropped some of them
   -- mid-tie. With strict placement there are no shared positions to split.
   WHERE r.pos <= 10 OR r.mine
   ORDER BY r.pos;
$fn$;

-- ── §2 · The circle and pocket snapshots ────────────────────────────────────
--
-- Only the two window functions change. Everything else is 149's body,
-- carried forward verbatim — including the year-boundary block, which 124 and
-- 149 both had to restore after an earlier patch dropped it.
CREATE OR REPLACE FUNCTION public.leaderboard_build_snapshot()
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
SET "TimeZone" TO 'UTC'
AS $fn$
DECLARE
  v_year      INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index     INT  := leaderboard_period_index(CURRENT_DATE);
  v_season    UUID;
  v_prev      UUID;
  v_prev_year INT;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  SELECT year INTO v_prev_year FROM leaderboard_seasons WHERE id = v_prev;

  INSERT INTO leaderboard_seasons (year, period_index, opens_on)
  VALUES (v_year, v_index, leaderboard_period_start(v_year, v_index))
  ON CONFLICT (year, period_index) DO NOTHING
  RETURNING id INTO v_season;

  IF v_season IS NULL THEN
    SELECT id INTO v_season FROM leaderboard_seasons
     WHERE year = v_year AND period_index = v_index;
    RETURN v_season;
  END IF;

  -- ⚠️ 124 + 149, THE YEAR BOUNDARY. Both must be carried forward together.
  IF v_prev_year IS NOT NULL AND v_prev_year < v_year THEN
    PERFORM confer_circle_champion_title(v_prev_year);
    PERFORM announce_year_in_review(v_prev_year);
  END IF;

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members)
  SELECT
    v_season, 'circle', NULL, s.circle_id,
    -- 150: strict placement. `is_ranked` first so an unranked circle can never
    -- outrank a ranked one; then score, then consistency, then the id as the
    -- stable last resort.
    ROW_NUMBER() OVER (ORDER BY s.is_ranked DESC, s.score DESC,
                                s.consistency DESC, s.circle_id)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'circle'
        AND ls.entity_id = s.circle_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM profiles pr
      WHERE pr.circle_id = s.circle_id AND pr.is_active)
  FROM leaderboard_circle_scores(v_year) s;

  PERFORM award_circle_leaderboard_achievements(v_season);
  PERFORM award_member_medals(v_season);

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members)
  SELECT
    v_season, 'pocket', NULL, s.pocket_id,
    ROW_NUMBER() OVER (ORDER BY s.is_ranked DESC, s.score DESC,
                                s.consistency DESC, s.pocket_id)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'pocket'
        AND ls.entity_id = s.pocket_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM org_members om
      WHERE om.pocket_id = s.pocket_id
        AND om.member_type = 'pocket' AND om.is_active)
  FROM leaderboard_pocket_scores(v_year) s;

  RETURN v_season;
END;
$fn$;

-- ── §3 · The medals ─────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.award_member_medals(p_season uuid)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  INSERT INTO member_medals (profile_id, season_id, rank_position)
  SELECT r.id, p_season, r.pos
  FROM (
    SELECT p.id,
           -- ⚠️ THIS ORDER BY IS §1's, WORD FOR WORD. It was `streak DESC,
           -- full_name` — a different tie-break from the board's — so on a tie
           -- the medal could go to a different person from the one standing on
           -- the plinth. §5 proves the two agree rather than trusting them to.
           ROW_NUMBER() OVER (ORDER BY COALESCE(e.streak, 0)         DESC,
                                       COALESCE(e.longest_streak, 0) DESC,
                                       p.id)::int AS pos,
           COALESCE(e.streak, 0) AS streak
      FROM profiles p
      LEFT JOIN member_engagement e
             ON e.entity_type = 'profile' AND e.entity_id = p.id
     WHERE p.is_active AND p.role <> 'guest'
  ) r
  -- ⚠️ A STREAK OF ZERO IS NOT A PODIUM. On a quiet org the third row might be
  -- somebody who has attended nothing; bronze for that is worse than no
  -- bronze, and a profile keeps its medal for ever.
  WHERE r.pos <= 3 AND r.streak > 0
  ON CONFLICT (profile_id, season_id) DO NOTHING;
$fn$;

-- ── §4 · Standings already written with RANK ────────────────────────────────
--
-- The live board reads a stored snapshot, so §2 alone would leave today's
-- circles and pockets sharing positions until the next period opened. This
-- makes the EXISTING rows unique without reordering them: the recorded
-- position leads, so nobody moves past anybody, and the tie-break only decides
-- who is first among equals.
--
-- `score` is not stored, which is why this orders on rank_position rather than
-- recomputing — recomputing a past period from today's data would rewrite
-- history rather than repair its presentation.
WITH strict AS (
  SELECT id,
         ROW_NUMBER() OVER (PARTITION BY season_id, board
                                ORDER BY is_ranked DESC, rank_position,
                                         consistency DESC, entity_id)::int AS pos
    FROM leaderboard_standings
)
UPDATE leaderboard_standings ls
   SET rank_position = strict.pos
  FROM strict
 WHERE strict.id = ls.id
   AND ls.rank_position IS DISTINCT FROM strict.pos;

-- ── §4b · Medals already awarded under the old tie-break ────────────────────
--
-- The medals for the CURRENT season were computed with `streak DESC,
-- full_name` — a different tie-break from the board's new one — so among five
-- members level on 29 the bronze went to the alphabetically third rather than
-- the third on the podium. Leaving them is the same contradiction this patch
-- exists to remove, read from the other end.
--
-- ⚠️ ONLY THE MOST RECENT SEASON. A closed season's medals were computed
-- against the engagement figures of its own time; recomputing one from today's
-- data would not correct history, it would overwrite it. The current season
-- has not been crowned — its board is still moving — so aligning it takes
-- nothing away from anybody.
DELETE FROM member_medals
 WHERE season_id = (SELECT id FROM leaderboard_seasons
                     ORDER BY year DESC, period_index DESC LIMIT 1);

SELECT award_member_medals(
  (SELECT id FROM leaderboard_seasons
    ORDER BY year DESC, period_index DESC LIMIT 1));

-- ── §5 · Proof ──────────────────────────────────────────────────────────────
DO $verify$
DECLARE
  v_dupes    INT;
  v_board    UUID[];
  v_medals   UUID[];
  v_season   UUID;
  v_top      INT;
BEGIN
  -- (a) No board, in any season, may have two entities on one position.
  SELECT COUNT(*) INTO v_dupes FROM (
    SELECT season_id, board, rank_position
      FROM leaderboard_standings
     GROUP BY season_id, board, rank_position
    HAVING COUNT(*) > 1
  ) d;
  IF v_dupes = 0 THEN
    RAISE NOTICE 'OK   §5a every stored board is strictly placed';
  ELSE
    RAISE NOTICE 'FAIL §5a % positions are still shared', v_dupes;
  END IF;

  -- (b) Positions run 1..n with no gaps — a podium with no 2nd is as broken
  --     as one with two of them.
  SELECT COUNT(*) INTO v_dupes FROM (
    SELECT season_id, board
      FROM leaderboard_standings
     GROUP BY season_id, board
    HAVING MAX(rank_position) <> COUNT(*)
  ) g;
  IF v_dupes = 0 THEN
    RAISE NOTICE 'OK   §5b positions run 1..n with no gaps';
  ELSE
    RAISE NOTICE 'FAIL §5b % boards have a gap or an overshoot', v_dupes;
  END IF;

  -- (c) ⚠️ THE ONE THAT MATTERS: the medal order and the board order are two
  --     copies of one ORDER BY, and this is what catches them drifting. The
  --     board is compared org-wide, which is what a reader with no circle
  --     sees and what the medals are computed over.
  SELECT ARRAY(
    SELECT p.id FROM profiles p
    LEFT JOIN member_engagement e
           ON e.entity_type = 'profile' AND e.entity_id = p.id
     WHERE p.is_active AND p.role <> 'guest'
     ORDER BY COALESCE(e.streak, 0) DESC,
              COALESCE(e.longest_streak, 0) DESC, p.id
     LIMIT 3
  ) INTO v_board;

  SELECT id INTO v_season FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  IF v_season IS NOT NULL THEN
    -- Reads only. §4b did the awarding; a verification that writes the thing
    -- it is about to check is the shape of check this project has shipped
    -- three times and had to fix three times.
    SELECT ARRAY(
      SELECT profile_id FROM member_medals
       WHERE season_id = v_season ORDER BY rank_position
    ) INTO v_medals;

    SELECT COUNT(*) INTO v_top FROM (
      SELECT 1 FROM profiles p
      LEFT JOIN member_engagement e
             ON e.entity_type = 'profile' AND e.entity_id = p.id
       WHERE p.is_active AND p.role <> 'guest' AND COALESCE(e.streak, 0) > 0
       LIMIT 3
    ) t;

    IF v_medals = v_board[1:v_top] THEN
      RAISE NOTICE 'OK   §5c the medals name exactly the podium (% of 3)', v_top;
    ELSE
      RAISE NOTICE 'FAIL §5c medals % do not match the board %',
                   v_medals, v_board[1:v_top];
    END IF;
  END IF;
END;
$verify$;

COMMIT;
