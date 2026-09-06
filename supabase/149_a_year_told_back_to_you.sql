-- ═══════════════════════════════════════════════════════════════════════════
-- 149 · A YEAR TOLD BACK TO YOU
--
-- Run AFTER 148. IDEMPOTENT. Assembles one person's year from data the app has
-- been recording all along, and announces it once when the year turns.
--
-- Owner instruction, 2026-09-06: at year end each member gets a notification
-- with a hook, which opens a short slideshow of their own year — when they
-- joined, what they attended, what they earned, and when. Genshin-style: a
-- look back, made personal by being made of their own data.
--
-- ── ⚠️ IT IS PRIVATE, AND THAT IS ENFORCED BY THE SIGNATURE ────────────────
-- "The whole ceremony is just for the person themselves… it is only to them.
-- This story isn't shown to anyone else."
--
-- So `my_year_in_review()` TAKES NO PROFILE ARGUMENT. It reads `auth.uid()`
-- and nothing else. There is no parameter to pass somebody else's id into, no
-- branch that could be reached with the wrong one, and no Nazim override —
-- reading another person's year is not permitted-but-guarded, it is
-- unrepresentable. That is the same enforcement style rule 21 uses for points,
-- and it is here for the same reason: this function touches `prayer_log`,
-- which is private even from the Circle In-Charge.
--
-- ⚠️ A CONSEQUENCE WORTH KNOWING: nothing here can be used to build a
-- comparison, a ranking, or an "everyone's year" screen. If one is ever
-- wanted, it needs its own function and its own argument about privacy — not
-- a second caller of this one.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE YEAR
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS my_year_in_review(INT);
CREATE FUNCTION my_year_in_review(p_year INT)
RETURNS TABLE (
  year             INT,
  joined_on        DATE,
  joined_this_year BOOLEAN,
  gatherings       INT,
  first_gathering  DATE,
  last_gathering   DATE,
  busiest_month    INT,
  prayers          INT,
  fajr             INT,
  prayer_days      INT,
  books            INT,
  achievements     INT,
  best_streak      INT,
  medals           JSONB,
  moments          JSONB
) AS $$
WITH me AS (
  SELECT id, created_at FROM profiles WHERE id = auth.uid()
),
att AS (
  SELECT ar.attended_at
    FROM attendance_records ar, me
   WHERE ar.entity_type = 'profile' AND ar.entity_id = me.id
     AND EXTRACT(YEAR FROM ar.attended_at) = p_year
),
pray AS (
  SELECT pl.prayed_on, pl.prayer
    FROM prayer_log pl, me
   WHERE pl.user_id = me.id
     AND EXTRACT(YEAR FROM pl.prayed_on) = p_year
),
loans AS (
  SELECT bl.issued_at, b.title
    FROM book_loans bl
    JOIN me ON bl.borrower_id = me.id
    LEFT JOIN books b ON b.id = bl.book_id
   WHERE bl.borrower_type = 'profile'
     AND EXTRACT(YEAR FROM bl.issued_at) = p_year
),
earned AS (
  SELECT ma.earned_at, a.name, a.category
    FROM member_achievements ma
    JOIN me ON ma.entity_id = me.id
    JOIN achievements a ON a.id = ma.achievement_id
   WHERE ma.entity_type = 'profile'
     AND EXTRACT(YEAR FROM ma.earned_at) = p_year
),
won AS (
  SELECT mm.awarded_at, mm.rank_position
    FROM member_medals mm
    JOIN me ON mm.profile_id = me.id
    JOIN leaderboard_seasons ls ON ls.id = mm.season_id
   WHERE ls.year = p_year
)
SELECT
  p_year,
  me.created_at::date,
  EXTRACT(YEAR FROM me.created_at)::int = p_year,
  (SELECT COUNT(*)::int FROM att),
  (SELECT MIN(attended_at) FROM att),
  (SELECT MAX(attended_at) FROM att),
  -- The month they showed up most. Null when they attended nothing, which the
  -- slideshow treats as "no busiest month" rather than as January.
  (SELECT EXTRACT(MONTH FROM attended_at)::int FROM att
    GROUP BY EXTRACT(MONTH FROM attended_at)
    ORDER BY COUNT(*) DESC, EXTRACT(MONTH FROM attended_at) LIMIT 1),
  (SELECT COUNT(*)::int FROM pray),
  -- ⚠️ FAJR ON ITS OWN. It is the one nobody logs by accident, and "you prayed
  -- 210 Fajrs" is a sentence about a person rather than a total.
  (SELECT COUNT(*)::int FROM pray WHERE prayer = 'Fajr'),
  (SELECT COUNT(DISTINCT prayed_on)::int FROM pray),
  (SELECT COUNT(*)::int FROM loans),
  (SELECT COUNT(*)::int FROM earned),
  -- Best streak is a running figure, not a per-year one — `member_engagement`
  -- keeps only the all-time longest. Shown as "your best" rather than "your
  -- best this year", because that is what it is.
  (SELECT COALESCE(e.longest_streak, 0)::int FROM member_engagement e, me
    WHERE e.entity_type = 'profile' AND e.entity_id = me.id),
  (SELECT COALESCE(jsonb_object_agg(rank_position, n), '{}'::jsonb)
     FROM (SELECT rank_position, COUNT(*)::int AS n FROM won
            GROUP BY rank_position) t),
  -- ── The dated highlights, oldest first ─────────────────────────────────
  -- One array the slideshow walks, rather than five lists it has to weave
  -- together in Dart and keep in date order by hand.
  COALESCE((
    SELECT jsonb_agg(m ORDER BY (m->>'on')::date)
      FROM (
        SELECT jsonb_build_object(
                 'kind', 'joined', 'on', me2.created_at::date,
                 'label', 'You joined Muqaddim') AS m
          FROM me me2 WHERE EXTRACT(YEAR FROM me2.created_at)::int = p_year
        UNION ALL
        SELECT jsonb_build_object(
                 'kind', 'first', 'on', MIN(attended_at),
                 'label', 'Your first gathering of the year')
          FROM att HAVING COUNT(*) > 0
        UNION ALL
        SELECT jsonb_build_object(
                 'kind', 'achievement', 'on', earned_at::date, 'label', name)
          FROM earned
        UNION ALL
        SELECT jsonb_build_object(
                 'kind', 'medal', 'on', awarded_at::date,
                 'label', CASE rank_position
                            WHEN 1 THEN 'Gold — first on the board'
                            WHEN 2 THEN 'Silver — second on the board'
                            ELSE 'Bronze — third on the board' END,
                 'medal', rank_position)
          FROM won
        UNION ALL
        SELECT jsonb_build_object(
                 'kind', 'book', 'on', issued_at,
                 'label', 'You borrowed ' || COALESCE(title, 'a book'))
          FROM loans
      ) moments_src
  ), '[]'::jsonb)
