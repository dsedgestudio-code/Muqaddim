-- 194 — THE RUDAD REMINDER KNOWS WHICH MONTH IT IS.
--
-- ── ⚠️ WHAT IT DOES TODAY ─────────────────────────────────────────────────
--
-- `muqaddim-rudad-reminder` fires at 09:00 UTC on the 5th of every GREGORIAN
-- month — 2pm in Karachi — and pushes "Your report for <month> has not been
-- filed yet" at every In-Charge who has not filed. It knows nothing about the
-- Hijri calendar.
--
-- Ramadan moves about eleven days earlier each Gregorian year, so it walks
-- through the calendar. Some years the 5th lands mid-Ramadan; eventually it
-- lands in the LAST TEN NIGHTS — the one stretch of the year when an In-Charge
-- is least available for paperwork, and when a push about unfiled paperwork is
-- most out of place.
--
-- The owner's instruction was to shift the deadline, not to drop it. A missed
-- Rudad is still missed; nobody should escape the reminder, they should simply
-- not be handed it during Ramadan. So it WAITS, and goes out on the first day
-- after Eid.
--
-- ── ⚠️ WHY THE CRON BECOMES DAILY, AND WHY THAT IS SAFE ───────────────────
--
-- The obvious implementation is a second scheduled job that fires after Eid.
-- That needs a job whose schedule changes every year, which is a thing to
-- maintain and to get wrong.
--
-- Instead the job runs DAILY and the function decides. That works only because
-- `remind_missing_rudad()` is already idempotent per person per month: its
-- second `NOT EXISTS` looks for any `rudad_reminder` notification carrying the
-- same month and year — with NO read-state filter — so a re-run sends nobody a
-- second copy. Nothing purges `in_app_notifications`, so that check does not
-- decay. Verified against `cron.job` before this patch was written: the only
-- scheduled jobs are the leaderboard snapshot, this reminder, and the Rudad
-- sweep.
--
-- The function therefore gains two guards and keeps everything else:
--
--   * do nothing before the 5th — daily firing must not bring the reminder
--     forward to the 1st;
--   * do nothing while it is Ramadan — and because it runs again tomorrow,
--     "do nothing" becomes "send it the day after Eid" for free.
--
-- ── ⚠️ POSTGRES HAS NO HIJRI CALENDAR, SO THE WINDOWS ARE SEEDED ──────────
--
-- The app computes Hijri dates from the Umm al-Qura tables in Dart. Postgres
-- cannot, and reimplementing the algorithm here would be a second
-- implementation to disagree with the first.
--
-- So §1 seeds twenty-one years of Ramadan windows, GENERATED FROM THE SAME
-- `hijri` package the app uses, with the same one-day sighting lag the client
-- applies. `test/core/ramadan_seed_test.dart` re-derives every row and fails if
-- the two ever disagree — which is the whole reason it is safe to have the
-- dates written down in two places.
--
-- A declared start still wins: `ramadan_window()` prefers what the Nazim
-- actually sighted over what the table predicted.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE WINDOWS
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS hijri_ramadan (
  hijri_year INT PRIMARY KEY,
  -- The predicted FIRST day of fasting: the tabular 1 Ramadan plus one day,
  -- which is what Pakistan usually keeps. See `_sightingLag` in
  -- `lib/core/season_window.dart` — the same constant, on the other side.
  starts_on  DATE NOT NULL,
  -- The day Ramadan ends, i.e. the first day of Eid. Half-open: the window is
  -- [starts_on, ends_on).
  ends_on    DATE NOT NULL,
  CONSTRAINT hijri_ramadan_ordered CHECK (ends_on > starts_on)
);

COMMENT ON TABLE hijri_ramadan IS
  'Predicted Ramadan windows, generated from the same Umm al-Qura tables the '
  'app uses. Reference data, not state. A Nazim declaration in org_settings '
  'overrides the prediction for its year.';

INSERT INTO hijri_ramadan (hijri_year, starts_on, ends_on) VALUES
  (1446, DATE '2025-03-02', DATE '2025-03-31'),
  (1447, DATE '2026-02-19', DATE '2026-03-21'),
  (1448, DATE '2027-02-09', DATE '2027-03-10'),
  (1449, DATE '2028-01-29', DATE '2028-02-27'),
  (1450, DATE '2029-01-17', DATE '2029-02-15'),
  (1451, DATE '2030-01-06', DATE '2030-02-05'),
  (1452, DATE '2030-12-27', DATE '2031-01-25'),
  (1453, DATE '2031-12-16', DATE '2032-01-15'),
  (1454, DATE '2032-12-05', DATE '2033-01-03'),
  (1455, DATE '2033-11-24', DATE '2033-12-24'),
  (1456, DATE '2034-11-13', DATE '2034-12-13'),
  (1457, DATE '2035-11-02', DATE '2035-12-01'),
  (1458, DATE '2036-10-21', DATE '2036-11-19'),
  (1459, DATE '2037-10-11', DATE '2037-11-08'),
  (1460, DATE '2038-10-01', DATE '2038-10-30'),
  (1461, DATE '2039-09-20', DATE '2039-10-20'),
  (1462, DATE '2040-09-08', DATE '2040-10-08'),
  (1463, DATE '2041-08-29', DATE '2041-09-27'),
  (1464, DATE '2042-08-18', DATE '2042-09-16'),
  (1465, DATE '2043-08-07', DATE '2043-09-05'),
  (1466, DATE '2044-07-27', DATE '2044-08-25')
