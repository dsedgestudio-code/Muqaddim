-- 186 — A BAZM ADDED BY MISTAKE CAN BE REMOVED, BY THE NAZIM AND NOBODY ELSE.
--
-- ── THE REPORT ─────────────────────────────────────────────────────────────
--
-- Farooq Zafar, 12 Sep: "the nazim can't delete a bazm that is added by
-- mistake and can't do basic delete".
--
-- ── WHAT WAS ACTUALLY MISSING ──────────────────────────────────────────────
--
-- Not permission. `bazms_delete_nazim` — `is_nazim_of(halqa_id)` — has been on
-- the table all along, and `authenticated` holds DELETE on it. The database has
-- always been willing.
--
-- `bazms_provider.dart` offers `add` and nothing else. No delete, no rename, no
-- retire. So the capability existed at one end and was never connected at the
-- other, which PRODUCT.md names as this project's most common defect.
--
-- ── WHY AN RPC RATHER THAN LETTING THE CLIENT ISSUE THE DELETE ─────────────
--
-- ⚠️ OWNER'S INSTRUCTION: a Bazm may be deleted by the NAZIM HIMSELF and by
-- nobody else. The policy already says that, and a policy is enough to make a
-- write safe — but it is not enough to make a FAILURE legible. Every foreign
-- key pointing at `bazms` is NO ACTION, so deleting one that still owns a
-- pocket, an expense, a programme, a Rudad or a wall post is refused by
-- Postgres with `23503` and a constraint name. That is the correct outcome
-- reported in the worst possible words, on a screen where the Nazim is trying
-- to tidy up a typo.
--
-- So this function does what the constraints would do anyway, first, and says
-- WHICH thing is in the way. The safety was never in doubt; the sentence was.
--
-- ⚠️ AND IT IS A HARD DELETE, DELIBERATELY UNLIKE CIRCLES AND POCKETS. Those
-- retire through `set_circle_active` / `set_pocket_active` because they carry
-- attendance and streak history that a delete would erase. A Bazm that can be
-- deleted here carries nothing at all — the guard below is what guarantees
-- that. A Bazm with history cannot be deleted and should not be.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE FUNCTION
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.delete_bazm(p_bazm_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_halqa UUID;
  v_name  TEXT;
  n       BIGINT;
BEGIN
  SELECT halqa_id, name INTO v_halqa, v_name FROM bazms WHERE id = p_bazm_id;

  IF v_halqa IS NULL THEN
    RAISE EXCEPTION 'No such Bazm';
  END IF;

  -- ⚠️ THE NAZIM HIMSELF, AND NOBODY ELSE — owner's instruction. Not the Bazm
  -- In-Charge: a seat holder deleting his own seat is how an organisation
  -- loses a tier by accident, and he is the one person with a reason to.
  IF NOT is_nazim_of(v_halqa) THEN
    RAISE EXCEPTION 'Only the Nazim can delete a Bazm' USING ERRCODE = '42501';
  END IF;

  -- ── WHAT IS IN THE WAY, NAMED ONE THING AT A TIME ───────────────────────
  -- Each of these would be refused by a foreign key anyway. They are checked
  -- here so the refusal arrives as a sentence somebody can act on rather than
  -- as a constraint name.

  SELECT count(*) INTO n FROM pockets WHERE bazm_id = p_bazm_id;
  IF n > 0 THEN
    RAISE EXCEPTION
      '% still has % pocket(s) under it. Move them to another Bazm first, '
      'or take them out of this one.', v_name, n;
  END IF;

  SELECT count(*) INTO n FROM profiles
   WHERE bazm_id = p_bazm_id AND is_active;
  IF n > 0 THEN
    RAISE EXCEPTION
      '% still has an In-Charge. Move that person to another Bazm or make '
      'them a member first.', v_name;
  END IF;

  SELECT count(*) INTO n FROM programs WHERE bazm_id = p_bazm_id;
  IF n > 0 THEN
    RAISE EXCEPTION
      '% has % programme(s) recorded against it. A Bazm that has held '
      'programmes is history, not a mistake — it cannot be deleted.',
      v_name, n;
  END IF;

  SELECT count(*) INTO n FROM expenses WHERE bazm_id = p_bazm_id;
  IF n > 0 THEN
    RAISE EXCEPTION
      '% has % expense(s) recorded against it and cannot be deleted.',
      v_name, n;
  END IF;

  SELECT count(*) INTO n FROM rudad_reports WHERE bazm_id = p_bazm_id;
  IF n > 0 THEN
    RAISE EXCEPTION
      '% has % Rudad report(s) filed against it and cannot be deleted.',
      v_name, n;
  END IF;

  SELECT count(*) INTO n FROM wall_posts WHERE bazm_id = p_bazm_id;
  IF n > 0 THEN
    RAISE EXCEPTION
      '% has % wall post(s) and cannot be deleted.', v_name, n;
  END IF;

  DELETE FROM bazms WHERE id = p_bazm_id;

  -- ⚠️ RECORDED. Deleting a tier of the organisation is exactly the kind of
  -- thing somebody asks about six months later, and `bazms` will no longer
  -- hold the answer.
  INSERT INTO audit_log (actor_id, actor_name, action, target_table,
                         target_id, details)
  VALUES (
    auth.uid(),
    COALESCE((SELECT full_name FROM profiles WHERE id = auth.uid()), 'unknown'),
    'bazm_deleted', 'bazms', p_bazm_id,
    jsonb_build_object('name', v_name, 'halqa_id', v_halqa));
END;
$fn$;

REVOKE ALL ON FUNCTION public.delete_bazm(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_bazm(UUID) TO authenticated;

COMMENT ON FUNCTION public.delete_bazm(UUID) IS
  'Deletes a Bazm created by mistake. Nazim only, and only when nothing '
  'references it — a Bazm with pockets, programmes, expenses, Rudad or wall '
  'posts is history and is refused with a sentence saying which.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim UUID; v_cic UUID; v_halqa UUID; v_empty UUID; v_used UUID;
  v_pocket UUID; n BIGINT; v_msg TEXT;
BEGIN
  SELECT id, halqa_id INTO v_nazim, v_halqa FROM profiles
   WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_cic FROM profiles
   WHERE is_circle_incharge AND is_active LIMIT 1;

  INSERT INTO bazms (name, halqa_id, is_active)
  VALUES ('MISTAKE BAZM', v_halqa, TRUE) RETURNING id INTO v_empty;
  INSERT INTO bazms (name, halqa_id, is_active)
  VALUES ('BUSY BAZM', v_halqa, TRUE) RETURNING id INTO v_used;

  SELECT id INTO v_pocket FROM pockets LIMIT 1;
  UPDATE pockets SET bazm_id = v_used WHERE id = v_pocket;

  -- ── A Circle In-Charge must not be able to ──────────────────────────────
  IF v_cic IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_cic, 'role','authenticated')::text, true);
    SET LOCAL ROLE authenticated;
    BEGIN
      PERFORM delete_bazm(v_empty);
      RAISE NOTICE 'FAIL  §1 a Circle In-Charge deleted a Bazm';
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE NOTICE 'OK    §1 only the Nazim may delete a Bazm';
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
      RAISE NOTICE 'OK    §1 a Circle In-Charge is refused: %', v_msg;
    END;
    RESET ROLE;
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  -- ── A Bazm with a pocket under it is refused, in words ──────────────────
  BEGIN
    PERFORM delete_bazm(v_used);
    RAISE NOTICE 'FAIL  §1 a Bazm with a pocket under it was deleted';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE '%  §1 a Bazm with a pocket is refused: %',
      CASE WHEN v_msg LIKE '%pocket%' THEN 'OK  ' ELSE 'FAIL' END, v_msg;
  END;

  -- ── And the mistake goes ────────────────────────────────────────────────
  BEGIN
    PERFORM delete_bazm(v_empty);
    SELECT count(*) INTO n FROM bazms WHERE id = v_empty;
    RAISE NOTICE '%  §1 the Nazim can delete an empty Bazm: % left',
      CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §1 the empty Bazm could not be deleted: %', v_msg;
  END;

  SELECT count(*) INTO n FROM audit_log WHERE action = 'bazm_deleted';
  RAISE NOTICE '%  §1 the deletion is recorded in the audit log: %',
    CASE WHEN n > 0 THEN 'OK  ' ELSE 'FAIL' END, n;

  RESET ROLE;
  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'FAIL §2 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
