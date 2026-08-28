-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — RUDAD REALTIME + SCHEDULED JOBS
--
-- Run AFTER 99g_rudad.sql. IDEMPOTENT. Adds one table to a publication and two
-- scheduled jobs. No schema changes, no row data touched.
--
-- ⚠️ TWO HALVES, AND THE SECOND MAY NOT APPLY TO YOU YET.
--
--   §1  REALTIME. Needed for the notification badge to light up without the
--       app polling. Works on any Supabase project — nothing to enable.
--
--   §2  pg_cron. The monthly reminder and the deletion sweep. `pg_cron` must be
--       enabled on the project first (Dashboard → Database → Extensions →
--       pg_cron). §2 is written to SKIP ITSELF cleanly if it is not, so this
--       file is safe to run either way — read the §3 output to see which half
--       took effect.
--
--       Nothing breaks while the jobs are absent. A missing reminder means
--       nobody is nudged on the 5th; a missing sweep means monthly reports are
--       KEPT rather than deleted. Both are the safe direction to fail.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  REALTIME ON NOTIFICATIONS
--
-- Realtime respects RLS, and `notif_select_own` restricts rows to
-- `user_id = auth.uid()` — so a client subscribed to this table receives only
-- its own notifications, not the whole stream.
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname = 'supabase_realtime'
       AND schemaname = 'public'
       AND tablename = 'in_app_notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE in_app_notifications;
  END IF;
END $$;

-- REPLICA IDENTITY FULL so an UPDATE (marking read) carries the old row too.
-- Without it the client sees the change but cannot tell which notification it
-- was, and the badge would not clear until a refetch.
ALTER TABLE in_app_notifications REPLICA IDENTITY FULL;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  SCHEDULED JOBS
-- ═══════════════════════════════════════════════════════════════════════════

-- Nudge any in-charge who has not filed last month's Rudad.
--
-- Runs on the 5th, and asks about the PREVIOUS month — on the 5th of March
-- what is overdue is February, not March, which has barely started.
--
-- One notification per person per month: the WHERE clause checks for an
-- existing unread reminder so a re-run does not stack them up.
CREATE OR REPLACE FUNCTION remind_missing_rudad()
RETURNS INT AS $$
DECLARE
  v_month INT := EXTRACT(MONTH FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_year  INT := EXTRACT(YEAR  FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_sent  INT := 0;
  r       RECORD;
BEGIN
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


-- Delete the monthly reports a Nazim has acknowledged, once the 10 days are up.
--
-- ⚠️ ONLY EVER TOUCHES A YEAR THE NAZIM ACKNOWLEDGED. `deletion_scheduled_at`
-- is NULL until they do, and this reads that column — an unacknowledged year
-- keeps its reports forever. That is the safety property the whole flow rests
-- on, so the WHERE clause is deliberately narrow: acknowledged, yearly, due,
-- and only the monthlies belonging to that same year and report type.
--
-- The yearly report itself is never deleted.
CREATE OR REPLACE FUNCTION sweep_acknowledged_rudad()
RETURNS INT AS $$
DECLARE
  v_deleted INT := 0;
  y         RECORD;
  n         INT;
BEGIN
  FOR y IN
    SELECT id, year, report_type
      FROM rudad_reports
     WHERE is_yearly
       AND nazim_acknowledged
       AND deletion_scheduled_at IS NOT NULL
       AND deletion_scheduled_at <= NOW()
  LOOP
    DELETE FROM rudad_reports
     WHERE NOT is_yearly
       AND year = y.year
       AND report_type = y.report_type;
    GET DIAGNOSTICS n = ROW_COUNT;
    v_deleted := v_deleted + n;

    INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
    SELECT p.id, p.full_name, 'monthly_rudad_swept', 'rudad_reports', y.id,
           jsonb_build_object('year', y.year, 'report_type', y.report_type,
                              'deleted', n)
      FROM profiles p WHERE p.role = 'nazim' AND p.is_active LIMIT 1;

    -- Clearing the schedule stops the same year being swept again on the next
    -- run, which would produce a stream of audit rows deleting nothing.
    UPDATE rudad_reports SET deletion_scheduled_at = NULL WHERE id = y.id;
  END LOOP;

  RETURN v_deleted;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION sweep_acknowledged_rudad()
  FROM PUBLIC, anon, authenticated;


-- Schedule them, IF pg_cron is installed. Skips silently otherwise so this
-- file runs cleanly on a project that has not enabled the extension.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.unschedule('muqaddim-rudad-reminder')
      WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'muqaddim-rudad-reminder');
    PERFORM cron.unschedule('muqaddim-rudad-sweep')
      WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'muqaddim-rudad-sweep');

    -- 09:00 on the 5th of each month.
    PERFORM cron.schedule('muqaddim-rudad-reminder', '0 9 5 * *',
                          'SELECT remind_missing_rudad()');
    -- Daily at 02:00 — the sweep is idempotent, so a missed day costs nothing.
    PERFORM cron.schedule('muqaddim-rudad-sweep', '0 2 * * *',
                          'SELECT sweep_acknowledged_rudad()');
  END IF;
END $$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'realtime on notifications' AS check,
       CASE WHEN EXISTS (
         SELECT 1 FROM pg_publication_tables
          WHERE pubname = 'supabase_realtime'
            AND tablename = 'in_app_notifications')
       THEN 'OK' ELSE 'FAIL' END AS status;

SELECT 'pg_cron installed' AS check,
       CASE WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron')
            THEN 'yes — jobs scheduled below'
            ELSE 'NO — enable it in Dashboard > Database > Extensions, then '
                 'run this file again. Nothing is broken meanwhile: reminders '
                 'are not sent and NOTHING is deleted.' END AS status;

-- Both jobs, if pg_cron is present. Expect two rows, or none.
SELECT jobname, schedule, command
FROM cron.job
WHERE jobname LIKE 'muqaddim-rudad-%'
ORDER BY jobname;

-- Neither routine may be callable by a client.
SELECT proname,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       CASE WHEN has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('remind_missing_rudad', 'sweep_acknowledged_rudad')
ORDER BY proname;
