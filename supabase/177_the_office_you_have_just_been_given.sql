-- 177 — WHAT A NEW OFFICE-HOLDER IS SHOWN.
--
-- Feeds the orientation screen: one full-screen pass, given once when somebody
-- takes an office, then gone. Owner's design, 2026-09-08.
--
-- ── TWO FUNCTIONS, AND THE SPLIT IS DELIBERATE ─────────────────────────────
--
-- `my_office_overview()` is SECURITY INVOKER, per CLAUDE.md's standing rule
-- that summary RPCs never run as DEFINER. That matters more here than usual:
-- it means the orientation cannot show a single row its holder could not
-- already read, so it can never become a hole in the halqa seal or in the rule
-- that a Circle In-Charge has no authority over pockets. RLS decides, not this
-- function.
--
-- `my_predecessor()` has to be DEFINER, and only because of who may read the
-- audit log: `audit_select_nazim` grants it to the Nazim alone. Under INVOKER a
-- Circle In-Charge could not read the row recording his own appointment, so
-- five of the six offices would never learn who they took over from.
--
-- The alternative was a new permissive policy letting anybody read audit rows
-- whose `target_id` is themselves. That is a bigger change than it looks — it
-- would also expose deactivations and demotions recorded against them, which is
-- the Nazim's business and possibly nobody else's. A function that answers one
-- question about the caller is the smaller door.
--
-- ⚠️ SCOPED TO `auth.uid()` AND NOTHING ELSE. A DEFINER function bypasses every
-- RLS policy including the 43 halqa seals — patch 161 exists because sixteen of
-- them had forgotten that. This one takes no arguments, so there is no id to
-- pass and no other person's history to reach.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 WHO YOU TOOK OVER FROM
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.my_predecessor()
RETURNS TABLE (name TEXT, since TIMESTAMPTZ)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $$
  WITH mine AS (
    -- The row that gave the caller his current office. `assign_role` has
    -- written one since patch 176; before that there is no record, and the
    -- orientation simply omits the line.
    SELECT details, created_at
      FROM audit_log
     WHERE action = 'role_assigned'
       AND target_id = auth.uid()
     ORDER BY created_at DESC, id DESC
     LIMIT 1
  )
  SELECT
    mine.details->>'predecessor_name',
    -- When the predecessor himself took it, so the screen can say how long he
    -- held it. Null when he predates the audit trail.
    (SELECT a.created_at
       FROM audit_log a
      WHERE a.action = 'role_assigned'
        AND a.target_id = (mine.details->>'predecessor_id')::uuid
        AND a.created_at < mine.created_at
      ORDER BY a.created_at DESC, a.id DESC
      LIMIT 1)
    FROM mine
   WHERE mine.details->>'predecessor_name' IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.my_predecessor() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_predecessor() TO authenticated;

COMMENT ON FUNCTION public.my_predecessor() IS
  'The person the caller took his current office from, and when that person '
  'took it. DEFINER only because audit_log is Nazim-readable; scoped to '
  'auth.uid() with no arguments, so it can reach nobody else.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE OFFICE, AND THE FIGURES THAT DESCRIBE IT
--
-- ⚠️ FIGURES, NOT SENTENCES. The chapters and their words live in the widget,
-- where the design language governs them and `/impeccable` reviews them. This
-- returns numbers and names; Dart decides what to say and which chapters to
-- drop for want of data.
--
-- ⚠️ AND IT COMPOSES, IT DOES NOT COMPUTE. Every figure comes from a shipped
-- source — `nazim_summary`, `circle_summary`, `pocket_summary`,
-- `library_summary`, `finance_monthly_summary`, `unsubmitted_pocket_count`.
-- Inventing new arithmetic for a ceremony is how a ceremony ends up disagreeing
-- with the dashboard it introduces.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.my_office_overview()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path TO 'public', 'pg_temp'
AS $$
DECLARE
  me       profiles%ROWTYPE;
  v_office TEXT;
  v_scope  TEXT;
  v_fig    JSONB := '{}'::jsonb;
  v_pred   RECORD;
  r        RECORD;
  v_year   INT := EXTRACT(YEAR  FROM CURRENT_DATE)::int;
  v_month  INT := EXTRACT(MONTH FROM CURRENT_DATE)::int;
