-- ═══════════════════════════════════════════════════════════════════════════
-- 127 · A NOTIFICATION THAT REACHES A CLOSED PHONE
--
-- Run AFTER 126. IDEMPOTENT. Adds `user_devices`, one registration RPC, and a
-- trigger that fans every `in_app_notifications` row out to that user's
-- devices over FCM. No column dropped, no row deleted, no earlier patch edited.
--
-- ── WHAT WAS ACTUALLY BROKEN ───────────────────────────────────────────────
-- Audited 2026-09-05: exactly ONE thing in this app reached a closed phone,
-- and it was the locally scheduled adhan. Everything else called a
-- "notification" — a filed Rudad, the monthly reminder, a wall post, a budget
-- decision — was a row in `in_app_notifications` surfaced by a Realtime
-- subscription. Realtime is a WebSocket the running process holds. Kill the
-- app and the socket dies with it, so those notifications were badges you
-- could only discover by opening the app you were meant to be told to open.
--
-- ── THE TRIGGER IS ON THE TABLE, NOT ON EACH FEATURE ───────────────────────
-- Every writer in this schema already funnels through `in_app_notifications`:
-- `notify_user()` (99g), the Rudad submit trigger (99g), the monthly reminder
-- (99h), the budget decisions (99q), the wall fan-outs (99t/99u/99v) and the
-- join-request approval (99w). One AFTER INSERT trigger on that table means
-- every one of them gains push at once, and — the part that matters — so does
-- every notification type added later, with no second integration to remember.
--
-- ⚠️ SO THE RULE IS: IF IT SHOULD REACH A PHONE, WRITE AN
-- `in_app_notifications` ROW. Nothing else needs doing. A feature that invents
-- its own delivery path is the thing this design exists to prevent.
--
-- ── ⚠️ THE ADHAN IS NOT MOVING TO PUSH, AND THAT IS DELIBERATE ─────────────
-- It was asked for. It would make the adhan worse. A prayer alarm has to fire
-- at an exact local instant with no network — on a phone in a basement, in
-- flight mode, on a dead Wi-Fi. FCM delivery is best-effort: Android collapses
-- and delays messages in Doze, iOS throttles by priority budget, and neither
-- guarantees a delivery time. `AdhanAlarm` already schedules a real OS alarm
-- with `exactAllowWhileIdle`, which is the strongest timing guarantee either
-- platform offers and needs no connection at all.
--
-- Push is the right pipe for "something happened elsewhere". A clock is not
-- something that happens elsewhere.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 pg_net
--
-- The trigger has to make an HTTP call, and Postgres cannot do that alone.
-- `pg_net` is available on this project (0.20.4) and not installed; it queues
-- the request and returns immediately, which is the property that matters —
-- see §4 on why a synchronous call here would be a liability.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE DEVICES
--
-- One row per (user, device). A person with a phone and a tablet gets both.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS user_devices (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,

  -- ⚠️ UNIQUE ON THE TOKEN ALONE, NOT ON (user_id, token). FCM tokens are
  -- issued per app-install, not per account: when a second person signs in on
  -- a borrowed phone, FCM hands the app the SAME token it gave the first. A
  -- composite key would keep both rows and every notification for the first
  -- person would go on ringing the phone the second person is now holding.
  -- One row per token means the upsert MOVES it, which is the correct
  -- behaviour and the reason this constraint is shaped this way.
  fcm_token   TEXT NOT NULL UNIQUE,

  platform    TEXT NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Touched on every registration, so a token nothing has refreshed in months
  -- can be pruned later. Not pruned here: nothing knows yet what "stale"
  -- means for this organisation, and guessing would delete live devices.
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_user_devices_user ON user_devices(user_id);

ALTER TABLE user_devices ENABLE ROW LEVEL SECURITY;

-- ⚠️ RLS ON WITH NO POLICY IS DENY-ALL. Both policies are created in the same
-- breath as the ENABLE — `weekly_challenges` sat enabled-and-policyless for
-- months and the feature behind it was silently dead.
DROP POLICY IF EXISTS "devices_select_own" ON user_devices;
DROP POLICY IF EXISTS "devices_delete_own" ON user_devices;

-- A person may see and remove their own devices. There is no INSERT or UPDATE
-- policy on purpose: registration goes through §3's definer function, which
-- is what lets it MOVE a token off another account. A client-side upsert
-- could not do that without a policy permitting writes to somebody else's row.
CREATE POLICY "devices_select_own" ON user_devices FOR SELECT
  USING (user_id = auth.uid());
CREATE POLICY "devices_delete_own" ON user_devices FOR DELETE
  USING (user_id = auth.uid());

-- Postgres grants the full ACL to `anon` and `authenticated` by default, and
-- TRUNCATE is NOT filtered by RLS — a hole this project has closed twice
-- before (118 §2 on the leaderboard tables). Revoke everything, grant back
-- only what the policies above are for.
REVOKE ALL ON user_devices FROM PUBLIC, anon, authenticated;
GRANT SELECT, DELETE ON user_devices TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 REGISTRATION
--
-- ⚠️ THIS MOVES A TOKEN, IT DOES NOT JUST INSERT ONE. See the UNIQUE
-- constraint's own note: FCM issues one token per install, so signing a second
-- account in on the same phone must TAKE the token from the first. The
-- `ON CONFLICT (fcm_token) DO UPDATE SET user_id = ...` below is that move,
-- and it is why this is a definer function rather than a client upsert.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS register_device(TEXT, TEXT);
CREATE FUNCTION register_device(p_token TEXT, p_platform TEXT)
RETURNS VOID AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'register_device: not signed in' USING ERRCODE = '42501';
  END IF;
  IF p_platform NOT IN ('android', 'ios', 'web') THEN
    RAISE EXCEPTION 'register_device: unknown platform %', p_platform
      USING ERRCODE = '22023';
  END IF;
  IF p_token IS NULL OR length(p_token) < 20 THEN
    -- A short token is a bug in the caller, not a device. Rejected loudly:
    -- a junk row here means a notification that silently goes nowhere.
    RAISE EXCEPTION 'register_device: implausible token' USING ERRCODE = '22023';
  END IF;

  INSERT INTO user_devices (user_id, fcm_token, platform)
  VALUES (auth.uid(), p_token, p_platform)
  ON CONFLICT (fcm_token) DO UPDATE
    SET user_id      = auth.uid(),
        platform     = EXCLUDED.platform,
        last_seen_at = NOW();
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER
   SET search_path = public, pg_temp;

-- Signing out. Not a DELETE policy call from the client, because the row may
-- by then belong to nobody the client can prove it owns — and because a
-- device that is signed out must stop ringing whatever the RLS says.
DROP FUNCTION IF EXISTS unregister_device(TEXT);
CREATE FUNCTION unregister_device(p_token TEXT)
RETURNS VOID AS $$
  DELETE FROM user_devices WHERE fcm_token = p_token;
$$ LANGUAGE sql VOLATILE SECURITY DEFINER
   SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION register_device(TEXT, TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION register_device(TEXT, TEXT) TO authenticated;
REVOKE EXECUTE ON FUNCTION unregister_device(TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION unregister_device(TEXT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 THE FAN-OUT
--
-- ⚠️ THE EDGE FUNCTION'S URL AND KEY LIVE IN A SETTINGS TABLE, NOT IN THIS
-- FILE. A service-role key pasted into a patch is a key committed to git — the
-- exact hazard that held this project's commits for a week in August. §5 tells
-- the operator what to insert, and the trigger reads it at call time so
-- rotating the key is an UPDATE rather than a redeploy.
--
-- ⚠️ AND THE TRIGGER MUST NOT FAIL THE INSERT. `net.http_post` queues and
-- returns immediately, so a dead Edge Function costs a missed push, never a
-- refused Rudad submission. The EXCEPTION block below is the second wall:
-- if the settings row is missing entirely, the notification row still commits
-- and the app still shows the badge. Push is an enhancement to a system that
-- already worked without it, and it must never become a way to break that
-- system.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS app_settings (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

ALTER TABLE app_settings ENABLE ROW LEVEL SECURITY;
-- No policy at all: deny-all, deliberately. This table holds a service-role
-- key. Only SECURITY DEFINER functions read it, and they bypass RLS.
REVOKE ALL ON app_settings FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION push_notification_to_devices()
RETURNS TRIGGER AS $$
DECLARE
  v_url TEXT;
  v_key TEXT;
BEGIN
  SELECT value INTO v_url FROM app_settings WHERE key = 'push_function_url';
  SELECT value INTO v_key FROM app_settings WHERE key = 'push_function_key';

  -- Not configured yet is an ordinary state, not an error: this patch can be
  -- applied before the Edge Function is deployed, and the app keeps working.
  IF v_url IS NULL OR v_key IS NULL THEN
    RETURN NEW;
  END IF;

  BEGIN
    PERFORM extensions.net.http_post(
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
    -- Swallowed on purpose. See this section's header: a push that cannot be
    -- sent must not roll back the notification it was describing.
    RAISE WARNING 'push_notification_to_devices: % (%)', SQLERRM, SQLSTATE;
  END;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, extensions, pg_temp;

DROP TRIGGER IF EXISTS trg_push_notification ON in_app_notifications;
CREATE TRIGGER trg_push_notification
  AFTER INSERT ON in_app_notifications
  FOR EACH ROW EXECUTE FUNCTION push_notification_to_devices();


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 WHAT THE OPERATOR MUST DO
--
-- The two rows below are NOT inserted here, because one of them is a
-- service-role key and this file is committed to git. Run these by hand once
-- the Edge Function is deployed, substituting the real values:
--
--   INSERT INTO app_settings (key, value) VALUES
--     ('push_function_url', 'https://<project-ref>.supabase.co/functions/v1/send-push'),
--     ('push_function_key', '<the service_role key>')
--   ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
--
-- Until then everything below works and no push is sent — §4's guard makes
-- that a quiet no-op rather than a failure.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §6 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 pg_net is installed' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_extension WHERE extname = 'pg_net';

SELECT '§2 user_devices has RLS ON and at least one policy' AS check,
       (SELECT COUNT(*) FROM pg_policies WHERE tablename = 'user_devices') AS policies,
       CASE WHEN (SELECT relrowsecurity FROM pg_class WHERE relname = 'user_devices')
             AND (SELECT COUNT(*) FROM pg_policies WHERE tablename = 'user_devices') >= 2
            THEN 'OK' ELSE 'FAIL — RLS on with no policy is deny-all' END AS status;

SELECT '§2 the token is unique on its own' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) >= 1 THEN 'OK'
            ELSE 'FAIL — a shared phone would ring for the wrong account' END AS status
FROM pg_indexes
WHERE tablename = 'user_devices' AND indexdef LIKE '%UNIQUE%fcm_token%';

SELECT '§2 anon holds nothing on user_devices' AS check,
       COUNT(*) AS grants,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — TRUNCATE is not filtered by RLS' END AS status
FROM information_schema.role_table_grants
WHERE table_name = 'user_devices' AND grantee = 'anon';

SELECT '§2 authenticated cannot TRUNCATE or INSERT directly' AS check,
       string_agg(privilege_type, ', ' ORDER BY privilege_type) AS held,
       CASE WHEN COUNT(*) FILTER (
              WHERE privilege_type IN ('TRUNCATE', 'INSERT', 'UPDATE')) = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.role_table_grants
WHERE table_name = 'user_devices' AND grantee = 'authenticated';

SELECT '§3 registration functions are definer' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN ('register_device', 'unregister_device')
  AND p.prosecdef;

SELECT '§3 anon cannot register a device' AS check,
       has_function_privilege('anon', 'register_device(TEXT, TEXT)', 'EXECUTE') AS anon_can,
       CASE WHEN NOT has_function_privilege('anon', 'register_device(TEXT, TEXT)', 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§3 registration MOVES a token rather than duplicating it' AS check,
       (pg_get_functiondef(p.oid) LIKE '%ON CONFLICT (fcm_token) DO UPDATE%') AS moves,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%ON CONFLICT (fcm_token) DO UPDATE%'
            THEN 'OK'
            ELSE 'FAIL — a shared phone would ring for the previous account' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'register_device';

SELECT '§4 app_settings is deny-all' AS check,
       (SELECT COUNT(*) FROM pg_policies WHERE tablename = 'app_settings') AS policies,
       CASE WHEN (SELECT relrowsecurity FROM pg_class WHERE relname = 'app_settings')
             AND (SELECT COUNT(*) FROM pg_policies WHERE tablename = 'app_settings') = 0
            THEN 'OK — RLS on, no policy, definer-only reads'
            ELSE 'FAIL — a service-role key must not be client-readable' END AS status;

SELECT '§4 the trigger exists on in_app_notifications' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgname = 'trg_push_notification' AND NOT tgisinternal;

SELECT '§4 the trigger cannot fail the insert it observes' AS check,
       (pg_get_functiondef(p.oid) LIKE '%EXCEPTION WHEN OTHERS%') AS guarded,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%EXCEPTION WHEN OTHERS%'
            THEN 'OK'
            ELSE 'FAIL — a dead Edge Function would refuse Rudad submissions' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'push_notification_to_devices';

SELECT '§5 push settings present?' AS check,
       COUNT(*) AS rows_found,
       CASE WHEN COUNT(*) = 2 THEN 'OK — push is live'
            ELSE 'INFO — not configured yet; §4 no-ops until §5 is run by hand'
       END AS status
FROM app_settings WHERE key IN ('push_function_url', 'push_function_key');

-- ⚠️ THE CHECK THAT ACTUALLY WRITES A ROW. Patch 125 shipped a function that
-- passed twelve catalogue checks and raised on its first real call. This one
-- inserts a notification for a real user and asserts the trigger did not
-- break the insert — the only property of the trigger that matters to
-- anything other than push itself.
DO $$
DECLARE
  v_user UUID;
  v_err  TEXT;
BEGIN
  SELECT id INTO v_user FROM profiles WHERE is_active LIMIT 1;
  IF v_user IS NULL THEN
    RAISE NOTICE 'SKIP §6 no profile to insert a test notification for';
    RETURN;
  END IF;

  BEGIN
    INSERT INTO in_app_notifications (user_id, title, body, type)
    VALUES (v_user, 'Push wiring check',
            'Inserted by patch 127 verification; safe to dismiss.',
            'system_check');
    RAISE NOTICE 'OK   §6 a notification insert survives the push trigger';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §6 the trigger broke the insert: % (%)', v_err, SQLSTATE;
  END;

  -- Cleaned up: a verification row must not sit in somebody's notification
  -- list forever.
  DELETE FROM in_app_notifications
   WHERE user_id = v_user AND type = 'system_check';
END $$;
