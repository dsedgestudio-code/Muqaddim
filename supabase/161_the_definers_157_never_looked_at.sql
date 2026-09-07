-- 161 — the OTHER definer functions. 157's sweep could not see these.
--
-- Run AFTER 160. IDEMPOTENT. See HALQA.md.
--
-- ── HOW A WHOLE CLASS WAS MISSED ────────────────────────────────────────────
--
-- 157 hardened 23 SECURITY DEFINER functions, and chose them by asking which
-- ones contained the token `is_nazim()`. That found every function whose guard
-- was about AUTHORITY and none whose problem is VISIBILITY.
--
-- ⚠️ A DEFINER FUNCTION RUNS AS THE TABLE OWNER AND THE SEAL DOES NOT APPLY TO
-- IT. So a function that merely SELECTs — no guard, nothing to substitute, and
-- therefore invisible to 157's criterion — returns every halqa's rows to
-- anybody allowed to call it. The 43 restrictive policies from 156 are not in
-- the room.
--
-- The re-audit asked a different question: every definer function
-- `authenticated` may EXECUTE, that reads a table carrying `halqa_id`, and
-- whose body never says the word. It returned 46 candidates, most of them
-- false positives that scope themselves by `auth.uid()`, `my_circle_id()` or
-- an id the caller already had. Fourteen do not, and they are the whole of the
-- app's leaderboard, its nudge audience, its weekly challenge, its month-close
-- state and its medal counts.
--
-- `leaderboard_circles()` is the clearest of them: it joins standings to
-- circles, filters on the season and the board, and stops. Every circle in the
-- database, of every halqa, to every member — through the front door of the
-- Leaderboard tab that patch 148 made reachable by all seven roles.
--
-- ⚠️ NONE OF THIS CAN LEAK TODAY, and that sentence has now been written three
-- times in this series. It is why this lands BEFORE stage 3 and immediately
-- after stage 2 — because stage 2 is what shipped the button that creates the
-- second halqa.
--
-- ── ⚠️ THE BODIES ARE SUBSTITUTED INTO, NEVER RETYPED ───────────────────────
--
-- The same discipline as 155 and 157, for the same reason: patch 151 lost four
-- of eleven policy branches to a body retyped from a summary. Each function's
-- own `pg_get_functiondef` is read and ONE anchor string is replaced.
--
-- ⚠️ AND EVERY SUBSTITUTION IS CHECKED TO HAVE HAPPENED. A `replace()` whose
-- anchor is absent returns the original string unchanged and `CREATE OR
-- REPLACE` then succeeds, leaving the function exactly as leaky as before
-- while the patch reports success. That is the "guard gone inert" failure this
-- project has now shipped twice. §2 fails loudly on a missed anchor.

BEGIN;