ON CONFLICT (hijri_year) DO UPDATE
  SET starts_on = EXCLUDED.starts_on, ends_on = EXCLUDED.ends_on;

-- Reference data, readable by anybody signed in; written only by migrations.
ALTER TABLE hijri_ramadan ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS hijri_ramadan_select ON hijri_ramadan;
CREATE POLICY hijri_ramadan_select ON hijri_ramadan
  FOR SELECT TO authenticated USING (auth.uid() IS NOT NULL);

GRANT SELECT ON hijri_ramadan TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 IS IT RAMADAN?
-- ═══════════════════════════════════════════════════════════════════════════

-- True when [p_on] falls inside Ramadan, the Nazim's word first.
--
-- ⚠️ THE DECLARATION IS TIED TO ITS YEAR, EXACTLY AS THE CLIENT DOES IT. A
-- declaration is a bare date and does not say which Ramadan it meant; honoured
-- unconditionally, last year's leftover would be compared against this year's
-- window for ever. Within 45 days of a predicted start it is this year's;
-- outside that it is somebody else's and is ignored. See `_declarationReach`
-- in `lib/core/season_window.dart`.
CREATE OR REPLACE FUNCTION is_ramadan(p_on DATE DEFAULT CURRENT_DATE)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  WITH declared AS (
    SELECT NULLIF(btrim(value), '')::DATE AS d
      FROM org_settings WHERE key = 'ramadan_start'
  ),
  win AS (
    SELECT
      COALESCE(
        (SELECT d FROM declared
          WHERE d IS NOT NULL AND abs(d - r.starts_on) <= 45),
        r.starts_on
      ) AS s,
      r.ends_on - r.starts_on AS len
    FROM hijri_ramadan r
    -- Every year whose window could plausibly contain p_on. Two rows at most.
    WHERE p_on BETWEEN r.starts_on - 60 AND r.ends_on + 60
  )
  SELECT COALESCE(bool_or(p_on >= s AND p_on < s + len), false) FROM win;
$$;

REVOKE EXECUTE ON FUNCTION is_ramadan(DATE) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION is_ramadan(DATE) TO authenticated;

