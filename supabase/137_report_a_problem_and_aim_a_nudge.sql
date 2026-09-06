-- ═══════════════════════════════════════════════════════════════════════════
-- 137 · REPORT A PROBLEM, AND AIM A NUDGE
--
-- Run AFTER 136. IDEMPOTENT. Adds `problem_reports`, and widens nudge
-- targeting from four vague scopes to eleven that can name an entity. No
-- column dropped, no row deleted, no earlier patch edited.
--
-- ── ⚠️ THE NUDGE SYSTEM HAS NEVER BEEN USABLE ──────────────────────────────
-- `nazim_nudges` has a table, RLS, a provider and a banner in `RoleShell` that
-- displays the first unread one. `NudgeActions.send()` exists and is called
-- from NOWHERE — there is no screen anywhere in the app that composes a nudge.
-- The feature is built at both ends and connected at neither, which is this
-- project's most-repeated defect and now stands at seven.
--
-- So this patch is not tuning a working feature. It is widening the target
-- vocabulary so that when a composer is built, it can aim.
--
-- ── WHAT WAS WRONG WITH THE OLD SCOPES ─────────────────────────────────────
--   'all'               everybody, always
--   'circle_incharges'  every Circle In-Charge
--   'bazm_incharge'     SINGULAR — written when the schema allowed exactly one
--                       Bazm In-Charge in the organisation. Patch 130 ended
--                       that, so this scope now means "every Bazm In-Charge"
--                       while reading as though it means one.
--   'specific'          one person
--
-- Nothing could say "Circle Noor has not filed" — only "somebody has not
-- filed", to everyone, which is how a notice becomes wallpaper.
--
-- ⚠️ THE FOUR OLD SCOPES ARE KEPT, NOT REPLACED. `RoleShell`'s banner reads
-- them today and rows already exist carrying them; dropping one would make
-- live notices unreadable rather than merely unsendable.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 PROBLEM REPORTS
--
-- Anybody signed in may file one. That is the point: the person who finds a
-- problem is usually the one with the least power to fix it, and a report
-- button only a Roufka can press is a report button for people who already
-- have other channels.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS problem_reports (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reported_by UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,

  -- ⚠️ THE ROLE IS COPIED, NOT JOINED. What matters to whoever reads this is
  -- what the person could SEE when they hit the problem, and roles change
  -- hands — 99's handover grace period exists precisely because they do. A
  -- join would report today's role against last month's complaint.
  reported_role TEXT,

  message     TEXT NOT NULL CHECK (length(trim(message)) > 0),

  -- Where they were. Free text rather than a route enum: the value of this
  -- field is that somebody typed "the leaderboard, on the pockets tab", and an
  -- enum would have offered neither.
  context     TEXT,

  status      TEXT NOT NULL DEFAULT 'open'
                CHECK (status IN ('open', 'seen', 'resolved', 'wont_fix')),
  nazim_note  TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_problem_reports_open
  ON problem_reports(created_at DESC) WHERE status = 'open';

ALTER TABLE problem_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "pr_insert_any"     ON problem_reports;
DROP POLICY IF EXISTS "pr_select_own"     ON problem_reports;
DROP POLICY IF EXISTS "pr_select_nazim"   ON problem_reports;
DROP POLICY IF EXISTS "pr_update_nazim"   ON problem_reports;

-- Anyone signed in, about themselves. `reported_by = auth.uid()` stops one
-- person filing a complaint under another's name.
CREATE POLICY "pr_insert_any" ON problem_reports FOR INSERT
  WITH CHECK (reported_by = auth.uid());

-- ⚠️ A REPORTER CAN SEE THEIR OWN, AND THAT IS DELIBERATE. Filing into silence
-- teaches people not to file. They see the status change.
CREATE POLICY "pr_select_own" ON problem_reports FOR SELECT
  USING (reported_by = auth.uid());

CREATE POLICY "pr_select_nazim" ON problem_reports FOR SELECT USING (is_nazim());
CREATE POLICY "pr_update_nazim" ON problem_reports FOR UPDATE USING (is_nazim());

-- Postgres hands anon and authenticated the full ACL on a new table, and
-- TRUNCATE is not filtered by RLS — the hole 118 and 127 both had to close.
REVOKE ALL ON problem_reports FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON problem_reports TO authenticated;
GRANT UPDATE (status, nazim_note, updated_at) ON problem_reports TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 A REPORT TELLS THE NAZIM
--
-- Writes an `in_app_notifications` row, which since patch 127 means it also
-- reaches their phone: the trigger on that table fans every row out to the
-- recipient's devices. Nothing feature-specific is needed here — that is the
-- whole point of putting the push on the table rather than on each feature.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION trigger_problem_report_notify()
RETURNS TRIGGER AS $$
DECLARE
  v_name TEXT;
BEGIN
  SELECT full_name INTO v_name FROM profiles WHERE id = NEW.reported_by;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         'A problem was reported',
         COALESCE(v_name, 'Someone') || ': ' || left(NEW.message, 120),
         'problem_report',
         jsonb_build_object('report_id', NEW.id)
    FROM profiles p
   WHERE p.role = 'nazim' AND p.is_active;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS trg_problem_report_notify ON problem_reports;
CREATE TRIGGER trg_problem_report_notify
  AFTER INSERT ON problem_reports
  FOR EACH ROW EXECUTE FUNCTION trigger_problem_report_notify();


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 A NUDGE THAT CAN NAME ITS TARGET
--
-- Eleven scopes. The four originals, three more roles, three named entities,
-- and one person.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE nazim_nudges DROP CONSTRAINT IF EXISTS nazim_nudges_target_scope_check;
ALTER TABLE nazim_nudges ADD CONSTRAINT nazim_nudges_target_scope_check CHECK (
  target_scope = ANY (ARRAY[
    -- The originals, kept because live rows and the banner use them.
    'all', 'circle_incharges', 'bazm_incharge', 'specific',
    -- Roles the old set could not reach.
    'bazm_incharges', 'pocket_incharges', 'finance', 'library',
    -- 137: a named entity. This is the targeting that was missing.
    'circle', 'bazm', 'pocket'
  ])
);

-- ⚠️ AN ENTITY-SCOPED NUDGE MUST NAME ONE. Without this a nudge aimed at
-- "circle" with no `target_id` matches every circle's In-Charge — silently
-- becoming the org-wide broadcast the scope existed to avoid.
ALTER TABLE nazim_nudges DROP CONSTRAINT IF EXISTS nudge_entity_needs_target;
ALTER TABLE nazim_nudges ADD CONSTRAINT nudge_entity_needs_target CHECK (
  target_scope NOT IN ('circle', 'bazm', 'pocket', 'specific')
  OR target_id IS NOT NULL
);

-- Reading. Every original branch is restated verbatim — a DROP + CREATE
-- replaces the whole expression, so an omitted branch is revoked.
DROP POLICY IF EXISTS "nazim_nudges_select" ON nazim_nudges;
CREATE POLICY "nazim_nudges_select" ON nazim_nudges FOR SELECT
  USING (
    is_nazim()
    OR target_scope = 'all'
    OR (target_scope = 'circle_incharges' AND is_circle_incharge())
    OR (target_scope = 'bazm_incharge'    AND is_bazm_incharge())
    OR (target_scope = 'specific'         AND target_id = auth.uid())
    -- New roles.
    OR (target_scope = 'bazm_incharges'   AND is_bazm_incharge())
    OR (target_scope = 'pocket_incharges' AND is_pocket_incharge())
    OR (target_scope = 'finance'          AND is_finance_roofka())
    OR (target_scope = 'library'          AND is_library_roofka())
    -- Named entities: reaches whoever RUNS that entity, not everyone in it.
    -- A nudge is work to be done, and the person who does it is the In-Charge.
    OR (target_scope = 'circle' AND is_circle_incharge()
        AND target_id = my_circle_id())
    OR (target_scope = 'bazm'   AND is_bazm_incharge()
        AND target_id = my_bazm_id())
    OR (target_scope = 'pocket' AND is_pocket_incharge()
        AND target_id = my_pocket_id())
  );

-- Marking one read. Same predicate: you may only touch a nudge you can see.
DROP POLICY IF EXISTS "nazim_nudges_update" ON nazim_nudges;
CREATE POLICY "nazim_nudges_update" ON nazim_nudges FOR UPDATE
  USING (
    is_nazim()
    OR target_scope = 'all'
    OR (target_scope = 'circle_incharges' AND is_circle_incharge())
    OR (target_scope = 'bazm_incharge'    AND is_bazm_incharge())
    OR (target_scope = 'specific'         AND target_id = auth.uid())
    OR (target_scope = 'bazm_incharges'   AND is_bazm_incharge())
    OR (target_scope = 'pocket_incharges' AND is_pocket_incharge())
    OR (target_scope = 'finance'          AND is_finance_roofka())
    OR (target_scope = 'library'          AND is_library_roofka())
    OR (target_scope = 'circle' AND is_circle_incharge()
        AND target_id = my_circle_id())
    OR (target_scope = 'bazm'   AND is_bazm_incharge()
        AND target_id = my_bazm_id())
    OR (target_scope = 'pocket' AND is_pocket_incharge()
        AND target_id = my_pocket_id())
  );

-- Sending stays the Nazim's. A nudge is an instruction from the top of the
-- organisation; widening who may send one is a governance decision, not a
-- side effect of widening who one can be aimed at.


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 problem_reports has RLS and four policies' AS check,
       (SELECT COUNT(*) FROM pg_policies WHERE tablename='problem_reports') AS policies,
       CASE WHEN (SELECT relrowsecurity FROM pg_class WHERE relname='problem_reports')
             AND (SELECT COUNT(*) FROM pg_policies WHERE tablename='problem_reports') = 4
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§1 anon holds nothing on problem_reports' AS check,
       COUNT(*) AS grants,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — TRUNCATE is not filtered by RLS' END AS status
FROM information_schema.role_table_grants
WHERE table_name = 'problem_reports' AND grantee = 'anon';

SELECT '§3 all eleven scopes are allowed' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 11 THEN 'OK' ELSE 'FAIL' END AS status
FROM unnest(ARRAY['all','circle_incharges','bazm_incharge','specific',
                  'bazm_incharges','pocket_incharges','finance','library',
                  'circle','bazm','pocket']) AS s
WHERE pg_get_constraintdef(
        (SELECT oid FROM pg_constraint
          WHERE conname='nazim_nudges_target_scope_check')) LIKE '%' || s || '%';

SELECT '§3 the read policy kept every original branch' AS check,
       CASE WHEN qual LIKE '%circle_incharges%'
             AND qual LIKE '%bazm_incharge%'
             AND qual LIKE '%specific%'
             AND qual LIKE '%is_nazim%'
            THEN 'OK' ELSE 'FAIL — a live notice became unreadable' END AS status
FROM pg_policies WHERE policyname = 'nazim_nudges_select';

SELECT '§3 sending is still the Nazim''s alone' AS check,
       with_check,
       CASE WHEN with_check LIKE '%is_nazim%' THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies WHERE policyname = 'nazim_nudges_insert';

-- ⚠️ THE WRITES. Catalogue checks have passed on broken code three times in
-- this project; these exercise the constraints and the notify trigger.
DO $verify$
DECLARE
  v_user   UUID;
  v_circle UUID;
  v_before INT;
  v_after  INT;
  v_err    TEXT;
BEGIN
  SELECT id INTO v_user FROM profiles WHERE is_active LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;
  IF v_user IS NULL THEN
    RAISE NOTICE 'SKIP §4 no profile to report as';
    RETURN;
  END IF;

  SELECT COUNT(*) INTO v_before FROM in_app_notifications
   WHERE type = 'problem_report';

  BEGIN
    INSERT INTO problem_reports (reported_by, reported_role, message, context)
    VALUES (v_user, 'member', '137 verification — safe to delete',
            'patch verification');
    RAISE NOTICE 'OK   §4 a problem report inserts';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §4 problem report refused: % (%)', v_err, SQLSTATE;
  END;

  SELECT COUNT(*) INTO v_after FROM in_app_notifications
   WHERE type = 'problem_report';
  RAISE NOTICE '%', CASE WHEN v_after > v_before
    THEN 'OK   §4 the Nazim was notified (' || (v_after - v_before) || ' row)'
    ELSE 'INFO §4 no notification — is there an active Nazim?' END;

  -- An empty message is not a report.
  BEGIN
    INSERT INTO problem_reports (reported_by, message) VALUES (v_user, '   ');
    RAISE NOTICE 'FAIL §4 a blank problem report was accepted';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §4 a blank report is refused';
  END;

  -- An entity nudge with no target would silently broadcast.
  BEGIN
    INSERT INTO nazim_nudges (target_scope, message)
    VALUES ('circle', '137 must be refused');
    RAISE NOTICE 'FAIL §4 a circle nudge with no target was accepted';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §4 an entity nudge must name its entity';
  END;

  IF v_circle IS NOT NULL THEN
    BEGIN
      INSERT INTO nazim_nudges (target_scope, target_id, message)
      VALUES ('circle', v_circle, '137 verification — safe to delete');
      RAISE NOTICE 'OK   §4 a nudge can be aimed at one named circle';
    EXCEPTION WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
      RAISE NOTICE 'FAIL §4 targeted nudge refused: %', v_err;
    END;
  END IF;

  DELETE FROM nazim_nudges WHERE message LIKE '137 %';
  DELETE FROM in_app_notifications WHERE type = 'problem_report'
     AND body LIKE '%137 verification%';
  DELETE FROM problem_reports WHERE message LIKE '137 verification%';
  RAISE NOTICE 'OK   §4 verification rows removed';
END
$verify$;
