-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — IS pg_cron ACTUALLY WORKING?
--
-- A TOOL, NOT A MIGRATION. Read-only. Paste into the Supabase SQL editor and
-- run the whole thing; every block prints its own OK/FAIL.
--
-- ── WHY THIS EXISTS SEPARATELY FROM 99h §3 ────────────────────────────────
--
-- `99h_rudad_jobs.sql` §3 checks that the jobs EXIST — jobname, schedule,
-- command. It never checks whether one has ever RUN, or whether the run
-- succeeded. A job erroring every night at 02:00 passes that check perfectly:
-- it is scheduled, it is correct, and it does nothing.
--
-- Patch 107 is the standing proof that the SQL files can disagree with the
-- database and the database is what matters. So this asks the database.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── 1. Is the extension installed at all, and where? ───────────────────────
--
-- On Supabase pg_cron installs into the `postgres` database. If you are
-- connected to a different one, the jobs below will be invisible even though
-- they exist.
SELECT '1. pg_cron installed' AS check,
       COALESCE((SELECT extversion FROM pg_extension WHERE extname = 'pg_cron'),
                'NOT INSTALLED') AS version,
       current_database() AS you_are_connected_to,
       CASE WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron')
            THEN 'OK' ELSE 'FAIL — nothing below will return rows' END AS status;


-- ── 2. The jobs themselves ─────────────────────────────────────────────────
--
-- ⚠️ `database` IS THE COLUMN THAT SILENTLY KILLS A JOB. pg_cron connects to
-- the database named here to run the command. If it is not the database the
-- Muqaddim tables live in, the job fires on schedule, fails to find the
-- function, and logs an error nobody reads. `active` false is the other one.
--
-- Expect two rows: muqaddim-rudad-reminder (0 9 5 * *) and
-- muqaddim-rudad-sweep (0 2 * * *). NO ROWS means 99h's scheduling block was
-- skipped — see block 5.
SELECT '2. scheduled jobs' AS check,
       jobid, jobname, schedule, active, database, username, command,
       CASE WHEN NOT active            THEN 'FAIL — job is inactive'
            WHEN database IS DISTINCT FROM current_database()
                                        THEN 'FAIL — wrong database'
            ELSE 'OK' END AS status
FROM cron.job
ORDER BY jobname;


-- ── 3. Has any of them ever actually run, and did it work? ────────────────
--
-- THIS IS THE CHECK 99h DOES NOT DO.
--
-- `cron.job_run_details` needs pg_cron >= 1.4; the guard keeps this file
-- runnable on older installs instead of erroring out halfway.
--
-- `status` is 'succeeded' or 'failed'. Read `return_message` on any failure —
-- permission denied and "function does not exist" are the two usual answers,
-- and they mean opposite things.
DO $$
BEGIN
  IF to_regclass('cron.job_run_details') IS NULL THEN
    RAISE NOTICE '3. run history — UNAVAILABLE (pg_cron < 1.4). '
                 'Cannot tell whether any job has ever succeeded.';
  END IF;
END $$;

SELECT '3. last 20 runs' AS check,
       j.jobname, d.status, d.start_time, d.end_time, d.return_message
FROM cron.job_run_details d
JOIN cron.job j ON j.jobid = d.jobid
ORDER BY d.start_time DESC
LIMIT 20;

-- Same thing summarised: has each job EVER succeeded?
SELECT '3b. per job' AS check,
       j.jobname,
       COUNT(d.*)                                        AS runs,
       COUNT(*) FILTER (WHERE d.status = 'succeeded')     AS succeeded,
       COUNT(*) FILTER (WHERE d.status = 'failed')        AS failed,
       MAX(d.start_time)                                  AS last_run,
       CASE WHEN COUNT(d.*) = 0
              THEN 'NOT YET RUN — normal if scheduled recently or the '
                   'schedule has not come round yet'
            WHEN COUNT(*) FILTER (WHERE d.status = 'succeeded') = 0
              THEN 'FAIL — has run and has NEVER succeeded'
            ELSE 'OK' END AS status
FROM cron.job j
LEFT JOIN cron.job_run_details d ON d.jobid = j.jobid
GROUP BY j.jobname
ORDER BY j.jobname;


-- ── 4. Do the functions the jobs call still exist, and are they locked? ────
--
-- A job can be perfectly scheduled against a function that a later replay
-- dropped. Expect two rows, both with authenticated_may_call = false.
SELECT '4. job targets' AS check,
       proname,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       CASE WHEN has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'FAIL — a client can call this directly'
            ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('remind_missing_rudad', 'sweep_acknowledged_rudad')
ORDER BY proname;

-- Missing entirely? This returns the ones that are GONE.
SELECT '4b. missing functions' AS check, f.name AS missing
FROM (VALUES ('remind_missing_rudad'), ('sweep_acknowledged_rudad')) AS f(name)
WHERE NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = f.name);


-- ── 5. The likeliest failure, and it leaves no trace ──────────────────────
--
-- 99h schedules the jobs inside `IF EXISTS (SELECT 1 FROM pg_extension WHERE
-- extname = 'pg_cron')`. That test ran ONCE, when 99h was applied.
--
-- If pg_cron was enabled AFTER 99h ran, the block skipped itself silently and
-- nothing will ever schedule those jobs — 99h is not re-run on its own. The
-- file says so in its own §3 output: "enable it, then run this file again".
--
-- So: extension present + zero muqaddim jobs = 99h needs re-running. It is
-- idempotent and unschedules before scheduling, so re-running is safe.
SELECT '5. was 99h run after pg_cron was enabled?' AS check,
       EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') AS ext_present,
       (SELECT COUNT(*) FROM cron.job WHERE jobname LIKE 'muqaddim-%') AS muqaddim_jobs,
       CASE
         WHEN NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron')
           THEN 'pg_cron not installed — enable it, then run 99h again'
         WHEN (SELECT COUNT(*) FROM cron.job WHERE jobname LIKE 'muqaddim-%') = 0
           THEN 'FAIL — extension is on but no jobs exist. 99h was applied '
                'BEFORE pg_cron was enabled and skipped its own scheduling '
                'block. Re-run 99h_rudad_jobs.sql; it is idempotent.'
         ELSE 'OK' END AS status;