FROM me;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION my_year_in_review(INT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION my_year_in_review(INT) TO authenticated;

COMMENT ON FUNCTION my_year_in_review(INT) IS
  'One person''s year, assembled from their own attendance, prayers, loans, '
  'achievements and medals. Reads auth.uid() and takes no profile argument: '
  'reading somebody else''s year is unrepresentable, not merely forbidden.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE HOOK
--
-- ⚠️ THE NOTIFICATION SAYS NOTHING ABOUT THE CONTENT, DELIBERATELY. The point
-- is to make somebody curious enough to open it — a notification that already
-- reported the numbers would be the whole ceremony, delivered in a place with
-- no room for it and no way to swipe.
--
-- Since patch 127 an `in_app_notifications` row reaches the phone on its own,
-- so this knows nothing about push.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION announce_year_in_review(p_year INT)
RETURNS INT AS $$
DECLARE
  v_sent INT;
BEGIN
  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         'Your ' || p_year || ' at Muqaddim',
         'A year of it. Take a look back.',
         'year_in_review',
         jsonb_build_object('year', p_year)
    FROM profiles p
   WHERE p.is_active
     AND p.role <> 'guest'
     -- ⚠️ ONLY PEOPLE WITH A YEAR TO SHOW. Somebody who joined in December and
     -- attended nothing would get a notification promising a story, open it,
     -- and find an empty one — which is worse than not being invited.
     AND (
       EXTRACT(YEAR FROM p.created_at)::int = p_year
       OR EXISTS (SELECT 1 FROM attendance_records ar
                   WHERE ar.entity_type = 'profile' AND ar.entity_id = p.id
                     AND EXTRACT(YEAR FROM ar.attended_at) = p_year)
       OR EXISTS (SELECT 1 FROM prayer_log pl
                   WHERE pl.user_id = p.id
                     AND EXTRACT(YEAR FROM pl.prayed_on) = p_year)
     )
     -- Once per person per year, however often the builder runs.
     AND NOT EXISTS (
       SELECT 1 FROM in_app_notifications n
        WHERE n.user_id = p.id AND n.type = 'year_in_review'
          AND n.data->>'year' = p_year::text
     );

  GET DIAGNOSTICS v_sent = ROW_COUNT;
  RETURN v_sent;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION announce_year_in_review(INT)
  FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 WHEN THE YEAR TURNS
--
-- ⚠️ THE SAME MOMENT THE CHAMPION IS CROWNED, and for the same reason: the
-- first snapshot of a new year is the only point at which the previous one is
-- definitively over. 145 restored that branch; this rides in it.
--
-- The whole builder is restated because CREATE OR REPLACE replaces the body —
-- the exact hazard 125 fell into and 145 repaired. §4 checks every line that
-- has to survive.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION leaderboard_build_snapshot()
RETURNS UUID AS $$
DECLARE
  v_year      INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index     INT  := leaderboard_period_index(CURRENT_DATE);
  v_season    UUID;
  v_prev      UUID;
  v_prev_year INT;               -- ⚠️ 124, RESTORED — carry this forward
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  SELECT year INTO v_prev_year FROM leaderboard_seasons WHERE id = v_prev;
                                 -- ⚠️ 124, RESTORED — carry this forward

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
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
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
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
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
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, pg_temp
   SET "TimeZone" = 'UTC';


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 the year cannot be read for anybody else' AS check,
       pg_get_function_identity_arguments(oid) AS args,
       -- ⚠️ ASSERTS NO UUID, NOT A LITERAL SIGNATURE STRING. The first
       -- version compared against 'integer' and failed on 'p_year integer',
       -- because identity arguments carry the parameter NAME — a check that
       -- was testing my formatting rather than the property that matters.
       CASE WHEN pg_get_function_identity_arguments(oid) NOT ILIKE '%uuid%'
             AND pg_get_function_identity_arguments(oid) ILIKE '%integer%'
            THEN 'OK — a year and nothing else; no id can be passed in'
            ELSE 'FAIL — it takes an id, so it can read somebody else' END AS status
FROM pg_proc WHERE proname = 'my_year_in_review';

SELECT '§1 closed to anon, open to members' AS check,
       CASE WHEN NOT has_function_privilege('anon',
              (SELECT oid FROM pg_proc WHERE proname='my_year_in_review'), 'EXECUTE')
             AND has_function_privilege('authenticated',
              (SELECT oid FROM pg_proc WHERE proname='my_year_in_review'), 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§2 announcing is not callable by a client' AS check,
       CASE WHEN NOT has_function_privilege('authenticated',
              (SELECT oid FROM pg_proc WHERE proname='announce_year_in_review'), 'EXECUTE')
            THEN 'OK' ELSE 'FAIL — a member could spam the org' END AS status;

SELECT '§3 the builder kept everything it has ever been given' AS check,
       CASE WHEN pg_get_functiondef(oid) LIKE '%confer_circle_champion_title(v_prev_year)%'
             AND pg_get_functiondef(oid) LIKE '%announce_year_in_review(v_prev_year)%'
             AND pg_get_functiondef(oid) LIKE '%award_member_medals(v_season)%'
             AND pg_get_functiondef(oid) LIKE '%award_circle_leaderboard_achievements%'
             AND pg_get_functiondef(oid) LIKE '%programs_held%'
             AND pg_get_functiondef(oid) LIKE '%leaderboard_pocket_scores%'
             AND pg_get_functiondef(oid) LIKE '%TimeZone%'
            THEN 'OK' ELSE 'FAIL — this patch dropped one of them' END AS status
FROM pg_proc WHERE proname = 'leaderboard_build_snapshot';

DO $verify$
DECLARE
  v_me   UUID;
  v_row  RECORD;
  v_sent INT;
  v_year INT := EXTRACT(YEAR FROM CURRENT_DATE)::int;
BEGIN
  SELECT id INTO v_me FROM profiles
   WHERE is_active AND role <> 'guest'
   ORDER BY created_at LIMIT 1;
  IF v_me IS NULL THEN
    RAISE NOTICE 'SKIP §4 nobody to build a year for';
    RETURN;
  END IF;

  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_me)::text, TRUE);
  SELECT * INTO v_row FROM my_year_in_review(v_year);

  IF v_row.year IS NULL THEN
    RAISE NOTICE 'FAIL §1 the review came back empty for a real member';
  ELSE
    RAISE NOTICE 'OK   §1 % gatherings, % prayers (% Fajr on % days), % books, % achievements, best run %',
                 v_row.gatherings, v_row.prayers, v_row.fajr,
                 v_row.prayer_days, v_row.books, v_row.achievements,
                 v_row.best_streak;
    RAISE NOTICE 'OK   §1 % dated moment(s), medals %',
                 jsonb_array_length(v_row.moments), v_row.medals;
  END IF;

  -- ⚠️ THE MOMENTS MUST BE IN ORDER. The slideshow walks the array as given;
  -- an unsorted one tells the year backwards in places and nothing would
  -- throw.
  IF (SELECT COUNT(*) FROM (
        SELECT (value->>'on')::date AS d,
               ROW_NUMBER() OVER () AS pos
          FROM jsonb_array_elements(v_row.moments)
      ) t1 JOIN (
        SELECT (value->>'on')::date AS d,
               ROW_NUMBER() OVER (ORDER BY (value->>'on')::date) AS pos
          FROM jsonb_array_elements(v_row.moments)
      ) t2 ON t1.pos = t2.pos AND t1.d IS DISTINCT FROM t2.d) = 0
  THEN
    RAISE NOTICE 'OK   §1 the moments are in date order';
  ELSE
    RAISE NOTICE 'FAIL §1 the moments are out of order';
  END IF;
  PERFORM set_config('request.jwt.claims', '', TRUE);

  -- ── The announcement ────────────────────────────────────────────────────
  SELECT announce_year_in_review(v_year) INTO v_sent;
  RAISE NOTICE 'OK   §2 announced to % member(s)', v_sent;

  SELECT announce_year_in_review(v_year) INTO v_sent;
  IF v_sent = 0 THEN
    RAISE NOTICE 'OK   §2 announcing twice sends nothing the second time';
  ELSE
    RAISE NOTICE 'FAIL §2 a second run sent % more', v_sent;
  END IF;

  DELETE FROM in_app_notifications WHERE type = 'year_in_review';
  RAISE NOTICE 'OK   §4 verification notifications removed';
END
$verify$;