DO $harden$
DECLARE
  -- proname → [anchor, replacement]. The anchor is a string that occurs
  -- EXACTLY ONCE in that function's definition.
  v_map JSONB := jsonb_build_object(
    'leaderboard_circles', jsonb_build_array(
      $a$AND ls.board = 'circle'$a$,
      $b$AND ls.board = 'circle'
    AND ls.halqa_id = my_halqa_id()$b$),

    'leaderboard_pockets', jsonb_build_array(
      $a$AND ls.board = 'pocket'$a$,
      $b$AND ls.board = 'pocket'
    AND ls.halqa_id = my_halqa_id()$b$),

    'leaderboard_standing_detail', jsonb_build_array(
      $a$AND ls.entity_id = p_entity$a$,
      $b$AND ls.entity_id = p_entity
    AND ls.halqa_id = my_halqa_id()$b$),

    -- Only bites when the reader has no circle of his own; with one, the
    -- CASE below already confines him to it.
    'leaderboard_members', jsonb_build_array(
      $a$AND p.role <> 'guest'$a$,
      $b$AND p.role <> 'guest'
      AND p.halqa_id = my_halqa_id()$b$),

    'leaderboard_bazm_trend', jsonb_build_array(
      $a$FROM pockets WHERE is_active$a$,
      $b$FROM pockets WHERE is_active AND halqa_id = my_halqa_id()$b$),

    'rank_counts', jsonb_build_array(
      $a$WHERE om.is_active$a$,
      $b$WHERE om.halqa_id = my_halqa_id()
     AND om.is_active$b$),

    -- ⚠️ THE 'all' BRANCH IS LITERALLY `TRUE`. Every active profile in every
    -- halqa, to whoever composes a nudge.
    'nudge_audience', jsonb_build_array(
      $a$WHERE p.is_active$a$,
      $b$WHERE p.halqa_id = my_halqa_id()
     AND p.is_active$b$),

    'current_weekly_challenge', jsonb_build_array(
      $a$WHERE CURRENT_DATE BETWEEN c.week_start AND c.week_end$a$,
      $b$WHERE c.halqa_id = my_halqa_id()
    AND CURRENT_DATE BETWEEN c.week_start AND c.week_end$b$),

    -- Finance closes ITS OWN month. Without this one halqa closing December
    -- freezes writes for every other halqa, through `guard_closed_month`.
    'month_is_closed', jsonb_build_array(
      $a$WHERE month = p_month AND year = p_year$a$,
      $b$WHERE halqa_id = my_halqa_id()
                    AND month = p_month AND year = p_year$b$),

    'unsubmitted_pocket_count', jsonb_build_array(
      $a$WHERE expense_source = 'pocket'$a$,
      $b$WHERE halqa_id = my_halqa_id()
     AND expense_source = 'pocket'$b$),

    'member_medal_counts', jsonb_build_array(
      $a$WHERE m.profile_id = p_profile$a$,
      $b$WHERE m.halqa_id = my_halqa_id()
     AND m.profile_id = p_profile$b$),

    'member_best_medal', jsonb_build_array(
      $a$WHERE profile_id = p_profile$a$,
      $b$WHERE halqa_id = my_halqa_id() AND profile_id = p_profile$b$),

    'member_standing_detail', jsonb_build_array(
      $a$WHERE p.id = p_profile AND p.is_active$a$,
      $b$WHERE p.halqa_id = my_halqa_id()
     AND p.id = p_profile AND p.is_active$b$),

    -- ⚠️ NOT A READ — A NOTIFICATION FAN-OUT. Its guard is correct and its
    -- writes are the caller's own; what it does at the end is loop over
    -- `profiles WHERE role = 'nazim'` and notify every one of them. A Circle
    -- In-Charge asking for a bigger budget would have told every Nazim in the
    -- region his circle's name and the amount. The audit only flagged it
    -- because it reads `profiles`; the damage is what it WRITES.
    'request_budget_extension', jsonb_build_array(
      $a$SELECT id FROM profiles WHERE role = 'nazim'$a$,
      $b$SELECT id FROM profiles WHERE role = 'nazim'
                                       AND halqa_id = my_halqa_id()$b$),

    -- Small — one integer for a guessed programme id — and one clause.
    'program_marked_count', jsonb_build_array(
      $a$WHERE program_id = p_program_id$a$,
      $b$WHERE halqa_id = my_halqa_id() AND program_id = p_program_id$b$)
  );

  -- ⚠️ TWO ANCHORS, BECAUSE IT IS TWO UNRELATED QUERIES UNIONed. Doing only
  -- one would leave every other halqa's crowns on the board while the medals
  -- were correctly hidden — a half-fix that reads as a working one.
  v_deco_a TEXT := $a$FROM circle_crowns c$a$;
  v_deco_b TEXT := $b$FROM circle_crowns c WHERE c.halqa_id = my_halqa_id()$b$;
  v_deco_c TEXT := $c$    FROM member_medals m
   GROUP BY m.profile_id$c$;
  v_deco_d TEXT := $d$    FROM member_medals m
   WHERE m.halqa_id = my_halqa_id()
   GROUP BY m.profile_id$d$;

  r        RECORD;
  v_def    TEXT;
  v_new    TEXT;
  v_anchor TEXT;
  v_repl   TEXT;
  v_done   INT := 0;
  v_missed TEXT := '';
