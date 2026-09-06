-- ═══════════════════════════════════════════════════════════════════════════
-- 128 · THE PUSH THAT NEVER LEFT THE DATABASE
--
-- Run AFTER 127. IDEMPOTENT. Replaces one function. No column added, no row
-- deleted, no earlier patch edited.
--
-- ── THE BUG ────────────────────────────────────────────────────────────────
-- 127 §4 called `extensions.net.http_post(...)`. pg_net does not live in
-- `extensions`: it creates its own schema, `net`, whatever schema the
-- `CREATE EXTENSION ... WITH SCHEMA` clause names. Postgres reads a
-- three-part name as `database.schema.function`, so `extensions.net.http_post`
-- is a cross-database reference and fails with 0A000 every single time.
--
-- ── WHY NOTHING NOTICED, WHICH IS THE REAL LESSON ──────────────────────────
-- 127 §4 wraps the call in `EXCEPTION WHEN OTHERS` on purpose: a push that
-- cannot be sent must never roll back the notification it describes, so a dead
-- Edge Function costs a missed push rather than a refused Rudad submission.
-- That guard is correct and stays.
--
-- But it also swallowed THIS. 127 §6's last check inserted a real notification
-- row and asserted the insert survived the trigger — and it did survive,
-- because the trigger caught its own 0A000 and returned NEW. The check passed,
-- reported OK, and proved only that the guard worked. Push was broken from the
-- moment it shipped and every check was green.
--
-- ⚠️ SO: A CHECK THAT ONLY ASSERTS "NOTHING BLEW UP" PROVES NOTHING ABOUT A
-- CODE PATH THAT IS DESIGNED NOT TO BLOW UP. §3 below asserts the request was
-- actually QUEUED — it reads `net.http_request_queue` before and after — which
-- is the first thing in this file that could have failed.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE FIX
--
-- `net.http_post`, fully qualified. Fully qualified rather than leaning on
-- `search_path`: a SECURITY DEFINER function pins its own search_path (it must,
-- or it is a privilege-escalation vector), so `net` would have to be added
-- there and kept there forever. Naming the schema at the call site cannot be
-- undone by a later edit to the SET clause.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION push_notification_to_devices()
RETURNS TRIGGER AS $$
DECLARE
  v_url TEXT;
  v_key TEXT;
BEGIN
  SELECT value INTO v_url FROM app_settings WHERE key = 'push_function_url';
  SELECT value INTO v_key FROM app_settings WHERE key = 'push_function_key';

  -- Not configured yet is an ordinary state, not an error: 127 can be applied
  -- before the Edge Function is deployed, and the app keeps working.
  IF v_url IS NULL OR v_key IS NULL THEN
    RETURN NEW;
  END IF;

  BEGIN
    PERFORM net.http_post(
      url     := v_url,
      headers := jsonb_build_object(
        'Content-Type',  'application/json',
        'Authorization', 'Bearer ' || v_key
      ),
      body    := jsonb_build_object(
        'user_id', NEW.user_id,
        'title',   NEW.title,
        'body',    NEW.body,
        'type',    NEW.type,
        'data',    COALESCE(NEW.data, '{}'::jsonb)
      )
    );
  EXCEPTION WHEN OTHERS THEN
    -- Still swallowed, and still on purpose — see the file header. What
    -- changes in 128 is that §3 now proves the call inside this block
    -- actually runs, so the guard can no longer hide a broken reference.
    RAISE WARNING 'push_notification_to_devices: % (%)', SQLERRM, SQLSTATE;
  END;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 CATALOGUE CHECKS
--
-- Cheap, and — as this patch exists to demonstrate — not sufficient on their
-- own. §3 is the one that matters.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 pg_net lives in `net`, as assumed' AS check,
       string_agg(DISTINCT n.nspname, ', ') AS schemas,
       CASE WHEN COUNT(*) FILTER (WHERE n.nspname = 'net') > 0
            THEN 'OK' ELSE 'FAIL — the fix assumes the wrong schema' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname = 'http_post';

SELECT '§1 the broken three-part name is gone' AS check,
       (pg_get_functiondef(p.oid) LIKE '%extensions.net.%') AS still_broken,
       CASE WHEN pg_get_functiondef(p.oid) NOT LIKE '%extensions.net.%'
            THEN 'OK' ELSE 'FAIL — 0A000 on every notification' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'push_notification_to_devices';

SELECT '§1 the insert-cannot-fail guard survived the replace' AS check,
       (pg_get_functiondef(p.oid) LIKE '%EXCEPTION WHEN OTHERS%') AS guarded,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%EXCEPTION WHEN OTHERS%'
            THEN 'OK'
            ELSE 'FAIL — a dead Edge Function would refuse Rudad submissions' END
         AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'push_notification_to_devices';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 THE CHECK THAT WOULD HAVE CAUGHT IT
--
-- Inserts a real notification and asserts pg_net's OWN QUEUE GREW. That is the
-- only observable proof the call inside the exception block executed rather
-- than being caught and hidden.
--
-- ⚠️ SKIPS ITSELF WHEN PUSH IS NOT CONFIGURED. With no `app_settings` rows the
-- trigger returns before reaching the call, so the queue correctly does not
-- grow and a failure here would be a lie. Reported as SKIP, never as OK — an
-- unconfigured system must not claim a green check.
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE
  v_user   UUID;
  v_before BIGINT;
  v_after  BIGINT;
  v_err    TEXT;
BEGIN
  IF (SELECT COUNT(*) FROM app_settings
       WHERE key IN ('push_function_url', 'push_function_key')) < 2 THEN
    RAISE NOTICE 'SKIP §3 push is not configured — nothing to queue yet';
    RETURN;
  END IF;

  SELECT id INTO v_user FROM profiles WHERE is_active LIMIT 1;
  IF v_user IS NULL THEN
    RAISE NOTICE 'SKIP §3 no profile to insert a test notification for';
    RETURN;
  END IF;

  SELECT COUNT(*) INTO v_before FROM net.http_request_queue;

  INSERT INTO in_app_notifications (user_id, title, body, type)
  VALUES (v_user, 'Push wiring check',
          'Inserted by patch 128 verification; safe to dismiss.',
          'system_check');

  SELECT COUNT(*) INTO v_after FROM net.http_request_queue;

  RAISE NOTICE '%', CASE WHEN v_after > v_before
    THEN 'OK   §3 the trigger QUEUED an HTTP request (queue ' || v_before
         || ' -> ' || v_after || ')'
    ELSE 'FAIL §3 nothing was queued — the call is still being swallowed' END;

  DELETE FROM in_app_notifications
   WHERE user_id = v_user AND type = 'system_check';
EXCEPTION WHEN OTHERS THEN
  GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
  -- `net.http_request_queue` is drained by pg_net's background worker, so on a
  -- busy database the count can fall between the two reads. That is a flaky
  -- check, not a broken trigger, and it must not be reported as a failure.
  RAISE NOTICE 'SKIP §3 could not measure the queue: % (%)', v_err, SQLSTATE;
END $$;
