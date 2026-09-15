-- 203 — ONE PUSH CALL PER MESSAGE, NOT PER PERSON.
--
-- ── ⚠️ WHAT WAS ACTUALLY WRONG ────────────────────────────────────────────
--
-- Every notification in this app is written by an `INSERT ... SELECT` that
-- gives an identical title and body to everyone who should see it — a halqa's
-- Nazims, a circle's members, everyone with a Rudad due. One statement, many
-- rows.
--
-- `trg_push_notification` was `FOR EACH ROW`. So a single announcement to a
-- halqa of 500 became:
--
--     500 rows queued in pg_net
--     500 invocations of send-push
--     500 cold isolates each minting the SAME OAuth token
--     500 separate queries of user_devices
--
-- The Edge Function already carries a comment explaining that Google's token
-- endpoint rate-limits and that minting per call is how you get 429s that look
-- like FCM being down. The per-isolate cache it added cannot help here: a
-- cache is per isolate, and this spawns a new isolate per recipient. The storm
-- it was written to prevent simply arrives through a different door.
--
-- ── WHAT THIS DOES ────────────────────────────────────────────────────────
--
-- The trigger becomes statement-level and groups the inserted rows by the
-- message itself. One HTTP post per distinct message, carrying `recipients`.
-- Everything in front of FCM is then paid once instead of N times.
--
-- FCM still needs one call per device token — the v1 API retired its batch
-- endpoint, and topics would mean subscribing every device to a halqa topic,
-- which is a larger change than this is worth. What disappears is the queue
-- depth, the isolates, the token mints and the device queries.
--
-- ⚠️ DEPLOY THE EDGE FUNCTION FIRST. `send-push` accepts BOTH shapes — a bare
-- `user_id` as before, and the new `recipients` array — so the function is
-- safe to deploy ahead of this patch. The reverse is not true: this patch
-- sending `recipients` to a function that only reads `user_id` delivers
-- nothing, silently, which is this project's documented worst failure shape.
--
-- Chunked at 500 recipients per call so one enormous insert cannot build a
-- single oversized request body.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE TRIGGER FUNCTION, BATCHED
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION push_notification_to_devices()
RETURNS TRIGGER AS $$
DECLARE
  v_url TEXT;
  v_key TEXT;
  r     RECORD;
BEGIN
  SELECT value INTO v_url FROM app_settings WHERE key = 'push_function_url';
  SELECT value INTO v_key FROM app_settings WHERE key = 'push_function_key';

  -- Not configured yet is an ordinary state, not an error — 127 §4.
  IF v_url IS NULL OR v_key IS NULL THEN
    RETURN NULL;
  END IF;

  BEGIN
    FOR r IN
      WITH numbered AS (
        SELECT user_id,
               title,
               body,
               type,
               COALESCE(data, '{}'::jsonb) AS data,
               -- 500 per call. Grouped by the message first, so two different
               -- messages in one statement never share a chunk.
               (row_number() OVER (
                  PARTITION BY title, body, type, COALESCE(data, '{}'::jsonb)
                  ORDER BY user_id) - 1) / 500 AS chunk
          FROM inserted
         WHERE user_id IS NOT NULL
      )
      SELECT title, body, type, data, chunk,
             array_agg(user_id) AS recipients
        FROM numbered
       GROUP BY title, body, type, data, chunk
    LOOP
      -- ⚠️ `net.http_post`, NOT `extensions.net.http_post`. pg_net creates its
      -- own `net` schema regardless of what `CREATE EXTENSION ... WITH SCHEMA`
      -- names, and Postgres reads a three-part name as
      -- `database.schema.function` — so the `extensions.` form is a
      -- cross-database reference that fails 0A000 every time, is swallowed by
      -- the EXCEPTION block below, and delivers nothing while every check
      -- stays green. That is patch 128, by name, and this patch reintroduced
      -- it by copying 127's text instead of 128's correction. The dry run
      -- caught it because it counts queued rows rather than asserting that
      -- nothing blew up.
      PERFORM net.http_post(
        url     := v_url,
        headers := jsonb_build_object(
          'Content-Type',  'application/json',
          'Authorization', 'Bearer ' || v_key
        ),
        body    := jsonb_build_object(
          'recipients', to_jsonb(r.recipients),
          'title',      r.title,
          'body',       r.body,
          'type',       r.type,
          'data',       r.data
        )
      );
    END LOOP;
  EXCEPTION WHEN OTHERS THEN
    -- Swallowed on purpose, unchanged from 127 §4: a push that cannot be sent
    -- must not roll back the notification it was describing.
    RAISE WARNING 'push_notification_to_devices: % (%)', SQLERRM, SQLSTATE;
  END;

  RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
   SET search_path = public, extensions, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE TRIGGER ITSELF
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ DROPPED AND RECREATED, NOT ALTERED. The `inserted` transition table only
-- exists if the trigger DECLARES it, so replacing the function alone would
-- leave the body referring to a relation that is not in scope.
DROP TRIGGER IF EXISTS trg_push_notification ON in_app_notifications;
CREATE TRIGGER trg_push_notification
  AFTER INSERT ON in_app_notifications
  REFERENCING NEW TABLE AS inserted
  FOR EACH STATEMENT EXECUTE FUNCTION push_notification_to_devices();


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_level BOOLEAN;
  v_trans BOOLEAN;
BEGIN
  SELECT (tgtype & 1) = 0,                       -- bit 0 set = FOR EACH ROW
         tgnewtable IS NOT NULL
    INTO v_level, v_trans
    FROM pg_trigger
   WHERE tgrelid = 'in_app_notifications'::regclass
     AND tgname  = 'trg_push_notification';

  IF v_level IS NULL THEN
    RAISE EXCEPTION 'FAIL  §3 trg_push_notification is missing';
  END IF;
  IF NOT v_level THEN
    RAISE EXCEPTION 'FAIL  §3 trg_push_notification is still FOR EACH ROW — '
                    'the fan-out is still one call per recipient';
  END IF;
  RAISE NOTICE 'OK    §3 trg_push_notification is FOR EACH STATEMENT';

  IF NOT v_trans THEN
    RAISE EXCEPTION 'FAIL  §3 no NEW TABLE declared, so `inserted` is not in '
                    'scope and every push will raise instead of sending';
  END IF;
  RAISE NOTICE 'OK    §3 the `inserted` transition table is declared';

  -- ⚠️ PATCH 128, ASSERTED RATHER THAN REMEMBERED. `extensions.net.http_post`
  -- is a cross-database reference that fails 0A000 on every call and is
  -- swallowed by the function's own EXCEPTION block, so push dies silently
  -- while every check reports OK. This patch reintroduced it once already.
  --
  -- Comments are STRIPPED before the check: `prosrc` carries them, and the
  -- comment above the call names the very string being searched for. This
  -- check failed on its own documentation the first time it ran.
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'public' AND p.proname = 'push_notification_to_devices'
       AND regexp_replace(p.prosrc, '--[^' || chr(10) || ']*', '', 'g')
           LIKE '%extensions.net.http_post%') THEN
    RAISE EXCEPTION 'FAIL  §3 the function calls extensions.net.http_post — '
                    'a cross-database reference that silently sends nothing';
  END IF;
  RAISE NOTICE 'OK    §3 the pg_net call is schema-qualified as net.http_post';
END;
$verify$;