BEGIN
  FOR r IN SELECT p.oid, p.proname
             FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = 'public'
              AND v_map ? p.proname
            ORDER BY p.proname
  LOOP
    v_def    := pg_get_functiondef(r.oid);
    v_anchor := v_map -> r.proname ->> 0;
    v_repl   := v_map -> r.proname ->> 1;

    -- Already hardened by an earlier run of this patch.
    IF position('my_halqa_id()' IN v_def) > 0 THEN
      v_done := v_done + 1;
      CONTINUE;
    END IF;

    v_new := replace(v_def, v_anchor, v_repl);
    IF v_new = v_def THEN
      v_missed := v_missed || r.proname || ' ';
      CONTINUE;
    END IF;

    EXECUTE v_new;
    v_done := v_done + 1;
  END LOOP;

  -- leaderboard_decorations, two anchors in one body.
  SELECT pg_get_functiondef(p.oid) INTO v_def
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'leaderboard_decorations';
  IF position('my_halqa_id()' IN v_def) = 0 THEN
    v_new := replace(replace(v_def, v_deco_a, v_deco_b), v_deco_c, v_deco_d);
    IF position('my_halqa_id()' IN v_new) = 0 THEN
      v_missed := v_missed || 'leaderboard_decorations ';
    ELSIF v_new LIKE '%circle_crowns c WHERE%' AND v_new LIKE '%member_medals m
   WHERE%' THEN
      EXECUTE v_new;
      v_done := v_done + 1;
    ELSE
      v_missed := v_missed || 'leaderboard_decorations(one-of-two) ';
    END IF;
  ELSE
    v_done := v_done + 1;
  END IF;

  RAISE NOTICE 'scoped % definer functions to the caller''s halqa', v_done;
  IF v_missed <> '' THEN
    RAISE EXCEPTION 'ANCHOR NOT FOUND, so these were left LEAKING: %', v_missed;
  END IF;
END;
$harden$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · Proof
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ THE FUNCTIONS ARE CALLED, NOT READ. A definer function's scope cannot be
-- checked by reading policy text — policies do not apply to it — and it cannot
-- be checked by grepping its body either, which is how these survived 157. So
-- this builds a second halqa with a circle and a crown in it, and asks a
-- Paposh member what he can see.
DO $verify$
DECLARE
  v_other  UUID;
  v_circle UUID;
  v_member UUID;
  v_seen   INT;
  v_before INT;
BEGIN
  SELECT id INTO v_member FROM profiles
   WHERE role <> 'nazim' AND is_active AND circle_id IS NOT NULL LIMIT 1;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);

  SELECT COUNT(*) INTO v_before FROM leaderboard_circles();

  INSERT INTO halqas (name) VALUES ('__verify_161__') RETURNING id INTO v_other;
  INSERT INTO circles (name, halqa_id)
  VALUES ('__verify_circle__', v_other) RETURNING id INTO v_circle;

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position, consistency,
     is_ranked, programs_held, attendances, active_members, halqa_id)
  SELECT leaderboard_current_season(), 'circle', NULL, v_circle, 1, 1.0,
         TRUE, 0, 0, 0, v_other;

  INSERT INTO circle_crowns (circle_id, year, halqa_id)
  VALUES (v_circle, 1999, v_other);

  -- (a) The board a member actually reads.
  SELECT COUNT(*) INTO v_seen FROM leaderboard_circles();
  IF v_seen = v_before THEN
    RAISE NOTICE 'OK   leaderboard_circles() ignores the other halqa (% rows)', v_seen;
  ELSE
    RAISE NOTICE 'FAIL leaderboard_circles() grew from % to %', v_before, v_seen;
  END IF;

  -- (b) Its decorations.
  SELECT COUNT(*) INTO v_seen FROM leaderboard_decorations() d
   WHERE d.entity_id = v_circle;
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   leaderboard_decorations() hides the other halqa''s crown';
  ELSE
    RAISE NOTICE 'FAIL a foreign crown is on this member''s board';
  END IF;

  -- (c) A named lookup with a guessed id — the shape a client controls.
  SELECT COUNT(*) INTO v_seen
    FROM leaderboard_standing_detail('circle', v_circle);
  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   leaderboard_standing_detail() refuses a foreign circle';
  ELSE
    RAISE NOTICE 'FAIL a foreign circle''s standing was returned';
  END IF;

  -- (d) And the board still WORKS, which is the failure a scoping patch is
  --     most likely to produce and which looks identical to success.
  IF v_before > 0 THEN
    RAISE NOTICE 'OK   and his own board is not empty (% rows)', v_before;
  ELSE
    RAISE NOTICE 'FAIL his own board is empty — the scoping went too far';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);

  DELETE FROM circle_crowns WHERE halqa_id = v_other;
  DELETE FROM leaderboard_standings WHERE halqa_id = v_other;
  DELETE FROM circles WHERE halqa_id = v_other;
  DELETE FROM halqas  WHERE id = v_other;
  RAISE NOTICE 'OK   verification halqa removed';
END;
$verify$;

COMMIT;