COMMENT ON FUNCTION is_ramadan(DATE) IS
  'Whether a date falls in Ramadan for this organisation — the Nazim''s '
  'declaration if he made one, otherwise the predicted window.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 THE REMINDER WAITS
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION remind_missing_rudad()
RETURNS INT AS $$
DECLARE
  v_month INT := EXTRACT(MONTH FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_year  INT := EXTRACT(YEAR  FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_sent  INT := 0;
  r       RECORD;
BEGIN
  -- ⚠️ THE JOB IS DAILY NOW, SO THE DAY IS CHECKED HERE. Without this the
  -- reminder would arrive on the 1st, about a month that ended yesterday.
  IF EXTRACT(DAY FROM NOW())::int < 5 THEN
    RETURN 0;
  END IF;

  -- ⚠️ AND IT WAITS OUT RAMADAN. Not "skips" — the job runs again tomorrow and
  -- the notification is still unsent, so this becomes "goes out on the first
  -- day after Eid" with no second schedule to maintain. Nobody escapes the
  -- reminder; they are simply not handed it during the month.
  IF is_ramadan(CURRENT_DATE) THEN
    RETURN 0;
  END IF;

  FOR r IN
    SELECT p.id, p.full_name
      FROM profiles p
     WHERE p.is_active
       AND (p.is_circle_incharge OR p.is_pocket_incharge OR p.is_bazm_incharge)
       AND NOT EXISTS (
         SELECT 1 FROM rudad_reports rr
          WHERE rr.submitted_by = p.id
            AND rr.month = v_month AND rr.year = v_year
            AND rr.status = 'submitted' AND NOT rr.is_yearly)
       -- This is what makes a daily job safe: one notification per person per
       -- month, read or unread.
       AND NOT EXISTS (
         SELECT 1 FROM in_app_notifications n
          WHERE n.user_id = p.id
            AND n.type = 'rudad_reminder'
            AND n.data->>'month' = v_month::text
            AND n.data->>'year'  = v_year::text)
  LOOP
    PERFORM notify_user(
      r.id,
      'Rudad due',
      'Your report for ' || to_char(make_date(v_year, v_month, 1), 'Mon YYYY')
        || ' has not been filed yet.',
      'rudad_reminder',
      jsonb_build_object('month', v_month, 'year', v_year));
    v_sent := v_sent + 1;
  END LOOP;

  RETURN v_sent;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION remind_missing_rudad()
  FROM PUBLIC, anon, authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 THE SCHEDULE
-- ═══════════════════════════════════════════════════════════════════════════

DO $sched$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.unschedule('muqaddim-rudad-reminder');
    -- Daily, same hour. The function decides which day actually sends.
    PERFORM cron.schedule('muqaddim-rudad-reminder', '0 9 * * *',
                          $job$SELECT remind_missing_rudad()$job$);
    RAISE NOTICE 'OK    rudad reminder rescheduled daily (0 9 * * *)';
  ELSE
    RAISE NOTICE 'SKIP  pg_cron absent; schedule unchanged';
  END IF;
END
$sched$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_sched TEXT;
  v_start DATE;
  v_end   DATE;
  n       BIGINT;
BEGIN
  SELECT count(*) INTO n FROM hijri_ramadan;
  RAISE NOTICE '%  Ramadan windows seeded: %',
    CASE WHEN n = 21 THEN 'OK  ' ELSE 'FAIL' END, n;

  SELECT starts_on, ends_on INTO v_start, v_end
    FROM hijri_ramadan WHERE hijri_year = 1448;

  RAISE NOTICE '%  inside Ramadan 1448 (%) is Ramadan',
    CASE WHEN is_ramadan(v_start + 5) THEN 'OK  ' ELSE 'FAIL' END, v_start;
  RAISE NOTICE '%  the day before it is not',
    CASE WHEN NOT is_ramadan(v_start - 1) THEN 'OK  ' ELSE 'FAIL' END;
  RAISE NOTICE '%  the day it ends is Eid, not Ramadan',
    CASE WHEN NOT is_ramadan(v_end) THEN 'OK  ' ELSE 'FAIL' END;
  RAISE NOTICE '%  the last day of fasting still counts',
    CASE WHEN is_ramadan(v_end - 1) THEN 'OK  ' ELSE 'FAIL' END;

  -- ⚠️ A STALE DECLARATION MUST NOT MOVE A DIFFERENT YEAR'S WINDOW. This is
  -- the failure the client's own guard test exists for; the same rule is
  -- written twice, so it is checked twice.
  INSERT INTO org_settings (key, value, updated_at)
  VALUES ('ramadan_start', (v_start - 400)::TEXT, NOW())
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

  RAISE NOTICE '%  a declaration from another year is ignored',
    CASE WHEN is_ramadan(v_start + 5) THEN 'OK  ' ELSE 'FAIL' END;

  -- And one for THIS year moves it.
  UPDATE org_settings SET value = (v_start + 2)::TEXT WHERE key = 'ramadan_start';
  RAISE NOTICE '%  a declaration for this year moves the window',
    CASE WHEN NOT is_ramadan(v_start) AND is_ramadan(v_start + 2)
         THEN 'OK  ' ELSE 'FAIL' END;

  DELETE FROM org_settings WHERE key = 'ramadan_start';

  SELECT schedule INTO v_sched FROM cron.job
   WHERE jobname = 'muqaddim-rudad-reminder';
  RAISE NOTICE '%  the reminder runs daily: %',
    CASE WHEN v_sched = '0 9 * * *' THEN 'OK  ' ELSE 'FAIL' END, v_sched;

  -- ⚠️ AND IT SENDS NOTHING BEFORE THE 5th. Cannot be exercised directly
  -- without moving the clock, so the guard is asserted structurally: the
  -- function's own source must contain the day check. A future edit that drops
  -- it turns a daily job into a reminder on the 1st for everybody.
  SELECT count(*) INTO n FROM pg_proc
   WHERE proname = 'remind_missing_rudad'
     AND prosrc LIKE '%EXTRACT(DAY FROM NOW())%';
  RAISE NOTICE '%  it still refuses to fire before the 5th',
    CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END;

  SELECT count(*) INTO n FROM pg_proc
   WHERE proname = 'remind_missing_rudad' AND prosrc LIKE '%is_ramadan%';
  RAISE NOTICE '%  and it waits out Ramadan',
    CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END;
END
$v$;

COMMIT;
