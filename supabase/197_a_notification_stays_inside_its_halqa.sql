-- 197 — A NOTIFICATION STAYS INSIDE ITS HALQA.
--
-- ── ⚠️ WHAT IS WRONG, AND WHY NOTHING HAS EVER SHOWN IT ───────────────────
--
-- Owner, 2026-09-14: *"every tenant is different with their own halqa, ilaqa,
-- circle, pockets, bazm — nothing should get mixed and every tenant will be
-- isolated except the library part."*
--
-- Isolation is enforced by a RESTRICTIVE `halqa_seal` policy on 46 tables,
-- all routed through `can_see_halqa()`. That is sound, and it is **not what
-- guards the code below**: every function here is `SECURITY DEFINER`, which
-- runs as the owner and therefore bypasses row-level security entirely. A
-- definer function has to scope itself, and four of them never did.
--
--     trigger_rudad_notify           SELECT id FROM profiles
--                                      WHERE role='nazim' AND is_active LIMIT 1
--     request_budget_extension       FOR v_nazim IN SELECT id FROM profiles
--                                      WHERE role = 'nazim'
--     trigger_problem_report_notify  FROM profiles p
--                                      WHERE p.role='nazim' AND p.is_active
--     announce_year_in_review        FROM profiles p WHERE p.is_active
--
-- Every one of those reads the WHOLE `profiles` table. With a second halqa in
-- the database:
--
--   · a circle's Rudad submission notifies whichever Nazim `LIMIT 1` happens
--     to return — possibly another organisation's — and the correct Nazim is
--     never told at all;
--   · a budget extension request goes to every Nazim everywhere, **carrying
--     the amounts**;
--   · a problem report goes to every Nazim everywhere, carrying its text;
--   · the Year in Review announces itself to every member of every halqa.
--
-- ⚠️ AND NONE OF IT IS VISIBLE TODAY. One halqa is live, so every unfiltered
-- query returns exactly the right answer by accident. The seals have never
-- been asked a question that could answer false. This is a latent defect that
-- becomes a data leak on the day a second halqa is created — which is the day
-- nobody will be looking at notification routing.
--
-- ── WHERE THE HALQA COMES FROM ────────────────────────────────────────────
--
-- Each fix reads it from the row that caused the notification, never from the
-- caller, so a trigger firing under someone else's session is still correct:
--
--     trigger_rudad_notify           NEW.halqa_id  (rudad_reports)
--     trigger_problem_report_notify  NEW.halqa_id  (problem_reports)
--     request_budget_extension       the requester's own profile
--     announce_year_in_review        my_halqa_id() — see §4, it has no row
--
-- ── WHAT THIS PATCH DOES NOT CHANGE ───────────────────────────────────────
--
-- No copy moves — 196 settled that and every string below is 196's. No
-- signature, no `type`, no `data`, no trigger, no grant. The only difference
-- in every function is a narrower audience.
--
-- Idempotent. Safe to re-run.
--
-- ⚠️ ALREADY SCOPED, AND LEFT ALONE: `trigger_wall_notify` (the org branch
-- already matches `p.halqa_id = NEW.halqa_id`, and circle and pocket ids are
-- themselves tenant-unique), `nudge_audience` (`p.halqa_id = my_halqa_id()`),
-- and all four transfer functions (`is_nazim_of(t.halqa_id)`, destinations
-- checked against the member's halqa). `remind_missing_rudad` reminds each
-- In-Charge about their OWN report, so reaching every tenant at once is
-- correct rather than a leak.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  A FILED RUDAD GOES TO THIS HALQA'S NAZIM
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION trigger_rudad_notify() RETURNS TRIGGER AS $$
DECLARE
  v_who    TEXT;
  v_group  TEXT;
  v_target UUID;
  v_when   TEXT;
BEGIN
  IF NEW.status <> 'submitted' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'submitted' THEN RETURN NEW; END IF;

  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.submitted_by;

  IF NEW.circle_id IS NOT NULL THEN
    SELECT name INTO v_group FROM circles WHERE id = NEW.circle_id;
  ELSIF NEW.pocket_id IS NOT NULL THEN
    SELECT name INTO v_group FROM pockets WHERE id = NEW.pocket_id;
  ELSIF NEW.bazm_id IS NOT NULL THEN
    SELECT name INTO v_group FROM bazms WHERE id = NEW.bazm_id;
  END IF;

  v_when := CASE
    WHEN NEW.is_yearly THEN 'the year ' || NEW.year::text
    ELSE to_char(make_date(NEW.year, NEW.month, 1), 'FMMonth YYYY')
  END;

  -- ⚠️ `AND halqa_id = NEW.halqa_id` IS THE WHOLE PATCH ON THIS FUNCTION.
  -- Without it `LIMIT 1` picks a Nazim from the whole table, which with two
  -- tenants is a coin toss between "tells the wrong organisation" and "tells
  -- nobody who can act".
  IF NEW.report_type = 'pocket' THEN
    SELECT id INTO v_target FROM profiles
     WHERE is_bazm_incharge AND is_active
       AND halqa_id = NEW.halqa_id
     LIMIT 1;
  ELSE
    SELECT id INTO v_target FROM profiles
     WHERE role = 'nazim' AND is_active
       AND halqa_id = NEW.halqa_id
     LIMIT 1;
  END IF;

  IF v_target IS NOT NULL AND v_target <> NEW.submitted_by THEN
    PERFORM notify_user(
      v_target,
      COALESCE(NULLIF(btrim(v_group), '') || ' filed its Rudad',
               'A Rudad has been filed'),
      CASE
        WHEN v_who IS NOT NULL AND btrim(v_who) <> ''
          THEN btrim(v_who) || ' filed it for ' || v_when || '.'
        ELSE 'Filed for ' || v_when || '.'
      END,
      'rudad_submitted',
      jsonb_build_object('report_id', NEW.id, 'report_type', NEW.report_type));
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  A BUDGET REQUEST GOES TO THIS HALQA'S NAZIM, AND CARRIES MONEY
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION request_budget_extension(
  p_scope    TEXT,
  p_scope_id UUID,
  p_year     INT,
  p_month    INT,
  p_amount   NUMERIC,
  p_reason   TEXT
) RETURNS UUID AS $$
DECLARE
  v_current NUMERIC;
  v_id      UUID;
  v_who     TEXT;
  v_when    TEXT;
  v_halqa   UUID;
  v_nazim   UUID;
BEGIN
  SELECT amount INTO v_current
    FROM budgets
   WHERE scope = p_scope AND scope_id IS NOT DISTINCT FROM p_scope_id
     AND year = p_year AND month = p_month;

  INSERT INTO budget_extension_requests
    (scope, scope_id, year, month, requested_by,
     current_amount, requested_amount, reason)
  VALUES
    (p_scope, p_scope_id, p_year, p_month, auth.uid(),
     v_current, p_amount, p_reason)
  RETURNING id INTO v_id;

  -- The requester's own halqa, read once. This message carries the current and
  -- requested amounts, so an unscoped audience is a money leak and not just
  -- noise.
  SELECT full_name, halqa_id INTO v_who, v_halqa
    FROM profiles WHERE id = auth.uid();

  v_when := to_char(make_date(p_year, p_month, 1), 'FMMonth');

  -- ⚠️ `is_active` IS NEW HERE TOO. The old loop had neither filter, so a
  -- retired Nazim kept receiving budget requests for as long as his row
  -- existed.
  FOR v_nazim IN
    SELECT id FROM profiles
     WHERE role = 'nazim' AND is_active
       AND halqa_id IS NOT DISTINCT FROM v_halqa
  LOOP
    PERFORM notify_user(
      v_nazim,
      COALESCE(NULLIF(btrim(v_who), '') || ' asks for a bigger budget',
               'A bigger budget has been asked for'),
      'The ' || p_scope || ' budget for ' || v_when || ' — ' ||
        COALESCE('Rs ' || trim(to_char(v_current, 'FM999,999,999')), 'nothing set')
        || ' to Rs ' || trim(to_char(p_amount, 'FM999,999,999')) || '.' ||
        COALESCE(' ' || NULLIF(btrim(p_reason), ''), ''),
      'budget_extension',
      jsonb_build_object('request_id', v_id));
  END LOOP;

  RETURN v_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  A REPORTED PROBLEM GOES TO THIS HALQA'S NAZIM
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION trigger_problem_report_notify() RETURNS TRIGGER AS $$
DECLARE
  v_name TEXT;
BEGIN
  SELECT full_name INTO v_name FROM profiles WHERE id = NEW.reported_by;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         COALESCE(NULLIF(btrim(v_name), '') || ' reported a problem',
                  'Somebody reported a problem'),
         left(NEW.message, 140),
         'problem_report',
         jsonb_build_object('report_id', NEW.id)
    FROM profiles p
   WHERE p.role = 'nazim' AND p.is_active
     -- A problem report is somebody describing what is broken for them, in
     -- their own words. It belongs to one organisation.
     AND p.halqa_id = NEW.halqa_id;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  THE YEAR IN REVIEW ANNOUNCES ITSELF TO ONE HALQA
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ THIS ONE HAS NO ROW TO READ A HALQA FROM. It takes a year and nothing
-- else, so the only available scope is the caller's own — and the signature
-- cannot gain a parameter without `CREATE OR REPLACE` creating an OVERLOAD
-- and leaving the unscoped original in place, which is worse than the bug.
--
-- ⚠️ SO IT REFUSES RATHER THAN GOING QUIET. A caller with no halqa — the SQL
-- console, a cron job, an unseated Nazim — would otherwise scope to NULL,
-- match nobody, return 0 and look like it worked. It is not scheduled today
-- (`cron.job` carries three jobs and this is not one), so every caller has a
-- session and this is reachable only by mistake.
CREATE OR REPLACE FUNCTION announce_year_in_review(p_year INT)
RETURNS INT AS $$
DECLARE
  v_halqa UUID;
  v_sent  INT;
BEGIN
  v_halqa := my_halqa_id();
  IF v_halqa IS NULL THEN
    RAISE EXCEPTION 'announce_year_in_review must be called by somebody who '
                    'belongs to a halqa — it announces to one organisation, '
                    'not to every account in the database';
  END IF;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         'Your ' || p_year || ', in one page',
         'Every programme you attended, every book you borrowed, every '
         'Rudad you filed. Open it when you have a minute.',
         'year_in_review',
         jsonb_build_object('year', p_year)
    FROM profiles p
   WHERE p.is_active
     AND p.halqa_id = v_halqa;

  GET DIAGNOSTICS v_sent = ROW_COUNT;
  RETURN v_sent;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  VERIFICATION — no writes, no notifications sent
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_fn   TEXT;
  v_src  TEXT;
  v_bad  TEXT := '';
BEGIN
  -- Every function this patch touches must now mention halqa somewhere.
  FOREACH v_fn IN ARRAY ARRAY[
    'trigger_rudad_notify', 'request_budget_extension',
    'trigger_problem_report_notify', 'announce_year_in_review'
  ] LOOP
    SELECT p.prosrc INTO v_src
      FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'public' AND p.proname = v_fn;

    IF v_src IS NULL THEN
      v_bad := v_bad || ' ' || v_fn || '(missing)';
    ELSIF position('halqa' in lower(v_src)) = 0 THEN
      v_bad := v_bad || ' ' || v_fn || '(unscoped)';
    END IF;
  END LOOP;

  IF v_bad <> '' THEN
    RAISE EXCEPTION 'FAIL  §5 still unscoped:%', v_bad;
  END IF;
  RAISE NOTICE 'OK    §5 all four audiences are halqa-scoped';

  -- ⚠️ AND THE ONES THAT WERE ALREADY RIGHT ARE STILL RIGHT. A patch that
  -- narrowed four audiences and silently widened a fifth would be worse than
  -- the bug it fixed.
  FOREACH v_fn IN ARRAY ARRAY[
    'trigger_wall_notify', 'nudge_audience', 'request_member_transfer',
    'accept_member_transfer', 'decline_member_transfer', 'move_member'
  ] LOOP
    SELECT p.prosrc INTO v_src
      FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'public' AND p.proname = v_fn;
    IF v_src IS NULL OR position('halqa' in lower(v_src)) = 0 THEN
      RAISE EXCEPTION 'FAIL  §5 % lost its halqa scoping', v_fn;
    END IF;
  END LOOP;
  RAISE NOTICE 'OK    §5 the six already-scoped writers are untouched';
END;
$verify$;
