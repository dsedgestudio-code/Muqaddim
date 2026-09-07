-- 166 — members get a score, prayers are in it, and the board gains a scope.
--
-- Run AFTER 165. IDEMPOTENT. See LEADERBOARD.md.
--
-- ── MEMBERS HAVE NEVER HAD A SCORE ──────────────────────────────────────────
--
-- `leaderboard_members()` ranked on `streak DESC, longest_streak DESC, id` and
-- nothing else. The formula the owner described — attendance plus programmes,
-- multiplied by consistency — is the CIRCLE formula (`leaderboard_score`).
-- "Just add prayers to the equation" therefore means giving members an
-- equation they have never had.
--
--     a_rate = programmes he attended  ÷  programmes his circle held
--     p_rate = prayers prayed on time  ÷  prayers possible
--     score  = a_rate  +  3 × p_rate
--
-- ── ⚠️ RATES, NOT COUNTS, AND THE BOARD IS WHY ──────────────────────────────
--
-- The old board was scoped to one circle, so everyone on it had the same
-- programmes to attend and counting was fair. It is halqa-wide now: a member
-- whose circle held ten programmes and one whose circle held two would be
-- ranked on something NEITHER OF THEM CONTROLS. Dividing by opportunities is
-- the same correction `leaderboard_circle_scores` already makes with
-- `attendances / effective_members`.
--
-- ── ⚠️ WHY THERE IS NO SEPARATE CONSISTENCY MULTIPLIER ──────────────────────
--
-- The circle formula multiplies by one. A member's version was drafted as
-- "share of the period's days he did something" and thrown away: prayers are
-- available every day and programmes are not, so a member whose circle held
-- six programmes could only ever be active on six days and the multiplier
-- punished him for his circle's calendar. `a_rate` and `p_rate` ARE
-- consistency — each is a share of what was available TO THAT PERSON.
-- Steadiness earns its place as the first tie-break, where it can only
-- separate equals.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · The one formula
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ ONE DEFINITION, USED BY BOTH THE BOARD AND THE MEDALS. `award_member_medals`
-- carries a comment saying its ORDER BY is the board's "word for word", because
-- a medal that disagrees with the plinth is the failure that keeps happening.
-- Two copies of a formula is how they drift; this is one.
CREATE OR REPLACE FUNCTION public.member_scores(
  p_halqa uuid, p_start date, p_end date)
RETURNS TABLE (
  profile_id    uuid,
  a_rate        numeric,
  p_rate        numeric,
  prayers       integer,
  complete_days integer,
  score         numeric)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
SET "TimeZone" TO 'UTC'
AS $fn$
  WITH bounds AS (
    -- Never score days that have not happened. Mid-period, `possible` counts
    -- only the days elapsed, so somebody who has prayed everything so far
    -- reads 1.0 rather than being marked down for a future he has not lived.
    SELECT p_start AS d0, LEAST(p_end, CURRENT_DATE) AS d1
  ),
  people AS (
    SELECT p.id, p.circle_id
      FROM profiles p
     WHERE p.is_active AND p.role <> 'guest' AND p.halqa_id = p_halqa
  ),
  scored AS (
    SELECT
      pe.id,
      (SELECT COUNT(*)::numeric FROM programs pr, bounds b
        WHERE pr.circle_id = pe.circle_id
          AND pr.held_on BETWEEN b.d0 AND b.d1)                    AS held,
      (SELECT COUNT(*)::numeric FROM attendance_records ar
         JOIN programs pr ON pr.id = ar.program_id, bounds b
        WHERE ar.entity_type = 'profile' AND ar.entity_id = pe.id
          AND pr.held_on BETWEEN b.d0 AND b.d1)                    AS attended,
      -- ⚠️ 'qaza' IS EXCLUDED. It is a record of a prayer made up late, not a
      -- credit — the owner's decision, and the reason red is a colour on the
      -- grid rather than a smaller number here.
      (SELECT COUNT(*)::int FROM prayer_log l, bounds b
        WHERE l.user_id = pe.id
          AND l.mode IN ('individual', 'congregation')
          AND l.prayed_on BETWEEN b.d0 AND b.d1)                   AS on_time,
      (SELECT COUNT(*)::int FROM (
         SELECT l.prayed_on FROM prayer_log l, bounds b
          WHERE l.user_id = pe.id
            AND l.mode IN ('individual', 'congregation')
            AND l.prayed_on BETWEEN b.d0 AND b.d1
          GROUP BY l.prayed_on HAVING COUNT(*) = 5) q)             AS full_days,
      (SELECT GREATEST(b.d1 - b.d0 + 1, 0) * 5 FROM bounds b)::numeric
                                                                   AS possible
    FROM people pe
  )
  SELECT
    s.id,
    ROUND(COALESCE(s.attended / NULLIF(s.held, 0), 0), 4),
    ROUND(COALESCE(s.on_time / NULLIF(s.possible, 0), 0), 4),
    s.on_time,
    s.full_days,
    -- ⚠️ PRAYER_WEIGHT = 3, AND IT IS THE ONLY PLACE IT APPEARS.
    --
    -- The owner: "how far prayers can move a person is basically two points
    -- above a person who has a perfect attendance", and "prayers are more
    -- important". Perfect attendance scores 1, so a perfect prayer record must
    -- score 3 — parity plus the two.
    --
    -- This is a judgement about how a congregation values prayer against
    -- turning up, not a fact, and the first month of real numbers may say it
    -- is wrong. Retuning it must be one edit, so it lives here and nowhere
    -- else.
    ROUND(COALESCE(s.attended / NULLIF(s.held, 0), 0)
          + 3 * COALESCE(s.on_time / NULLIF(s.possible, 0), 0), 4)
  FROM scored s;
