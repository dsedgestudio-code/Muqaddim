-- 180 — THREE DEFECTS IN `assign_role`, TWO OF THEM MINE, ONE ALREADY LIVE.
--
-- ── §A WHAT IS BROKEN TODAY, ON FOUR OF FIVE ACCOUNTS ──────────────────────
--
-- Patch 173 made the department exclusive with the other responsibilities —
-- "one responsibility at a time", the owner's rule — and wrote it as:
--
--   department = CASE WHEN p_new_role IN ('finance','library')
--                     THEN p_new_role ELSE NULL END
--
-- `NULL` is wrong. The column's resting value is `'general'`: that is what
-- `handle_new_user` inserts, what `add_nazim`, `hand_over_seat`, `seat_ilaqa`,
-- `set_member_rank` and `promote_user_to_nazim` all write, and what
-- `become_guest` tests against. `assign_role` is the ONLY function in the
-- database that has ever written NULL there.
--
-- ⚠️ AND IT HAS ALREADY HAPPENED. Four of the five live profiles — every
-- In-Charge in the organisation — carry `department IS NULL` right now. The
-- cost is not theoretical:
--
--   · `become_guest` refuses them. Its guard is
--     `me.department IS DISTINCT FROM 'general'`, and NULL is distinct from
--     everything, so it reports "someone holding a responsibility cannot
--     become a guest" to somebody holding nothing at all.
--   · every `WHERE department = 'general'` in the app and in SQL skips them
--     silently, because NULL matches no equality test.
--
-- ── §B AND THE DEMOTION REACHES INTO OTHER HALQAS ──────────────────────────
--
-- Patch 176 gave the two departments a demotion branch, which they had never
-- had. It was written without a halqa clause:
--
--   WHERE department = p_new_role AND is_active AND id <> p_profile_id
--
-- Every other demotion in this function is scoped — by circle, by pocket, by
-- bazm, each of which belongs to exactly one halqa. This one matches the whole
-- database. Appointing a Finance Rufqa in one halqa strips the Finance Rufqa
-- of every OTHER halqa, and hands them a handover flag they never asked for.
--
-- With one tenant live that is invisible. It is still a cross-tenant privilege
-- change sitting in the one function that exists to reason about privilege,
-- and it is the literal shape of "adding a person changed somebody else's
-- role".
--
-- The two partial unique indexes 176 added have the same fault for the same
-- reason — `UNIQUE (department) WHERE department='finance'` allows ONE finance
-- holder in the entire database rather than one per halqa — so §4 replaces
-- them.
--
-- ── §C AND THE GRACE IS 24 HOURS, NOT 7 DAYS ───────────────────────────────
--
-- Owner's correction, stated twice: the handover window is twenty-four hours.
-- It exists so an outgoing In-Charge can train the incoming one — the
-- predecessor keeps READ access, the successor has read and write — and a week
-- of a former In-Charge still reading his old circle is not that.
--
-- `handover_until` is read by `is_in_handover()`, and nothing else computes a
-- window of its own, so this one constant is the whole of the change.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE FUNCTION
--
-- Three changes, and nothing else is touched: the grace is 24 hours, the
-- department demotion is scoped to the halqa, and both places that clear a
-- department write 'general' instead of NULL.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.assign_role(
  p_profile_id UUID,
  p_new_role   TEXT,
  p_circle_id  UUID DEFAULT NULL,
  p_pocket_id  UUID DEFAULT NULL,
  p_bazm_id    UUID DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  -- ⚠️ 24 HOURS. Owner's correction. Long enough to show the new In-Charge
  -- where everything is, short enough that it is a handover rather than a
  -- second person quietly retaining sight of a circle for a week.
  v_grace    TIMESTAMPTZ := NOW() + INTERVAL '24 hours';
  v_halqa    UUID;
  v_out      UUID;   -- whoever is stepping down, if anybody is
  v_out_name TEXT;
  v_actor    TEXT;
BEGIN
  SELECT halqa_id INTO v_halqa FROM profiles WHERE id = p_profile_id;

  IF NOT is_nazim_of(v_halqa) THEN
    RAISE EXCEPTION 'Only the Nazim may assign a role' USING ERRCODE = '42501';
  END IF;

  IF p_new_role NOT IN ('circle_incharge','bazm_incharge','pocket_incharge',
                        'finance','library','member') THEN
    RAISE EXCEPTION 'Unknown role: %', p_new_role;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'No such profile';
  END IF;

  IF p_new_role <> 'member'
     AND NOT EXISTS (SELECT 1 FROM profiles
                      WHERE id = p_profile_id AND role IN ('roofka','nazim')) THEN
    RAISE EXCEPTION 'Promote to Roufka before assigning a responsibility';
  END IF;

  IF p_circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM circles WHERE id = p_circle_id) THEN
    RAISE EXCEPTION 'No such circle';
  END IF;
  IF p_pocket_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM pockets WHERE id = p_pocket_id) THEN
    RAISE EXCEPTION 'No such pocket';
  END IF;
  IF p_bazm_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM bazms WHERE id = p_bazm_id AND is_active) THEN
    RAISE EXCEPTION 'No such active bazm';
  END IF;

  IF p_new_role = 'circle_incharge' AND p_circle_id IS NULL THEN
    RAISE EXCEPTION 'circle_incharge requires a circle';
  END IF;
  IF p_new_role = 'pocket_incharge' AND p_pocket_id IS NULL THEN
    RAISE EXCEPTION 'pocket_incharge requires a pocket';
  END IF;
  IF p_new_role = 'bazm_incharge' AND p_bazm_id IS NULL THEN
    RAISE EXCEPTION 'bazm_incharge requires a bazm';
  END IF;

  -- ⚠️ BEFORE THE FIRST DEMOTION, AND THAT WORD MATTERS. 159 refuses any write
  -- to a privilege field unless this flag is set. Patch 170 added it but placed
  -- it after the BAZM demotion, so replacing a sitting Bazm In-Charge still
  -- failed while the other two worked, and 170's own verification exercised
  -- only circle and finance. Every write below this line touches a guarded
  -- field.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- ⚠️ SCOPED DEMOTION. This used to read
  --   `WHERE is_bazm_incharge AND id <> p_profile_id`
  -- which demoted every Bazm In-Charge in the organisation. With one Bazm that
  -- was a handover; with several it is a coup.
  IF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge
       AND bazm_id = p_bazm_id
       AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;

  IF p_new_role = 'circle_incharge' THEN
    UPDATE profiles SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE is_circle_incharge AND circle_id = p_circle_id AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;

  IF p_new_role = 'pocket_incharge' THEN
    UPDATE profiles SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE is_pocket_incharge AND pocket_id = p_pocket_id AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;

  -- ⚠️ SCOPED TO THIS HALQA — see §B. A circle, a pocket and a bazm each name
  -- exactly one halqa, so those three branches were already scoped by naming
  -- one. A department names nothing, so it has to say the halqa out loud, or it
  -- reaches every tenant in the database.
  --
  -- ⚠️ AND IT HANDS BACK 'general', NOT NULL — see §A.
  IF p_new_role IN ('finance','library') THEN
    UPDATE profiles SET department = 'general', handover_until = v_grace
     WHERE department = p_new_role
       AND is_active
       AND halqa_id = v_halqa
       AND id <> p_profile_id
    RETURNING id INTO v_out;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    -- ⚠️ ONE RESPONSIBILITY AT A TIME — owner's rule, 2026-09-08 — and the
    -- value you hand back when you give one up is 'general', which is what
    -- every other function in this database writes and what `become_guest`
    -- tests against. 173 wrote NULL here and it cost four accounts.
    department         = CASE WHEN p_new_role IN ('finance','library')
                              THEN p_new_role ELSE 'general' END,
    circle_id          = COALESCE(p_circle_id, circle_id),
    pocket_id          = COALESCE(p_pocket_id, pocket_id),
    bazm_id            = COALESCE(p_bazm_id, bazm_id)
  WHERE id = p_profile_id;

  SELECT full_name INTO v_actor    FROM profiles WHERE id = auth.uid();
  SELECT full_name INTO v_out_name FROM profiles WHERE id = v_out;

  INSERT INTO audit_log (actor_id, actor_name, action, target_table,
                         target_id, details)
  VALUES (
    auth.uid(), COALESCE(v_actor, 'unknown'), 'role_assigned', 'profiles',
    p_profile_id,
    jsonb_build_object(
      'new_role',         p_new_role,
      'circle_id',        p_circle_id,
      'pocket_id',        p_pocket_id,
      'bazm_id',          p_bazm_id,
      'predecessor_id',   v_out,
      'predecessor_name', v_out_name
    )
  );