BEGIN
  SELECT * INTO me FROM profiles WHERE id = auth.uid();
  IF me.id IS NULL THEN RETURN NULL; END IF;

  -- ⚠️ ONE OFFICE, IN PRECEDENCE ORDER. Since patch 176 a person holds exactly
  -- one, but precedence is written down anyway so a future double-hold renders
  -- the more senior rather than whichever branch happened to be first.
  v_office := CASE
    WHEN me.role = 'nazim_ilaqa'   THEN 'nazim_ilaqa'
    WHEN me.role = 'nazim'         THEN 'nazim'
    WHEN me.is_circle_incharge     THEN 'circle_incharge'
    WHEN me.is_bazm_incharge       THEN 'bazm_incharge'
    WHEN me.is_pocket_incharge     THEN 'pocket_incharge'
    WHEN me.department = 'finance' THEN 'finance'
    WHEN me.department = 'library' THEN 'library'
    ELSE NULL
  END;

  -- Somebody holding no office has nothing to be oriented about.
  IF v_office IS NULL THEN RETURN NULL; END IF;

  IF v_office = 'circle_incharge' THEN
    SELECT c.name INTO v_scope FROM circles c WHERE c.id = me.circle_id;
    SELECT * INTO r FROM circle_summary();
    v_fig := jsonb_build_object(
      'members',             r.member_count,
      'programs_this_month', r.programs_this_month,
      'pending_requests',    r.pending_requests);

  ELSIF v_office = 'pocket_incharge' THEN
    SELECT p.name INTO v_scope FROM pockets p WHERE p.id = me.pocket_id;
    SELECT * INTO r FROM pocket_summary();
    v_fig := jsonb_build_object(
      'members',             r.member_count,
      'programs_this_month', r.programs_this_month,
      'last_program',        r.last_program_name,
      'last_program_on',     r.last_program_on);

  ELSIF v_office = 'bazm_incharge' THEN
    SELECT b.name INTO v_scope FROM bazms b WHERE b.id = me.bazm_id;
    v_fig := COALESCE(bazm_dashboard_summary()::jsonb, '{}'::jsonb);
    -- ⚠️ NAMED PLAINLY, ON THE OWNER'S INSTRUCTION. Not "expenses in hand" —
    -- these are the pocket expenses THIS Bazm In-Charge has not submitted, and
    -- Finance cannot see a single one of them until he does. Rule 19 makes that
    -- correct behaviour, which is exactly why it has to be said out loud rather
    -- than left as a number he might read as somebody else's backlog.
    v_fig := v_fig || jsonb_build_object(
      'pocket_expenses_i_have_not_submitted',
      (SELECT count(*) FROM expenses e
        WHERE e.expense_source = 'pocket'
          AND NOT e.submitted_to_finance));

  ELSIF v_office = 'finance' THEN
    v_scope := 'the whole branch';
    SELECT * INTO r FROM finance_monthly_summary
     WHERE year = v_year AND month = v_month;
    v_fig := jsonb_build_object(
      'inflow_this_month',  COALESCE(r.total_inflow, 0),
      'outflow_this_month', COALESCE(r.total_outflow, 0),
      -- The same figure from the other side of the fence, and worded from the
      -- other side too: these are expenses the BAZM has not submitted, not
      -- something Finance has failed to process.
      'pocket_expenses_the_bazm_has_not_submitted',
        unsubmitted_pocket_count(v_year, v_month),
      'month_is_closed',
        EXISTS (SELECT 1 FROM month_closes mc
                 WHERE mc.year = v_year AND mc.month = v_month));

  ELSIF v_office = 'library' THEN
    v_scope := 'the catalogue';
    SELECT * INTO r FROM library_summary;
    v_fig := jsonb_build_object(
      'titles',      r.titles,
      'copies',      r.total_copies,
      'on_loan',     r.on_loan,
      'overdue',     r.overdue,
      'requests_waiting',
        (SELECT count(*) FROM book_requests br WHERE br.status = 'pending'));

  ELSIF v_office IN ('nazim', 'nazim_ilaqa') THEN
    SELECT h.name INTO v_scope FROM halqas h WHERE h.id = me.halqa_id;
    SELECT * INTO r FROM nazim_summary();
    v_fig := jsonb_build_object(
      'circles',             r.circle_count,
      'pockets',             r.pocket_count,
      'members',             r.member_count,
      'roofka',              r.roofka_count,
      'programs_this_month', r.programs_this_month,
      'rudad_expected',      r.expected_rudad,
      'rudad_filed',         r.filed_rudad,
      'balance',             r.finance_balance);
  END IF;

  SELECT * INTO v_pred FROM my_predecessor();

  RETURN jsonb_build_object(
    'office',            v_office,
    'scope_name',        v_scope,
    'holder_name',       me.full_name,
    'predecessor_name',  v_pred.name,
    'predecessor_since', v_pred.since,
    'figures',           v_fig);
END;
$$;

REVOKE ALL ON FUNCTION public.my_office_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_office_overview() TO authenticated;

COMMENT ON FUNCTION public.my_office_overview() IS
  'Figures describing the office the caller holds, for the orientation shown '
  'once on appointment. SECURITY INVOKER on purpose: it can show nothing its '
  'caller could not already read.';

COMMIT;