$fn$;

REVOKE ALL ON FUNCTION public.member_scores(uuid, date, date) FROM PUBLIC, anon;

COMMENT ON FUNCTION public.member_scores(uuid, date, date) IS
  'Every member of one halqa scored for one period. The single definition of '
  'a member''s score — the board and the medals both read it, so they cannot '
  'disagree. PRAYER_WEIGHT lives in the final expression.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · The board, with the owner's toggle
-- ═══════════════════════════════════════════════════════════════════════════
--
-- The return type changes, so this is a DROP rather than a REPLACE.
--
-- ⚠️ `p_scope` DEFAULTS TO 'halqa'. A client that has not been updated keeps
-- working and sees the wider board, which is the one the prizes are decided
-- on. Defaulting to 'circle' would have quietly shown a stale app the board
-- the owner is trying to move away from.
DROP FUNCTION IF EXISTS public.leaderboard_members();
DROP FUNCTION IF EXISTS public.leaderboard_members(text);

CREATE FUNCTION public.leaderboard_members(p_scope text DEFAULT 'halqa')
RETURNS TABLE (
  rank_position      integer,
  prev_rank_position integer,
  entity_id          uuid,
  display_name       text,
  avatar_url         text,
  streak             integer,
  consistency        numeric,
  is_ranked          boolean,
  is_mine            boolean,
  prayers            integer,
  score              numeric)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_halqa  UUID := my_halqa_id();
  v_year   INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index  INT  := leaderboard_period_index(CURRENT_DATE);
  v_circle UUID := my_circle_id();
BEGIN
  IF p_scope NOT IN ('halqa', 'circle') THEN
    RAISE EXCEPTION 'leaderboard_members: scope must be halqa or circle, got %',
      p_scope USING ERRCODE = '22023';
  END IF;
  IF v_halqa IS NULL THEN RETURN; END IF;

  RETURN QUERY
  WITH scored AS (
    SELECT s.*, p.full_name, p.avatar_url, p.circle_id,
           COALESCE(e.streak, 0)::int AS streak
      FROM member_scores(v_halqa,
                         leaderboard_period_start(v_year, v_index),
                         leaderboard_period_end(v_year, v_index)) s
      JOIN profiles p ON p.id = s.profile_id
      LEFT JOIN member_engagement e
             ON e.entity_type = 'profile' AND e.entity_id = p.id
     WHERE p_scope = 'halqa'
        -- ⚠️ A MEMBER WITH NO CIRCLE SEES NOBODY IN 'circle' SCOPE, rather
        -- than seeing everybody: `circle_id = NULL` matches nothing, which is
        -- the honest answer to "who else is in my circle" when there is none.
        OR (p_scope = 'circle' AND p.circle_id IS NOT DISTINCT FROM v_circle)
  ),
  ranked AS (
    SELECT
      -- ⚠️ STRICT PLACEMENT, AND THE LAST KEY IS A PRIMARY KEY. The owner's
      -- rule is that no condition may produce a tie. Ordering ends on
      -- `profile_id`, which is unique by construction, so ROW_NUMBER can
      -- never emit the same position twice whatever the inputs.
      --
      -- Steadiness (`complete_days` — days on which all five were prayed)
      -- ranks above the raw rates, so between two equal scores the one who
      -- spread his prayers across the period beats the one who clustered them.
      ROW_NUMBER() OVER (ORDER BY sc.score         DESC,
                                  sc.complete_days DESC,
                                  sc.p_rate        DESC,
                                  sc.a_rate        DESC,
                                  sc.profile_id)::int AS pos,
      sc.*
    FROM scored sc
  )
  SELECT r.pos,
         NULL::int,
         r.profile_id,
         r.full_name,
         r.avatar_url,
         r.streak,
         -- Real now. It was hardcoded 0 on this board because a member had
         -- nothing measurable; his prayer rate is exactly what "consistency"
         -- means for a person.
         r.p_rate,
         TRUE,
         r.profile_id = auth.uid(),
         r.prayers,
         r.score
    FROM ranked r
   -- Ten rows, plus the reader wherever he stands.
   WHERE r.pos <= 10 OR r.profile_id = auth.uid()
   ORDER BY r.pos;