END;
$fn$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE FOUR ACCOUNTS IT HAS ALREADY DAMAGED
--
-- ⚠️ THE FLAG IS REQUIRED HERE TOO. `guard_profile_privileges` is a BEFORE
-- UPDATE trigger and `department` is one of the fields it guards. It fires
-- regardless of who is running the statement, so a migration is no more exempt
-- than the app is.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT set_config('muqaddim.privileged_op', 'on', true);

UPDATE profiles SET department = 'general' WHERE department IS NULL;

SELECT set_config('muqaddim.privileged_op', 'off', true);

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 AND IT CANNOT HAPPEN AGAIN
--
-- The same move patch 179 made on `org_members.halqa_id`, for the same reason:
-- a value that is never correct should be an error somebody reads rather than
-- a row that quietly falls out of every equality test.
--
-- ⚠️ SAFE BECAUSE `assign_role` WAS THE ONLY WRITER OF NULL. Every other
-- function that touches this column — add_nazim, hand_over_seat, handle_new_user,
-- promote_user_to_nazim, seat_ilaqa, set_member_rank — already writes 'general'.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles ALTER COLUMN department SET DEFAULT 'general';
ALTER TABLE profiles ALTER COLUMN department SET NOT NULL;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 ONE FINANCE RUFQA PER HALQA, NOT ONE PER DATABASE
--
-- 176's indexes are unique on `department` alone. Since the predicate already
-- pins that column to a single value, the index key is effectively constant:
-- it permits exactly ONE finance holder and ONE library holder across every
-- tenant. Keyed on `halqa_id` instead, it says what it was always meant to.
-- ═══════════════════════════════════════════════════════════════════════════

