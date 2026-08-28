-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — RUDAD (11_RUDAD.md)
--
-- Run AFTER 99f_month_close.sql. IDEMPOTENT. Adds one column to org_members,
-- six to rudad_reports, one to profiles, and one table. Touches no row values
-- except the rank backfill, which sets every existing member to 'member'.
--
-- FOUR GAPS BETWEEN THE SPEC AND THE LIVE SCHEMA
--
--   §1  MEMBER RANK DID NOT EXIST. The templates autofill `rufaqa_count`,
--       `karkunan_count`, `shaheen_count` and `member_count`, and the spec
--       reads them from `members.member_type`. But `members` was replaced by
--       `org_members` in 00_schema, and `org_members.member_type` is
--       CHECK (member_type IN ('circle','pocket')) — it records WHERE someone
--       belongs, not what rank they hold. Nothing stored rank at all.
--
--       Confirmed with the product owner on 2026-08-26: rank belongs on
--       `org_members`, not `profiles`. Pocket members mostly have no app
--       account (`profile_id` IS NULL, rule 20), so ranking profiles would
--       have counted four people in a pocket of thirty — wrong, and wrong
--       quietly.
--
--   §2  `report_type` is 'bazm_summary' in the database and 'bazm' in the
--       spec's Dart. The database name wins: it is already in `rudad_insert`,
--       four SELECT policies and the UNIQUE constraint. The app maps.
--
--   §3  rudad_reports had no completeness, no Nazim annotation, no
--       acknowledgement and no yearly flag — all four are in the spec's flow.
--
--   §4  No `in_app_notifications` table, and no `rudad_streak`.
--
-- NOT DONE HERE, DELIBERATELY
--   * pg_cron jobs (the 5th-of-month reminder, the 10-day deletion sweep).
--     Both need the extension enabled on the project and a schedule owner;
--     that is a dashboard decision, not a migration. The COLUMNS they read are
--     all here, so the jobs are a later two-liner. Nothing silently deletes a
--     report in the meantime, which is the safe failure.
--   * The `rudad-reports` Storage bucket. Same reasoning as the finance
--     report — no bucket is configured, and a migration is the wrong place to
--     set retention policy.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  MEMBER RANK
-- ═══════════════════════════════════════════════════════════════════════════

-- Jamiyat rank, which is what the Rudad counts by. Distinct from
-- `member_type` (circle vs pocket, i.e. where they sit) and from
-- `ceremonial_titles` (display only, no counting).
--
-- Defaults to 'member': it is the broadest rank, and defaulting to it means
-- every existing row is valid immediately and the counts start conservative
-- rather than inventing Rufaqa nobody appointed.
ALTER TABLE org_members ADD COLUMN IF NOT EXISTS rank TEXT;

UPDATE org_members SET rank = 'member' WHERE rank IS NULL;

ALTER TABLE org_members ALTER COLUMN rank SET DEFAULT 'member';
ALTER TABLE org_members ALTER COLUMN rank SET NOT NULL;

ALTER TABLE org_members DROP CONSTRAINT IF EXISTS org_members_rank_check;
ALTER TABLE org_members ADD  CONSTRAINT org_members_rank_check
  CHECK (rank IN ('rufaqa', 'karkunan', 'shaheen', 'member'));

CREATE INDEX IF NOT EXISTS idx_org_members_rank ON org_members(rank);

-- `org_members_view` is what the Dart model reads; without rank here the app
-- cannot see the column at all. Recreated rather than replaced — CREATE OR
-- REPLACE VIEW cannot add a column mid-list.
DROP VIEW IF EXISTS org_members_view;
CREATE VIEW org_members_view WITH (security_invoker = true) AS
SELECT
  om.id, om.profile_id, om.member_type, om.rank, om.circle_id, om.pocket_id,
  om.full_name, om.phone, om.address, om.dormant_email, om.joined_date,
  om.is_active, om.notes, om.created_at, om.updated_at,
  COALESCE(me.streak, 0)         AS streak,
  COALESCE(me.longest_streak, 0) AS longest_streak,
  me.last_attended
FROM org_members om
LEFT JOIN member_engagement me
       ON me.entity_type = 'org_member' AND me.entity_id = om.id;

