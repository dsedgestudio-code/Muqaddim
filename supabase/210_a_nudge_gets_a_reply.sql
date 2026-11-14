-- 210 — A NUDGE GETS A REPLY.
--
-- Enables recipients of a Nazim nudge to reply with a custom message.
-- The Nazim is notified via in_app_notifications and can review replies.

BEGIN;

CREATE TABLE IF NOT EXISTS nudge_replies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nudge_id uuid NOT NULL REFERENCES nazim_nudges(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES auth.users(id),
  sender_name text,
  message text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  halqa_id uuid REFERENCES halqas(id) DEFAULT my_halqa_id()
);

ALTER TABLE nudge_replies ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON nudge_replies FROM anon;
GRANT SELECT, INSERT ON nudge_replies TO authenticated;

DROP POLICY IF EXISTS "nudge_replies_select" ON nudge_replies;
CREATE POLICY "nudge_replies_select" ON nudge_replies FOR SELECT
USING (
  auth.uid() IS NOT NULL AND (
    is_nazim() OR
    sender_id = auth.uid()
  )
);

DROP POLICY IF EXISTS "nudge_replies_insert" ON nudge_replies;
CREATE POLICY "nudge_replies_insert" ON nudge_replies FOR INSERT
WITH CHECK (
  auth.uid() IS NOT NULL AND
  sender_id = auth.uid()
);

-- ═══════════════════════════════════════════════════════════════════════════
-- §2  NOTIFY THE NAZIM ON REPLY
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION trigger_nudge_reply_notify() RETURNS TRIGGER AS $$
DECLARE
  v_nazim UUID;
  v_sender TEXT;
BEGIN
  -- Resolve the sender's full name if not supplied
  IF NEW.sender_name IS NULL OR btrim(NEW.sender_name) = '' THEN
    SELECT full_name INTO v_sender FROM profiles WHERE id = NEW.sender_id;
  ELSE
    v_sender := NEW.sender_name;
  END IF;

  -- Notify the Nazim(s) of this halqa
  FOR v_nazim IN
    SELECT id FROM profiles
     WHERE role = 'nazim' AND is_active
       AND (NEW.halqa_id IS NULL OR halqa_id = NEW.halqa_id)
       AND id <> NEW.sender_id
  LOOP
    INSERT INTO in_app_notifications (user_id, title, body, type, data)
    VALUES (
      v_nazim,
      COALESCE(NULLIF(btrim(v_sender), ''), 'A member') || ' replied to your nudge',
      CASE WHEN length(NEW.message) > 160
           THEN regexp_replace(left(NEW.message, 160), '\s\S*$', '') || '…'
           ELSE NEW.message END,
      'nudge_reply',
      jsonb_build_object('nudge_id', NEW.nudge_id, 'reply_id', NEW.id)
    );
  END LOOP;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS trg_nudge_reply_notify ON nudge_replies;
CREATE TRIGGER trg_nudge_reply_notify
  AFTER INSERT ON nudge_replies
  FOR EACH ROW EXECUTE FUNCTION trigger_nudge_reply_notify();

COMMIT;