DROP INDEX IF EXISTS uniq_one_finance_roofka;
DROP INDEX IF EXISTS uniq_one_library_roofka;

CREATE UNIQUE INDEX uniq_one_finance_roofka
  ON profiles (halqa_id)
  WHERE department = 'finance' AND is_active;

CREATE UNIQUE INDEX uniq_one_library_roofka
  ON profiles (halqa_id)
  WHERE department = 'library' AND is_active;

-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_null  BIGINT;
  v_nazim UUID;
  v_tgt   UUID;
  v_circ  UUID;
  v_dept  TEXT;
  v_until TIMESTAMPTZ;
  v_other UUID;
BEGIN
  SELECT count(*) INTO n_null FROM profiles WHERE department IS NULL;
  RAISE NOTICE '%  §2 profiles with no department: %',
    CASE WHEN n_null = 0 THEN 'OK  ' ELSE 'FAIL' END, n_null;

  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id, circle_id INTO v_tgt, v_circ FROM profiles
   WHERE is_circle_incharge AND is_active LIMIT 1;

  IF v_nazim IS NULL OR v_tgt IS NULL THEN
    RAISE NOTICE 'SKIP §5 no Nazim or no Circle In-Charge to rehearse with';
    RETURN;
  END IF;

  -- ⚠️ REHEARSED AS THE NAZIM, UNDER RLS, AND ROLLED BACK. Calling it as the
  -- owner would prove the SQL parses and nothing about whether a human can run
  -- it — which is the half that has broken twice in this function's history.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  PERFORM assign_role(v_tgt, 'finance', NULL, NULL, NULL);
  SELECT department INTO v_dept FROM profiles WHERE id = v_tgt;
  RAISE NOTICE '%  §1 taking finance sets department: %',
    CASE WHEN v_dept = 'finance' THEN 'OK  ' ELSE 'FAIL' END,
    COALESCE(v_dept, 'NULL');

  PERFORM assign_role(v_tgt, 'circle_incharge', v_circ, NULL, NULL);
  SELECT department, handover_until INTO v_dept, v_until
    FROM profiles WHERE id = v_tgt;
  RAISE NOTICE '%  §1 giving it up hands back general, not NULL: %',
    CASE WHEN v_dept = 'general' THEN 'OK  ' ELSE 'FAIL' END,
    COALESCE(v_dept, 'NULL');

  -- ⚠️ THE GRACE IS MEASURED OFF A DEMOTION THIS BLOCK FORCES, not off
  -- whichever row happens to carry one. The first draft read the largest
  -- `handover_until` in the table and found none — because both calls above
  -- appoint the person who already held the seat, so nobody was displaced and
  -- the check silently did not run. A verification that can pass by not
  -- executing is not a verification.
  SELECT id INTO v_other FROM profiles
   WHERE id <> v_tgt AND id <> v_nazim
     AND role IN ('roofka','nazim') AND is_active
     AND halqa_id = (SELECT halqa_id FROM profiles WHERE id = v_tgt)
   LIMIT 1;

  IF v_other IS NULL THEN
    RAISE NOTICE 'SKIP §C nobody else to hand the circle to';
  ELSE
    PERFORM assign_role(v_other, 'circle_incharge', v_circ, NULL, NULL);
    SELECT handover_until INTO v_until FROM profiles WHERE id = v_tgt;

    RAISE NOTICE '%  §1 the displaced In-Charge is the one who steps down: %',
      CASE WHEN v_until IS NOT NULL THEN 'OK  ' ELSE 'FAIL' END,
      COALESCE(v_until::text, 'no grace written');

    IF v_until IS NOT NULL THEN
      RAISE NOTICE '%  §C the handover grace is 24 hours, not 7 days (% hours)',
        CASE WHEN v_until - NOW() < INTERVAL '25 hours'
              AND v_until - NOW() > INTERVAL '23 hours' THEN 'OK  ' ELSE 'FAIL' END,
        round(EXTRACT(EPOCH FROM (v_until - NOW())) / 3600);
    END IF;
  END IF;

  RESET ROLE;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'FAIL §5 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