GRANT SELECT ON org_members_view TO anon, authenticated;

-- §3 of 99 revoked table SELECT on org_members and granted it back column by
-- column, so a new column is invisible until named here.
GRANT SELECT (rank) ON org_members TO authenticated;

-- Rank counts for one scope, for the template autofill.
--
-- A function rather than a view: the app asks for one circle or one pocket at a
-- time, and the shape it wants is four numbers, not a row set to pivot in Dart.
CREATE OR REPLACE FUNCTION rank_counts(p_scope TEXT, p_id UUID)
RETURNS TABLE (rank TEXT, count INT) AS $$
  SELECT om.rank, COUNT(*)::int
    FROM org_members om
   WHERE om.is_active
     AND ((p_scope = 'circle' AND om.circle_id = p_id)
       OR (p_scope = 'pocket' AND om.pocket_id = p_id))
   GROUP BY om.rank;
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION rank_counts(TEXT, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION rank_counts(TEXT, UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  RUDAD REPORT COLUMNS
-- ═══════════════════════════════════════════════════════════════════════════

-- How much of the form was filled, as the JS counts it. Stored because the
-- Rudad list shows a completeness bar per month without opening the canvas.
ALTER TABLE rudad_reports ADD COLUMN IF NOT EXISTS completeness_pct INT
  NOT NULL DEFAULT 0;

-- The Nazim's private note. NEVER shown to the submitter — no policy exposes
-- rudad_reports rows to anyone but the submitter, their reviewer and the
-- Nazim, but this column is read only by the Nazim's own screens.
ALTER TABLE rudad_reports ADD COLUMN IF NOT EXISTS nazim_annotation TEXT;

-- The yearly report is the same shape as a monthly one, aggregated. A flag
-- rather than a second table: identical columns, identical policies, and the
-- UNIQUE constraint already keys on (type, scope, month, year) — a yearly row
-- takes month = 0, which no monthly row can hold.
ALTER TABLE rudad_reports ADD COLUMN IF NOT EXISTS is_yearly BOOLEAN
  NOT NULL DEFAULT FALSE;

-- Acknowledgement, and the deletion countdown it starts.
--
-- `deletion_scheduled_at` stays NULL until the Nazim acknowledges. That is the
-- whole safety property: an unacknowledged year keeps its monthly reports
-- forever rather than being swept by a job nobody remembered.
ALTER TABLE rudad_reports ADD COLUMN IF NOT EXISTS nazim_acknowledged BOOLEAN
  NOT NULL DEFAULT FALSE;
ALTER TABLE rudad_reports ADD COLUMN IF NOT EXISTS deletion_scheduled_at
  TIMESTAMPTZ;
ALTER TABLE rudad_reports ADD COLUMN IF NOT EXISTS report_pdf_url TEXT;

-- month = 0 is the yearly row; monthly rows keep 1–12.
ALTER TABLE rudad_reports DROP CONSTRAINT IF EXISTS rudad_reports_month_check;
ALTER TABLE rudad_reports ADD  CONSTRAINT rudad_reports_month_check
  CHECK ((is_yearly AND month = 0) OR (NOT is_yearly AND month BETWEEN 1 AND 12));

CREATE INDEX IF NOT EXISTS idx_rudad_yearly ON rudad_reports(year)
  WHERE is_yearly;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  RUDAD STREAK
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles ADD COLUMN IF NOT EXISTS rudad_streak INT
  NOT NULL DEFAULT 0;

-- Consecutive months filed, counting back from last month.
--
-- Starts at LAST month, not this one: this month's report is not late until
-- the month ends, so counting from it would show every in-charge's streak
-- dropping to zero on the 1st and recovering when they file.
--
-- The 120 bound is a guard against a clock or data problem spinning forever,
-- not a business rule — ten years of unbroken filing is not something to
-- silently truncate, but it is something to stop looping at.
CREATE OR REPLACE FUNCTION recalculate_rudad_streak(p_id UUID)
RETURNS VOID AS $$
DECLARE
  v_streak INT := 0;
  m INT := EXTRACT(MONTH FROM NOW())::int;
  y INT := EXTRACT(YEAR  FROM NOW())::int;
BEGIN
  LOOP
    m := m - 1;
    IF m = 0 THEN m := 12; y := y - 1; END IF;

    EXIT WHEN NOT EXISTS (
      SELECT 1 FROM rudad_reports
       WHERE submitted_by = p_id AND month = m AND year = y
         AND status = 'submitted' AND NOT is_yearly);

    v_streak := v_streak + 1;
    EXIT WHEN v_streak >= 120;
  END LOOP;

  UPDATE profiles SET rudad_streak = v_streak WHERE id = p_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION recalculate_rudad_streak(UUID)
  FROM PUBLIC, anon, authenticated;

-- Recalculated by trigger, not by the client. The streak is the one number on
-- this table nobody may set directly.
CREATE OR REPLACE FUNCTION trigger_rudad_streak() RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'submitted' AND NOT NEW.is_yearly THEN
    PERFORM recalculate_rudad_streak(NEW.submitted_by);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS rudad_streak_after_write ON rudad_reports;
CREATE TRIGGER rudad_streak_after_write
  AFTER INSERT OR UPDATE OF status ON rudad_reports
  FOR EACH ROW EXECUTE FUNCTION trigger_rudad_streak();

REVOKE UPDATE ON profiles FROM anon, authenticated;
GRANT  UPDATE (full_name, phone) ON profiles TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  IN-APP NOTIFICATIONS
--
-- Push is Supabase Realtime, not Firebase. This table IS the notification —
-- a row appears, Realtime delivers it, the badge lights up.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS in_app_notifications (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  title       TEXT NOT NULL,
  body        TEXT NOT NULL,
  type        TEXT NOT NULL,
  is_read     BOOLEAN NOT NULL DEFAULT FALSE,
  data        JSONB,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notifications_unread
  ON in_app_notifications(user_id) WHERE NOT is_read;

ALTER TABLE in_app_notifications ENABLE ROW LEVEL SECURITY;

-- Yours and only yours. No client INSERT path at all: notifications are
-- written by triggers and scheduled jobs, and a client that can insert them
-- can forge a message from the Nazim.
DROP POLICY IF EXISTS "notif_select_own" ON in_app_notifications;
DROP POLICY IF EXISTS "notif_update_own" ON in_app_notifications;

CREATE POLICY "notif_select_own" ON in_app_notifications FOR SELECT
  USING (user_id = auth.uid());

-- Marking read is the only thing a client may change.
CREATE POLICY "notif_update_own" ON in_app_notifications FOR UPDATE
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

GRANT SELECT ON in_app_notifications TO authenticated;
GRANT UPDATE (is_read) ON in_app_notifications TO authenticated;
REVOKE INSERT, DELETE ON in_app_notifications FROM anon, authenticated;

-- Server-side notifier, for triggers and jobs.
CREATE OR REPLACE FUNCTION notify_user(
  p_user_id UUID, p_title TEXT, p_body TEXT, p_type TEXT, p_data JSONB DEFAULT NULL
) RETURNS VOID AS $$
  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  VALUES (p_user_id, p_title, p_body, p_type, p_data);
$$ LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION notify_user(UUID, TEXT, TEXT, TEXT, JSONB)
  FROM PUBLIC, anon, authenticated;

-- A submitted pocket report tells the Bazm In-Charge; a circle or bazm report
-- tells the Nazim. This is the "goes to Bazm IC first, NOT directly to Nazim"
-- rule, made to happen rather than merely documented.
CREATE OR REPLACE FUNCTION trigger_rudad_notify() RETURNS TRIGGER AS $$
DECLARE
  v_target UUID;
  v_who    TEXT;
BEGIN
  IF NEW.status <> 'submitted' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'submitted' THEN RETURN NEW; END IF;

  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.submitted_by;

  IF NEW.report_type = 'pocket' THEN
    SELECT id INTO v_target FROM profiles
     WHERE is_bazm_incharge AND is_active LIMIT 1;
  ELSE
    SELECT id INTO v_target FROM profiles
     WHERE role = 'nazim' AND is_active LIMIT 1;
  END IF;

  IF v_target IS NOT NULL AND v_target <> NEW.submitted_by THEN
    PERFORM notify_user(
      v_target,
      'Rudad submitted',
      COALESCE(v_who, 'An in-charge') || ' filed a report for ' ||
        NEW.month || '/' || NEW.year || '.',
      'rudad_submitted',
      jsonb_build_object('report_id', NEW.id, 'report_type', NEW.report_type));
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS rudad_notify_after_submit ON rudad_reports;
CREATE TRIGGER rudad_notify_after_submit
  AFTER INSERT OR UPDATE OF status ON rudad_reports
  FOR EACH ROW EXECUTE FUNCTION trigger_rudad_notify();


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  ACKNOWLEDGEMENT
-- ═══════════════════════════════════════════════════════════════════════════

-- Nazim acknowledges a yearly report and starts the 10-day countdown.
--
-- Two writes in one transaction, which is why it is a function: the flag and
-- the timestamp must be set together or a half-acknowledged year either never
-- deletes or deletes without a record of who allowed it.
CREATE OR REPLACE FUNCTION acknowledge_yearly_rudad(p_report_id UUID)
RETURNS VOID AS $$
DECLARE v_actor UUID := auth.uid(); v_name TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can acknowledge a yearly report';
  END IF;

  UPDATE rudad_reports
     SET nazim_acknowledged = TRUE,
         deletion_scheduled_at = NOW() + INTERVAL '10 days'
   WHERE id = p_report_id AND is_yearly;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such yearly report';
  END IF;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'yearly_rudad_acknowledged',
          'rudad_reports', p_report_id,
          jsonb_build_object('deletion_in_days', 10));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION acknowledge_yearly_rudad(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION acknowledge_yearly_rudad(UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6  VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'org_members.rank' AS check, column_name, is_nullable, column_default,
       CASE WHEN is_nullable = 'NO' AND column_default LIKE '%member%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'org_members'
  AND column_name = 'rank';

-- Every member has a valid rank. Expect zero bad rows.
SELECT 'ranks valid' AS check,
       COUNT(*) FILTER (WHERE rank NOT IN
         ('rufaqa','karkunan','shaheen','member')) AS bad_rows,
       COUNT(*) AS total,
       CASE WHEN COUNT(*) FILTER (WHERE rank NOT IN
              ('rufaqa','karkunan','shaheen','member')) = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM org_members;

-- The view must expose it, or Dart cannot read the column.
SELECT 'org_members_view.rank' AS check,
       CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
         WHERE table_schema='public' AND table_name='org_members_view'
           AND column_name='rank') THEN 'OK' ELSE 'FAIL' END AS status;

-- All six new rudad columns.
SELECT 'rudad_reports columns' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 6 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'rudad_reports'
  AND column_name IN ('completeness_pct','nazim_annotation','is_yearly',
                      'nazim_acknowledged','deletion_scheduled_at',
                      'report_pdf_url');

-- No client may write a notification or a streak.
SELECT proname,
       has_function_privilege('authenticated', oid, 'EXECUTE') AS authenticated_may_call,
       CASE WHEN has_function_privilege('authenticated', oid, 'EXECUTE')
            THEN 'FAIL' ELSE 'OK' END AS status
FROM pg_proc
WHERE proname IN ('notify_user', 'recalculate_rudad_streak')
ORDER BY proname;

SELECT 'notifications not client-insertable' AS check,
       COUNT(*) AS leaked,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.role_table_grants
WHERE table_schema = 'public' AND table_name = 'in_app_notifications'
  AND privilege_type IN ('INSERT', 'DELETE')
  AND grantee IN ('anon', 'authenticated');

-- profiles must still be UPDATE-able only on (full_name, phone) — §3 re-applied
-- the column grants, and rudad_streak must NOT be among them.
SELECT 'profiles updatable columns' AS check,
       string_agg(column_name, ', ' ORDER BY column_name) AS columns,
       CASE WHEN string_agg(column_name, ',' ORDER BY column_name)
                 = 'full_name,phone' THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public' AND table_name = 'profiles'
  AND privilege_type = 'UPDATE' AND grantee = 'authenticated';
