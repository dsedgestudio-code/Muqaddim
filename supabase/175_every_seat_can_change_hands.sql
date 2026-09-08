-- 175 — EVERY SEAT CAN CHANGE HANDS. Rehearsal: it ROLLS BACK.
--
-- The standing check for the bug 174 fixed, kept as its own file so it can be
-- re-run on its own after any change to assign_role.
--
-- ⚠️ IT SEATS SOMEBODY FIRST, THEN REPLACES THEM. An appointment with nobody
-- to replace never runs a demotion branch, and the demotion is where the bug
-- lived — which is why 170 reported OK while a Bazm could not change hands.
-- Appointing into an EMPTY seat is not a test of handing one over.
BEGIN;
CREATE TEMP TABLE r(section TEXT, verdict TEXT, subject TEXT, note TEXT) ON COMMIT DROP;
DO $$
DECLARE v_nazim UUID; v_a UUID; v_b UUID; v_bazm UUID;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_bazm FROM bazms WHERE is_active LIMIT 1;
  SELECT id INTO v_a FROM profiles WHERE role='roofka' AND is_active AND id<>v_nazim LIMIT 1;
  SELECT id INTO v_b FROM profiles WHERE role='roofka' AND is_active AND id NOT IN (v_nazim,v_a) LIMIT 1;

  PERFORM set_config('request.jwt.claims', json_build_object('sub',v_nazim)::text, true);
  SET LOCAL ROLE authenticated;
  -- Seat the first one. No incumbent, so no demotion runs.
  PERFORM assign_role(v_a, 'bazm_incharge', NULL, NULL, v_bazm);
  RESET ROLE;
  INSERT INTO r VALUES ('bazm','WORKS','seat the first Bazm In-Charge','no incumbent to demote');

  PERFORM set_config('request.jwt.claims', json_build_object('sub',v_nazim)::text, true);
  BEGIN
    SET LOCAL ROLE authenticated;
    -- Now there IS an incumbent, so the demotion branch runs.
    PERFORM assign_role(v_b, 'bazm_incharge', NULL, NULL, v_bazm);
    RESET ROLE;
    INSERT INTO r VALUES ('bazm','WORKS','replace a sitting Bazm In-Charge','no error');
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    INSERT INTO r VALUES ('bazm','BROKEN','replace a sitting Bazm In-Charge', SQLERRM);
  END;
END $$;
SELECT * FROM r;
ROLLBACK;