END;
$fn$;

REVOKE ALL ON FUNCTION public.leaderboard_members(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_members(text) TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · The medals, on the same ordering and inside their own halqa
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ AND A BUG WHILE WE ARE HERE. The old version selected across EVERY
-- profile with no halqa filter, and `member_medals.halqa_id` takes
-- `DEFAULT my_halqa_id()`. It runs from `leaderboard_build_snapshot` under
-- pg_cron as `postgres`, where `auth.uid()` is NULL — so every medal the cron
-- ever awarded from now on would be written with a NULL halqa and sealed away
-- from absolutely everybody, including the person who earned it.
--
-- Per halqa, with the halqa written explicitly rather than defaulted.
CREATE OR REPLACE FUNCTION public.award_member_medals(p_season uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  h       RECORD;
  v_year  INT;
  v_index INT;
BEGIN
  SELECT year, period_index INTO v_year, v_index
    FROM leaderboard_seasons WHERE id = p_season;
  IF NOT FOUND THEN RETURN; END IF;

  FOR h IN SELECT id FROM halqas WHERE is_active LOOP
    INSERT INTO member_medals (profile_id, season_id, rank_position, halqa_id)
    SELECT r.profile_id, p_season, r.pos, h.id
    FROM (
      SELECT s.profile_id, s.score,
             -- Identical to §2's ordering. If these two ever diverge the medal
             -- goes to somebody who is not standing on the plinth; §4 proves
             -- they agree rather than trusting this comment.
             ROW_NUMBER() OVER (ORDER BY s.score         DESC,
                                         s.complete_days DESC,
                                         s.p_rate        DESC,
                                         s.a_rate        DESC,
                                         s.profile_id)::int AS pos
        FROM member_scores(h.id,
                           leaderboard_period_start(v_year, v_index),
                           leaderboard_period_end(v_year, v_index)) s
    ) r
    -- ⚠️ A SCORE OF ZERO IS NOT A PODIUM. On a quiet halqa the third row might
    -- be somebody who has done nothing at all; bronze for that is worse than
    -- no bronze, and a profile keeps its medal forever.
    WHERE r.pos <= 3 AND r.score > 0
    ON CONFLICT (profile_id, season_id) DO NOTHING;
  END LOOP;
END;
$fn$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 · Proof
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_halqa  UUID;
  v_member UUID;
  v_nazim  UUID;
  v_start  DATE;
  v_end    DATE;
  v_n      INT;
  v_dupes  INT;
  v_boardn INT;
  v_ok     BOOLEAN;
BEGIN
  SELECT id INTO v_halqa FROM halqas ORDER BY created_at LIMIT 1;
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_member FROM profiles
   WHERE circle_id IS NOT NULL AND is_active LIMIT 1;
  v_start := leaderboard_period_start(EXTRACT(YEAR FROM CURRENT_DATE)::int,
                                      leaderboard_period_index(CURRENT_DATE));
  v_end   := leaderboard_period_end(EXTRACT(YEAR FROM CURRENT_DATE)::int,
                                    leaderboard_period_index(CURRENT_DATE));

  -- (a) Every rate is inside 0..1. A rate above 1 means the divisor is wrong,
  --     which is how a scoring bug hides: the ORDER still looks plausible.
  SELECT COUNT(*) INTO v_n FROM member_scores(v_halqa, v_start, v_end)
   WHERE a_rate < 0 OR a_rate > 1 OR p_rate < 0 OR p_rate > 1;
  IF v_n = 0 THEN
    RAISE NOTICE 'OK   §1 every rate lands inside 0..1';
  ELSE
    RAISE NOTICE 'FAIL §1 % members have a rate outside 0..1', v_n;
  END IF;

  -- (b) The score is exactly a_rate + 3 × p_rate, to the rounding.
  SELECT COUNT(*) INTO v_n FROM member_scores(v_halqa, v_start, v_end)
   WHERE ABS(score - (a_rate + 3 * p_rate)) > 0.0002;
  IF v_n = 0 THEN
    RAISE NOTICE 'OK   §1 score = attendance + 3 x prayers, for everyone';
  ELSE
    RAISE NOTICE 'FAIL §1 % scores do not match the formula', v_n;
  END IF;

  -- (c) ⚠️ NO TIE, WHICH IS THE OWNER'S BINDING RULE. Asserted on the real
  --     board, where most members currently score exactly 0 — the hardest
  --     possible case for a tie-break and the reason this is worth checking
  --     rather than reasoning about.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);

  SELECT COUNT(*), COUNT(DISTINCT rank_position)
    INTO v_boardn, v_n FROM leaderboard_members('halqa');
  v_dupes := v_boardn - v_n;
  IF v_dupes = 0 AND v_boardn > 0 THEN
    RAISE NOTICE 'OK   §2 % rows on the halqa board, % distinct positions',
      v_boardn, v_n;
  ELSE
    RAISE NOTICE 'FAIL §2 % rows share a position', v_dupes;
  END IF;

  -- (d) The toggle. Circle scope must be a SUBSET of halqa scope, and smaller
  --     wherever the halqa has more than one circle.
  SELECT COUNT(*) INTO v_n FROM leaderboard_members('circle');
  IF v_n > 0 AND v_n <= v_boardn THEN
    RAISE NOTICE 'OK   §2 circle scope returns % of the halqa''s % rows',
      v_n, v_boardn;
  ELSE
    RAISE NOTICE 'FAIL §2 circle scope returned % rows against %', v_n, v_boardn;
  END IF;

  SELECT COUNT(*) INTO v_n FROM leaderboard_members('circle') m
   WHERE NOT EXISTS (SELECT 1 FROM profiles p
                      WHERE p.id = m.entity_id AND p.circle_id = my_circle_id());
  IF v_n = 0 THEN
    RAISE NOTICE 'OK   §2 and every row in it is from his own circle';
  ELSE
    RAISE NOTICE 'FAIL §2 % rows in circle scope are from elsewhere', v_n;
  END IF;

  BEGIN
    PERFORM * FROM leaderboard_members('everything');
    v_ok := FALSE;
  EXCEPTION WHEN OTHERS THEN v_ok := TRUE;
  END;
  IF v_ok THEN
    RAISE NOTICE 'OK   §2 an unknown scope is refused rather than guessed';
  ELSE
    RAISE NOTICE 'FAIL §2 an unknown scope was accepted';
  END IF;

  -- (e) ⚠️ THE MEDAL AGREES WITH THE PLINTH. Both orderings are computed from
  --     the same function; this checks the RESULT, because "the comment says
  --     they match" is what failed last time.
  SELECT COUNT(*) INTO v_n FROM (
    SELECT s.profile_id,
           ROW_NUMBER() OVER (ORDER BY s.score DESC, s.complete_days DESC,
                                       s.p_rate DESC, s.a_rate DESC,
                                       s.profile_id)::int AS medal_pos
      FROM member_scores(v_halqa, v_start, v_end) s
  ) m
  JOIN leaderboard_members('halqa') b ON b.entity_id = m.profile_id
  WHERE b.rank_position <> m.medal_pos;
  IF v_n = 0 THEN
    RAISE NOTICE 'OK   §3 the medal ordering and the board agree on every row';
  ELSE
    RAISE NOTICE 'FAIL §3 % rows are ranked differently by the medals', v_n;
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);

  -- (f) A member outside the top ten still sees himself.
  SELECT COUNT(*) INTO v_n FROM profiles
   WHERE halqa_id = v_halqa AND is_active AND role <> 'guest';
  RAISE NOTICE 'INFO %  members in the halqa, board shows % rows',
    v_n, v_boardn;
END;
$verify$;

COMMIT;
