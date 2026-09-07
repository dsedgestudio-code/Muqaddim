-- 164 — the period becomes half a month, and seasons learn what "previous" means.
--
-- Run AFTER 163. IDEMPOTENT. See LEADERBOARD.md.
--
-- ── THE PERIOD ──────────────────────────────────────────────────────────────
--
-- `(day_of_year - 1) / 10` — 37 slices of the calendar year with no
-- relationship to months, drifting a day every leap year. The owner's
-- decision is half a month: the 1st to the 15th, then the 16th to whatever the
-- month's last day happens to be, so February sizes itself and April splits
-- 15/15. 24 a year, and the reset always lands on a date a member can hold in
-- his head.
--
-- ── ⚠️ AND THE BUG THE SWITCH WOULD HAVE EXPOSED ────────────────────────────
--
-- `leaderboard_seasons` holds exactly one row today: 2026 / index 24, from the
-- old scheme. New indices run 0..23, so nothing collides — that is luck, not
-- design, and something else breaks regardless.
--
-- THREE functions pick a season with `ORDER BY period_index DESC`. Index 24
-- outranks every new index FOREVER, so every new season would compute its
-- "previous rank" against August 2026 and every movement arrow on the board
-- would be permanently wrong, with nothing on screen to say so.
--
-- `period_index` is a LABEL. `opens_on` is the chronology. Ordering by the
-- label worked only while the label happened to sort chronologically, which is
-- exactly the kind of accident that survives until the day it does not.
--
-- This fix is correct on its own merits and would be worth making even if the
-- period were left alone.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · Half a month
-- ═══════════════════════════════════════════════════════════════════════════
CREATE OR REPLACE FUNCTION public.leaderboard_period_index(p_day date)
RETURNS integer
LANGUAGE sql
IMMUTABLE
AS $fn$
  SELECT (EXTRACT(MONTH FROM p_day)::int - 1) * 2
       + CASE WHEN EXTRACT(DAY FROM p_day)::int >= 16 THEN 1 ELSE 0 END;
$fn$;

COMMENT ON FUNCTION public.leaderboard_period_index(date) IS
  'Which half-month a date falls in, 0..23. Index 0 is 1-15 January.';

CREATE OR REPLACE FUNCTION public.leaderboard_period_start(p_year integer,
                                                           p_index integer)
RETURNS date
LANGUAGE plpgsql
IMMUTABLE
AS $fn$
BEGIN
  IF p_index IS NULL OR p_index < 0 OR p_index > 23 THEN
    RAISE EXCEPTION
      'leaderboard_period_start: period index % is out of range (valid 0..23)',
      p_index;
  END IF;
  RETURN make_date(p_year, p_index / 2 + 1,
                   CASE WHEN p_index % 2 = 0 THEN 1 ELSE 16 END);
END;
$fn$;

-- ⚠️ NEW, AND IT REPLACES ARITHMETIC THAT WAS SPELLED OUT AT EVERY CALL SITE.
-- `leaderboard_bazm_trend` computed the end of a period as "the day before the
-- next period starts, except index 36, which ends on 31 December". That was
-- correct and it hard-coded the scheme's last index into a caller. Asking a
-- function means the next change to the calendar touches one place.
CREATE OR REPLACE FUNCTION public.leaderboard_period_end(p_year integer,
                                                         p_index integer)
RETURNS date
LANGUAGE plpgsql
IMMUTABLE
AS $fn$
BEGIN
  IF p_index IS NULL OR p_index < 0 OR p_index > 23 THEN
    RAISE EXCEPTION
      'leaderboard_period_end: period index % is out of range (valid 0..23)',
      p_index;
  END IF;
  RETURN CASE
    WHEN p_index % 2 = 0 THEN make_date(p_year, p_index / 2 + 1, 15)
    -- The last day of that month, whatever it is: the 1st of the next month
    -- minus a day. Never a hard-coded 28/30/31.
    ELSE (make_date(p_year, p_index / 2 + 1, 1) + INTERVAL '1 month'
          - INTERVAL '1 day')::date
  END;
END;
$fn$;

REVOKE ALL ON FUNCTION public.leaderboard_period_end(integer, integer)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_period_end(integer, integer)
  TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · "Previous" means the one before it in TIME
