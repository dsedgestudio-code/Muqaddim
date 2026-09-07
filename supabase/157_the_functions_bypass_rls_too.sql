-- 157 — STAGE 1e: the 24 definer functions, which RLS never protected.
--
-- Run AFTER 156. IDEMPOTENT. See HALQA.md.
--
-- ── WHY 156 DID NOT COVER THESE ─────────────────────────────────────────────
--
-- 156's restrictive policy seals every table against `authenticated`. These 24
-- functions are SECURITY DEFINER: they run as the table owner and BYPASS RLS
-- entirely. The seal is invisible to them. Every one is callable by any
-- signed-in user, and every one gates on bare `is_nazim()` — "do I hold the
-- rank" — with no idea which halqa the thing it is about to act on belongs to.
--
-- So `set_circle_active(<a circle in another halqa>, false)` would have worked.
-- So would `assign_role`, `set_budget`, `approve_join_request` and the rest:
-- the caller supplies the id, the function never checks whose it is, and RLS
-- is not in the room.
--
-- ⚠️ NONE OF THIS CAN LEAK TODAY — there is one halqa and nothing to leak to.
-- It is fixed now anyway, because stage 2 is what creates the second halqa,
-- and shipping that on top of 24 known bypasses would be building the hole in
-- deliberately. "It cannot be exploited yet" is how a hole becomes permanent.
--
-- ── THE TRANSFORMATION ──────────────────────────────────────────────────────
--
-- Identical in spirit to 155: read each definition, substitute only the token
-- `is_nazim()`, never retype the body. What it becomes differs per function,
-- because each knows its target by a different id:
--
--   set_circle_active(p_circle_id)  →  is_nazim_of(circle's halqa)
--   assign_role(p_profile_id)       →  is_nazim_of(that person's halqa)
--   close_month(p_year, p_month)    →  is_nazim_of(my_halqa_id())
--
-- The last shape — no entity id at all — becomes "am I a SEATED Nazim", which
-- is stricter than `is_nazim()` was: an unassigned Nazim now fails it, which
-- is correct, because he runs nothing.

BEGIN;

DO $harden$
DECLARE
  -- proname → the expression naming the halqa that function is acting on.
  -- ⚠️ EVERY ENTRY IS THE TARGET'S HALQA, NOT THE CALLER'S. `my_halqa_id()`
  -- appears only where the function genuinely has no target id and acts on
  -- the caller's own halqa by definition.
  v_map JSONB := jsonb_build_object(
    'accept_pocket_to_circle',  '(SELECT halqa_id FROM pocket_to_circle_requests WHERE id = p_request_id)',
    'reject_pocket_to_circle',  '(SELECT halqa_id FROM pocket_to_circle_requests WHERE id = p_request_id)',
    'approve_join_request',     '(SELECT halqa_id FROM circle_join_requests WHERE id = p_request_id)',
    'reject_join_request',      '(SELECT halqa_id FROM circle_join_requests WHERE id = p_request_id)',
    'acknowledge_yearly_rudad', '(SELECT halqa_id FROM rudad_reports WHERE id = p_report_id)',
    'decide_budget_extension',  '(SELECT halqa_id FROM budget_extension_requests WHERE id = p_request_id)',
    'assign_role',              '(SELECT halqa_id FROM profiles WHERE id = p_profile_id)',
    'set_member_rank',          '(SELECT halqa_id FROM profiles WHERE id = p_profile_id)',
    'set_profile_active',       '(SELECT halqa_id FROM profiles WHERE id = p_profile_id)',
    'set_circle_active',        '(SELECT halqa_id FROM circles  WHERE id = p_circle_id)',
    'set_pocket_active',        '(SELECT halqa_id FROM pockets  WHERE id = p_pocket_id)',
    'can_write_program',        '(SELECT halqa_id FROM programs WHERE id = p_program_id)',
    'set_budget',               'my_halqa_id()',
    'acknowledge_month_close',  'my_halqa_id()',
    'close_month',              'my_halqa_id()',
    'reopen_month',             'my_halqa_id()',
    'attach_month_report',      'my_halqa_id()',
    'circle_prayer_support',    'my_halqa_id()',
    'nudge_audience_count',     'my_halqa_id()',
    'search_borrowers',         'my_halqa_id()',
    'may_title_entity',         'my_halqa_id()',
    'guard_closed_month',       'my_halqa_id()',
    'trigger_nudge_notify',     'my_halqa_id()'
  );
  r        RECORD;
  v_expr   TEXT;
  v_def    TEXT;
  v_done   INT := 0;
  v_left   TEXT := '';
BEGIN
  FOR r IN
    SELECT p.oid, p.proname, pg_get_functiondef(p.oid) AS d
      FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'public' AND p.prokind = 'f'
       AND pg_get_functiondef(p.oid) LIKE '%is_nazim()%'
       AND p.proname <> 'is_nazim'   -- its own definition
     ORDER BY p.proname
  LOOP
    v_expr := v_map ->> r.proname;
    IF v_expr IS NULL THEN
      v_left := v_left || r.proname || ' ';
      CONTINUE;
    END IF;

    v_def := replace(r.d, 'is_nazim()', format('is_nazim_of(%s)', v_expr));
    EXECUTE v_def;
    v_done := v_done + 1;
  END LOOP;

  RAISE NOTICE 'hardened % functions', v_done;
  IF v_left <> '' THEN
    RAISE NOTICE 'NOT MAPPED (still bare is_nazim): %', v_left;
  END IF;
END;
$harden$;

-- ── Proof ───────────────────────────────────────────────────────────────────
--
-- ⚠️ CALLS THEM. A definer function's guard cannot be checked by reading
-- policy text — the whole point is that policies do not apply to it. So this
-- builds a second halqa, puts a circle in it, and asks the Paposh Nazim to
-- deactivate it. Before this patch that succeeded.
--
-- ⚠️ AND IT DOES NOT `SET ROLE`, DELIBERATELY. 156's first draft was worthless
-- because it ran as the owner and bypassed RLS. Here that is not a flaw: these
-- functions bypass RLS for EVERYONE, so the owner and a member reach exactly
-- the same code path. What is being tested is the function's own guard, and
-- `request.jwt.claims` is what that guard reads.
DO $verify$
DECLARE
  v_other  UUID;
  v_circle UUID;
  v_nazim  UUID;
  v_ok     BOOLEAN;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;

  INSERT INTO halqas (name) VALUES ('__verify_only__') RETURNING id INTO v_other;
  INSERT INTO circles (name, halqa_id)
  VALUES ('__verify_circle__', v_other) RETURNING id INTO v_circle;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  -- (a) The Nazim of Paposh must NOT be able to touch another halqa's circle.
  BEGIN
    PERFORM set_circle_active(v_circle, FALSE);
    v_ok := FALSE;                       -- it returned, so it let him
  EXCEPTION WHEN OTHERS THEN
    v_ok := TRUE;                        -- it refused, which is the point
  END;
  IF v_ok THEN
    RAISE NOTICE 'OK   set_circle_active refuses another halqa''s circle';
  ELSE
    RAISE NOTICE 'FAIL the Nazim deactivated a circle in another halqa';
  END IF;

  -- (b) And the same guard still ADMITS him to his own.
  --
  -- ⚠️ ASSERTED, NOT PERFORMED. The first draft proved this by actually
  -- calling `set_circle_active(<his own circle>, TRUE)` — which writes to live
  -- data to prove a permission. It changed nothing only because every circle
  -- happened to be active already; had one been deliberately deactivated, a
  -- verification would have silently switched it back on.
  --
  -- A verification must not mutate the thing it is inspecting. The guard is
  -- exactly the expression 157 substituted in, so evaluating it proves what
  -- calling the function would have, and touches nothing.
  SELECT is_nazim_of((SELECT halqa_id FROM circles
                       WHERE halqa_id = my_halqa_id() LIMIT 1))
    INTO v_ok;
  IF v_ok THEN
    RAISE NOTICE 'OK   and the same guard still admits him to his own';
  ELSE
    RAISE NOTICE 'FAIL the Nazim can no longer act on his own circles';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
  DELETE FROM circles WHERE halqa_id = v_other;
  DELETE FROM halqas  WHERE id = v_other;
  RAISE NOTICE 'OK   verification halqa removed';
END;
$verify$;

COMMIT;
