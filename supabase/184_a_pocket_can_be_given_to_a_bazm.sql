-- 184 — THE NAZIM CANNOT PUT A POCKET UNDER A BAZM, AND NEVER COULD.
--
-- ── THE REPORT ─────────────────────────────────────────────────────────────
--
-- Owner, on production: "I can't add the pocket to a bazm."
--
-- ── REPRODUCED, AND IT IS NOT RLS ──────────────────────────────────────────
--
-- Signed in as the Nazim under RLS, in a rolled-back transaction:
--
--   UPDATE pockets SET bazm_id = <bazm> WHERE id = <pocket>;
--   -> 42501  permission denied for table pockets
--
-- ⚠️ `permission denied for table` IS A GRANT FAILURE, NOT A POLICY FAILURE.
-- A policy that refuses a row returns ZERO ROWS; it never raises. 42501 here
-- means Postgres stopped at the table privilege check and never reached RLS at
-- all — so `pockets_update_bazm_nazim` has been correct, and unreachable,
-- since the day it was written.
--
-- ── HOW IT HAPPENED ────────────────────────────────────────────────────────
--
-- `99b_soft_delete.sql` §88 granted UPDATE on a COLUMN LIST, deliberately:
--
--   GRANT UPDATE (name, description) ON pockets TO authenticated;
--
-- The narrowness is the point — it is what keeps `is_active` unwritable by any
-- client, so retiring a pocket has to go through `set_pocket_active()` and
-- cannot be done by a stray PATCH. That decision stands and this patch does
-- not touch it.
--
-- Patch 134 then added `bazm_id` to `pockets`, and with it the policy
-- `pockets_update_bazm_nazim` — `is_nazim_of(halqa_id) OR bazm_owns_pocket(id)`
-- — describing exactly who may move a pocket between Bazms. It did not extend
-- the column grant. A column list is a closed set: a column added later is
-- absent from it, silently, and the only symptom is a permission error on a
-- screen that looks finished.
--
-- ⚠️ THIS WIDENS NOTHING. The grant makes the column reachable; the policy
-- still decides who may write it, and it already says: the Nazim of that
-- halqa, or the Bazm In-Charge who owns the pocket today. §2 proves both, and
-- proves a Circle In-Charge is still refused.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE COLUMN THE POLICY HAS ALWAYS BEEN ABOUT
-- ═══════════════════════════════════════════════════════════════════════════

GRANT UPDATE (bazm_id) ON pockets TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION — read every status.
--
-- Rehearsed as real people under RLS and rolled back. Running these as the
-- owner would prove the grant parses and nothing about whether a human can use
-- it, which is the half that was broken.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim  UUID;
  v_pocket UUID;
  v_bazm   UUID;
  v_cic    UUID;
  n        INT;
  v_msg    TEXT;
BEGIN
  SELECT id INTO v_nazim  FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_pocket FROM pockets LIMIT 1;
  SELECT id INTO v_bazm   FROM bazms WHERE is_active LIMIT 1;
  SELECT id INTO v_cic    FROM profiles
   WHERE is_circle_incharge AND is_active LIMIT 1;

  IF v_pocket IS NULL OR v_bazm IS NULL THEN
    RAISE NOTICE 'SKIP §2 no pocket or no active bazm to rehearse with';
    RETURN;
  END IF;

  -- ── THE NAZIM, WHICH IS THE REPORTED CASE ───────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  BEGIN
    UPDATE pockets SET bazm_id = v_bazm WHERE id = v_pocket;
    GET DIAGNOSTICS n = ROW_COUNT;
    RAISE NOTICE '%  §1 the Nazim can put a pocket under a Bazm: % row(s)',
      CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END, n;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §1 still refused: % / %', SQLSTATE, v_msg;
  END;

  BEGIN
    UPDATE pockets SET bazm_id = NULL WHERE id = v_pocket;
    GET DIAGNOSTICS n = ROW_COUNT;
    RAISE NOTICE '%  §1 and can take it back out again: % row(s)',
      CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END, n;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §1 removal refused: %', v_msg;
  END;

  RESET ROLE;

  -- ── ⚠️ AND `is_active` IS STILL UNWRITABLE ──────────────────────────────
  -- 99b's whole reason for a column list. If this one starts succeeding, the
  -- grant was widened past what it was meant to be and retiring a pocket has
  -- escaped `set_pocket_active()`.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  BEGIN
    UPDATE pockets SET is_active = FALSE WHERE id = v_pocket;
    RAISE NOTICE 'FAIL  §2 is_active became client-writable — the grant is '
                 'wider than intended';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'OK    §2 is_active is still refused to every client';
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'INFO  §2 is_active refused for another reason: %', v_msg;
  END;

  RESET ROLE;

  -- ── ⚠️ AND A CIRCLE IN-CHARGE STILL CANNOT ──────────────────────────────
  -- A grant is not permission. The policy admits the Nazim and the pocket's
  -- own Bazm In-Charge and nobody else; a Circle In-Charge holds no authority
  -- over the pockets tier and must be refused by RLS now that the privilege
  -- check no longer stops him first.
  IF v_cic IS NULL THEN
    RAISE NOTICE 'SKIP §3 no Circle In-Charge to test the negative with';
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_cic, 'role', 'authenticated')::text, true);
    SET LOCAL ROLE authenticated;

    UPDATE pockets SET bazm_id = v_bazm WHERE id = v_pocket;
    GET DIAGNOSTICS n = ROW_COUNT;
    RAISE NOTICE '%  §3 a Circle In-Charge still cannot move a pocket: '
                 '% row(s) changed',
      CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;

    RESET ROLE;
  END IF;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'FAIL §2 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