-- ═══════════════════════════════════════════════════════════════════════════
--
-- Substituted into, never retyped — the discipline 155, 157 and 161 used, and
-- every substitution is checked to have happened. A `replace()` whose anchor
-- is absent returns the original unchanged and `CREATE OR REPLACE` then
-- succeeds on an unfixed function while reporting success.
DO $rechronology$
DECLARE
  v_map JSONB := jsonb_build_object(
    'leaderboard_build_snapshot', jsonb_build_array(
      $a$ORDER BY year DESC, period_index DESC LIMIT 1$a$,
      $b$ORDER BY opens_on DESC LIMIT 1$b$),

    'leaderboard_standing_detail', jsonb_build_array(
      $a$ORDER BY se.year DESC, se.period_index DESC LIMIT 1$a$,
      $b$ORDER BY se.opens_on DESC LIMIT 1$b$),

    -- Within one year, so the year term was already absent.
    'confer_circle_champion_title', jsonb_build_array(
      $a$ORDER BY period_index DESC LIMIT 1$a$,
      $b$ORDER BY opens_on DESC LIMIT 1$b$),

    -- 36 was the old scheme's last index, written into a caller.
    'leaderboard_bazm_trend', jsonb_build_array(
      $a$v_prev_index := 36;$a$,
      $b$v_prev_index := 23;$b$)
  );
  r        RECORD;
  v_def    TEXT;
  v_new    TEXT;
  v_done   INT := 0;
  v_missed TEXT := '';
BEGIN
  FOR r IN SELECT p.oid, p.proname
             FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = 'public' AND v_map ? p.proname
            ORDER BY p.proname
  LOOP
    v_def := pg_get_functiondef(r.oid);
    v_new := replace(v_def, v_map -> r.proname ->> 0, v_map -> r.proname ->> 1);
    IF v_new = v_def THEN
      -- Already done by an earlier run of this patch?
      IF position(v_map -> r.proname ->> 1 IN v_def) > 0 THEN
        v_done := v_done + 1;
      ELSE
        v_missed := v_missed || r.proname || ' ';
      END IF;
      CONTINUE;
    END IF;
    EXECUTE v_new;
    v_done := v_done + 1;
  END LOOP;

  -- The end-of-period arithmetic, spelled out inside `leaderboard_bazm_trend`.
  SELECT pg_get_functiondef(p.oid) INTO v_def
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'leaderboard_bazm_trend';
  IF position('leaderboard_period_end' IN v_def) = 0 THEN
    v_new := replace(v_def,
      $c$      CASE WHEN pr.idx = 36 THEN make_date(pr.yr, 12, 31)
           ELSE leaderboard_period_start(pr.yr, pr.idx + 1) - 1 END AS p_end$c$,
      $d$      leaderboard_period_end(pr.yr, pr.idx) AS p_end$d$);
    IF v_new = v_def THEN
      v_missed := v_missed || 'leaderboard_bazm_trend(p_end) ';
    ELSE
      EXECUTE v_new;
      v_done := v_done + 1;
    END IF;
  ELSE
    v_done := v_done + 1;
  END IF;

  RAISE NOTICE 'retimed % functions', v_done;
  IF v_missed <> '' THEN
    RAISE EXCEPTION 'ANCHOR NOT FOUND, left on the old scheme: %', v_missed;
  END IF;
END;
$rechronology$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · The tie, and the duplicate
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ `circle_leaderboard()` IS THE LAST `RANK()` IN THE APP, over a SINGLE key
-- (`streak DESC`) with no tie-break at all — two members on the same streak
-- shared a position, which is exactly what the owner has ruled out.
--
-- It is also a SECOND, CONTRADICTORY member ranking that nothing renders:
-- `circleLeaderboardProvider` in `member_provider.dart` has no consumer
-- anywhere in `lib/`. The real board uses ROW_NUMBER with three tie-breakers,
-- so the two would have disagreed with each other and with the medals the
-- moment anybody wired it up.
--
-- The circle VIEW the owner asked for is a scope argument on the one board
-- (patch 166), not a second implementation that drifts from the first.
DROP FUNCTION IF EXISTS public.circle_leaderboard();

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 · Proof
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_day    DATE;
  v_i      INT;
  v_bad    INT := 0;
  v_gaps   INT := 0;
  v_year   INT;
BEGIN
  -- (a) ⚠️ EVERY DAY OF A LEAP YEAR AND A COMMON YEAR MAPS TO EXACTLY ONE
  --     PERIOD, AND THE 24 PERIODS TILE THE YEAR WITH NO GAP AND NO OVERLAP.
  --     Spot-checking a few dates would have passed on arithmetic that loses
  --     29 February or double-counts a month end.
  FOREACH v_year IN ARRAY ARRAY[2024, 2026] LOOP
    v_day := make_date(v_year, 1, 1);
    WHILE v_day <= make_date(v_year, 12, 31) LOOP
      v_i := leaderboard_period_index(v_day);
      IF v_i < 0 OR v_i > 23
         OR v_day < leaderboard_period_start(v_year, v_i)
         OR v_day > leaderboard_period_end(v_year, v_i) THEN
        v_bad := v_bad + 1;
      END IF;
      v_day := v_day + 1;
    END LOOP;

    -- Consecutive periods must abut exactly.
    FOR v_i IN 0..22 LOOP
      IF leaderboard_period_end(v_year, v_i) + 1
         <> leaderboard_period_start(v_year, v_i + 1) THEN
        v_gaps := v_gaps + 1;
      END IF;
    END LOOP;
    IF leaderboard_period_start(v_year, 0) <> make_date(v_year, 1, 1)
       OR leaderboard_period_end(v_year, 23) <> make_date(v_year, 12, 31) THEN
      v_gaps := v_gaps + 1;
    END IF;
  END LOOP;

  IF v_bad = 0 THEN
    RAISE NOTICE 'OK   §1 every day of 2024 and 2026 sits inside its own period';
  ELSE
    RAISE NOTICE 'FAIL §1 % days fall outside the period they are assigned', v_bad;
  END IF;
  IF v_gaps = 0 THEN
    RAISE NOTICE 'OK   §1 the 24 periods tile both years with no gap or overlap';
  ELSE
    RAISE NOTICE 'FAIL §1 % boundaries do not meet', v_gaps;
  END IF;

  -- (b) The dates the owner named.
  IF leaderboard_period_index(DATE '2026-02-01') = 2
     AND leaderboard_period_index(DATE '2026-02-15') = 2
     AND leaderboard_period_index(DATE '2026-02-16') = 3
     AND leaderboard_period_end(2026, 3) = DATE '2026-02-28'
     AND leaderboard_period_end(2024, 3) = DATE '2024-02-29'
     AND leaderboard_period_end(2026, 7) = DATE '2026-04-30' THEN
    RAISE NOTICE 'OK   §1 February sizes itself (28 and 29) and April splits 15/15';
  ELSE
    RAISE NOTICE 'FAIL §1 the month ends are wrong';
  END IF;

  -- (c) No function picks a season by its label any more.
  SELECT COUNT(*) INTO v_bad FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public'
     AND p.prosrc ~* 'ORDER BY[^;]*period_index DESC';
  IF v_bad = 0 THEN
    RAISE NOTICE 'OK   §2 seasons are ordered by opens_on, not by their label';
  ELSE
    RAISE NOTICE 'FAIL §2 % functions still order seasons by period_index', v_bad;
  END IF;

  -- (d) ⚠️ THE ONE THAT WOULD HAVE BEEN WRONG FOREVER, ASSERTED PROPERLY.
  --
  --     The first draft of this check compared one expression to itself and
  --     printed OK — a tautology, and the exact defect class this project
  --     keeps finding. What it must actually say: today's index is in the new
  --     range, NO season row exists for it yet, and the old 10-day row still
  --     sorts higher by the LABEL than the new index would. That last clause
  --     is the bug: ordering by label, a season opening today would be told
  --     its predecessor is index 24, which opened in August.
  v_i := leaderboard_period_index(CURRENT_DATE);
  IF v_i BETWEEN 0 AND 23
     AND NOT EXISTS (SELECT 1 FROM leaderboard_seasons
                      WHERE year = EXTRACT(YEAR FROM CURRENT_DATE)::int
                        AND period_index = v_i) THEN
    RAISE NOTICE 'OK   §2 today is period % and has no season row yet', v_i;
  ELSE
    RAISE NOTICE 'FAIL §2 today is period % and collides with an existing season',
      v_i;
  END IF;

  SELECT period_index INTO v_bad FROM leaderboard_seasons
   ORDER BY opens_on DESC LIMIT 1;
  IF v_bad > v_i THEN
    RAISE NOTICE
      'OK   §2 the old row (index %) outranks today (%) by LABEL — which is '
      'precisely why they are now ordered by date', v_bad, v_i;
  ELSE
    RAISE NOTICE 'INFO §2 no label inversion left to demonstrate';
  END IF;

  -- (e) No RANK() left anywhere, and no duplicate member ranking.
  SELECT COUNT(*) INTO v_bad FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.prosrc ~* 'RANK\(\) OVER';
  IF v_bad = 0 THEN
    RAISE NOTICE 'OK   §3 no RANK() survives — nothing can share a position';
  ELSE
    RAISE NOTICE 'FAIL §3 % functions still use RANK()', v_bad;
  END IF;

  IF to_regprocedure('public.circle_leaderboard()') IS NULL THEN
    RAISE NOTICE 'OK   §3 the duplicate member ranking is gone';
  ELSE
    RAISE NOTICE 'FAIL §3 circle_leaderboard() still exists';
  END IF;
END;
$verify$;

COMMIT;
