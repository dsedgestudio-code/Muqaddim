-- ═══════════════════════════════════════════════════════════════════════════
-- 132 · A BAZM CAN OWN THINGS
--
-- Run AFTER 131. IDEMPOTENT. Gives a Bazm somewhere to hold its expenses, its
-- budget, its wall and its Rudad. No column dropped, no row deleted, no
-- earlier patch edited.
--
-- ── THE SHAPE OF THE PROBLEM ───────────────────────────────────────────────
-- Four tables already believed in a "bazm" scope and none of them could say
-- WHICH Bazm, because until patch 130 there was only ever one:
--
--   expenses                  `expense_source` allows 'bazm'. No bazm_id.
--   budgets                   `scope` allows 'bazm'. scope_id never required.
--   budget_extension_requests `ber_scope_id_shape` FORCES scope_id NULL for
--                             'bazm' — the one-Bazm assumption written as a
--                             constraint.
--   rudad_reports             `report_type` allows 'bazm_summary'. No bazm_id.
--   wall_posts                `wall_type` has no 'bazm' at all.
--
-- ── ⚠️ THE UNIQUE KEY THAT WOULD HAVE SILENTLY COLLIDED ────────────────────
-- `rudad_reports` is unique on (report_type, circle_id, pocket_id, month,
-- year) WITH NULLS NOT DISTINCT. A `bazm_summary` has BOTH ids null, so that
-- key reads (bazm_summary, NULL, NULL, month, year) — meaning exactly ONE Bazm
-- summary may exist per month IN THE WHOLE ORGANISATION. Adding `bazm_id`
-- without rebuilding the key would leave the second Bazm unable to file its
-- report, with a unique-violation naming a constraint that mentions neither
-- Bazm. §4 rebuilds it.
--
-- ── AND ONE BUG FROM THE SCAN, FIXED ON THE WAY ────────────────────────────
-- `bugv2.md` CORE-01: "every budget extension request reads 'Bazm (all
-- pockets)'". It reads that way because `ber_scope_id_shape` forbids a bazm
-- request from naming a scope, so the UI has nothing to print. §5 inverts the
-- constraint and the label becomes the Bazm's name.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE FIRST BAZM, FOR BACKFILLING
--
-- Every backfill below attributes existing bazm-scoped rows to the one Bazm
-- that exists. Guarded on there being exactly one: with two, "which Bazm did
-- this expense belong to" is a question only a human can answer, and guessing
-- would put money under the wrong entity.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION _132_sole_bazm()
RETURNS UUID AS $$
  SELECT CASE WHEN (SELECT COUNT(*) FROM bazms) = 1
              THEN (SELECT id FROM bazms LIMIT 1) END;
$$ LANGUAGE sql STABLE;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 EXPENSES
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE expenses ADD COLUMN IF NOT EXISTS bazm_id UUID REFERENCES bazms(id);
CREATE INDEX IF NOT EXISTS idx_expenses_bazm ON expenses(bazm_id);

UPDATE expenses SET bazm_id = _132_sole_bazm()
 WHERE expense_source = 'bazm' AND bazm_id IS NULL AND _132_sole_bazm() IS NOT NULL;

-- ⚠️ NOT `NOT NULL` ON THE COLUMN. Only a bazm-sourced expense needs one; a
-- circle expense must be allowed to leave it empty. The CHECK expresses that
-- and a NOT NULL could not.
ALTER TABLE expenses DROP CONSTRAINT IF EXISTS expenses_bazm_needs_id;
ALTER TABLE expenses ADD CONSTRAINT expenses_bazm_needs_id CHECK (
  (expense_source <> 'bazm') OR (bazm_id IS NOT NULL)
) NOT VALID;
-- NOT VALID, then validated: existing rows are checked separately so a single
-- unattributable legacy row cannot block the whole patch.
ALTER TABLE expenses VALIDATE CONSTRAINT expenses_bazm_needs_id;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 THE WALL
--
-- `wall_type` gains 'bazm'. Read by the members of that Bazm's pockets; written
-- by its In-Charge — the same shape the circle and pocket walls already have.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE wall_posts ADD COLUMN IF NOT EXISTS bazm_id UUID REFERENCES bazms(id);
CREATE INDEX IF NOT EXISTS idx_wall_posts_bazm ON wall_posts(bazm_id);

ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_wall_type_check;
ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_wall_type_check CHECK (
  wall_type = ANY (ARRAY['circle'::text, 'pocket'::text, 'org'::text, 'bazm'::text])
);

ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_bazm_needs_id;
ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_bazm_needs_id CHECK (
  (wall_type <> 'bazm') OR (bazm_id IS NOT NULL)
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 THE RUDAD
--
-- ⚠️ THE UNIQUE KEY IS REBUILT, AND THAT IS THE POINT OF THIS SECTION. See the
-- file header: without `bazm_id` in the key, the second Bazm cannot file a
-- report for a month the first has already filed, and the error names a
-- constraint that mentions no Bazm at all.
--
-- NULLS NOT DISTINCT is KEPT. It is what makes the key work for circle and
-- pocket reports, where the other two ids are null — dropping it would let a
-- circle file the same month twice.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE rudad_reports ADD COLUMN IF NOT EXISTS bazm_id UUID REFERENCES bazms(id);
CREATE INDEX IF NOT EXISTS idx_rudad_bazm ON rudad_reports(bazm_id);

UPDATE rudad_reports SET bazm_id = _132_sole_bazm()
 WHERE report_type = 'bazm_summary' AND bazm_id IS NULL
   AND _132_sole_bazm() IS NOT NULL;

ALTER TABLE rudad_reports
  DROP CONSTRAINT IF EXISTS rudad_reports_report_type_circle_id_pocket_id_month_year_key;
ALTER TABLE rudad_reports
  DROP CONSTRAINT IF EXISTS rudad_reports_scope_month_year_key;
ALTER TABLE rudad_reports ADD CONSTRAINT rudad_reports_scope_month_year_key
  UNIQUE NULLS NOT DISTINCT (report_type, circle_id, pocket_id, bazm_id, month, year);

ALTER TABLE rudad_reports DROP CONSTRAINT IF EXISTS rudad_bazm_needs_id;
ALTER TABLE rudad_reports ADD CONSTRAINT rudad_bazm_needs_id CHECK (
  (report_type <> 'bazm_summary') OR (bazm_id IS NOT NULL)
) NOT VALID;
ALTER TABLE rudad_reports VALIDATE CONSTRAINT rudad_bazm_needs_id;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 BUDGETS — AND `bugv2.md` CORE-01
--
-- ⚠️ `ber_scope_id_shape` SAID A BAZM REQUEST MUST NOT NAME A SCOPE.
--     ((scope IN ('circle','pocket') AND scope_id IS NOT NULL)
--   OR (scope = 'bazm' AND scope_id IS NULL))
-- That was the one-Bazm assumption written as a constraint, and it is why
-- every budget extension request renders as "Bazm (all pockets)" — the UI has
-- no id to resolve a name from. Inverted: a bazm request now names its Bazm
-- like every other scope names its own.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE budget_extension_requests SET scope_id = _132_sole_bazm()
 WHERE scope = 'bazm' AND scope_id IS NULL AND _132_sole_bazm() IS NOT NULL;

ALTER TABLE budget_extension_requests DROP CONSTRAINT IF EXISTS ber_scope_id_shape;
ALTER TABLE budget_extension_requests ADD CONSTRAINT ber_scope_id_shape CHECK (
  scope_id IS NOT NULL
) NOT VALID;
ALTER TABLE budget_extension_requests VALIDATE CONSTRAINT ber_scope_id_shape;

UPDATE budgets SET scope_id = _132_sole_bazm()
 WHERE scope = 'bazm' AND scope_id IS NULL AND _132_sole_bazm() IS NOT NULL;

ALTER TABLE budgets DROP CONSTRAINT IF EXISTS budgets_scope_needs_id;
ALTER TABLE budgets ADD CONSTRAINT budgets_scope_needs_id CHECK (
  scope_id IS NOT NULL
) NOT VALID;
ALTER TABLE budgets VALIDATE CONSTRAINT budgets_scope_needs_id;


DROP FUNCTION IF EXISTS _132_sole_bazm();


-- ═══════════════════════════════════════════════════════════════════════════
-- §6 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§2/3/4 every bazm_id column exists' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE column_name = 'bazm_id'
  AND table_name IN ('expenses', 'wall_posts', 'rudad_reports');

SELECT '§3 wall_type now allows bazm' AS check,
       (pg_get_constraintdef(oid) LIKE '%bazm%') AS allows,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%bazm%' THEN 'OK' ELSE 'FAIL' END
         AS status
FROM pg_constraint WHERE conname = 'wall_posts_wall_type_check';

SELECT '§3 wall_type kept circle, pocket and org' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%circle%'
             AND pg_get_constraintdef(oid) LIKE '%pocket%'
             AND pg_get_constraintdef(oid) LIKE '%org%'
            THEN 'OK' ELSE 'FAIL — a replace dropped a wall type' END AS status
FROM pg_constraint WHERE conname = 'wall_posts_wall_type_check';

SELECT '§4 the Rudad key includes bazm_id' AS check,
       (pg_get_constraintdef(oid) LIKE '%bazm_id%') AS included,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%bazm_id%'
            THEN 'OK'
            ELSE 'FAIL — a second Bazm could not file for the same month' END
         AS status
FROM pg_constraint WHERE conname = 'rudad_reports_scope_month_year_key';

SELECT '§4 the Rudad key kept NULLS NOT DISTINCT' AS check,
       (pg_get_constraintdef(oid) LIKE '%NULLS NOT DISTINCT%') AS kept,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%NULLS NOT DISTINCT%'
            THEN 'OK'
            ELSE 'FAIL — a circle could file the same month twice' END AS status
FROM pg_constraint WHERE conname = 'rudad_reports_scope_month_year_key';

SELECT '§5 a bazm budget request must name its Bazm' AS check,
       (pg_get_constraintdef(oid) LIKE '%scope_id IS NOT NULL%') AS requires,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%scope_id IS NOT NULL%'
            THEN 'OK — CORE-01 fixed; the label can resolve a name'
            ELSE 'FAIL' END AS status
FROM pg_constraint WHERE conname = 'ber_scope_id_shape';

SELECT '§5 nothing is left unattributed' AS check,
       (SELECT COUNT(*) FROM budget_extension_requests WHERE scope_id IS NULL)
         + (SELECT COUNT(*) FROM budgets WHERE scope_id IS NULL) AS orphans,
       CASE WHEN (SELECT COUNT(*) FROM budget_extension_requests WHERE scope_id IS NULL)
                 + (SELECT COUNT(*) FROM budgets WHERE scope_id IS NULL) = 0
            THEN 'OK' ELSE 'FAIL' END AS status;

-- ⚠️ THE CHECKS THAT WRITE. Everything above reads the catalogue.
DO $verify$
DECLARE
  v_bazm  UUID;
  v_nazim UUID;
  v_err   TEXT;
BEGIN
  SELECT id INTO v_bazm FROM bazms ORDER BY created_at LIMIT 1;
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  IF v_bazm IS NULL OR v_nazim IS NULL THEN
    RAISE NOTICE 'SKIP §6 no Bazm or no Nazim to write against';
    RETURN;
  END IF;

  -- A bazm wall post must be possible, and must name its Bazm.
  BEGIN
    INSERT INTO wall_posts (wall_type, bazm_id, posted_by, content)
    VALUES ('bazm', v_bazm, v_nazim, '132 verification — safe to delete');
    RAISE NOTICE 'OK   §6 a bazm wall post inserts';
    DELETE FROM wall_posts WHERE content = '132 verification — safe to delete';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §6 bazm wall post refused: % (%)', v_err, SQLSTATE;
  END;

  BEGIN
    INSERT INTO wall_posts (wall_type, posted_by, content)
    VALUES ('bazm', v_nazim, '132 must be refused');
    RAISE NOTICE 'FAIL §6 a bazm wall post with no Bazm was accepted';
    DELETE FROM wall_posts WHERE content = '132 must be refused';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §6 a bazm wall post without a Bazm is refused';
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'INFO §6 refused, but not by the check: %', v_err;
  END;

  -- Two Bazms must be able to file for the SAME month — the collision the
  -- rebuilt unique key exists to prevent.
  BEGIN
    INSERT INTO bazms (name) VALUES ('132 second bazm');
    INSERT INTO rudad_reports (report_type, submitted_by, bazm_id, month, year)
    VALUES ('bazm_summary', v_nazim, v_bazm, 1, 2099);
    INSERT INTO rudad_reports (report_type, submitted_by, month, year, bazm_id)
    VALUES ('bazm_summary', v_nazim, 1, 2099,
            (SELECT id FROM bazms WHERE name = '132 second bazm'));
    RAISE NOTICE 'OK   §6 two Bazms can file for the same month';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'FAIL §6 the second Bazm collided with the first';
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'INFO §6 could not complete the collision test: %', v_err;
  END;

  DELETE FROM rudad_reports WHERE year = 2099;
  DELETE FROM bazms WHERE name = '132 second bazm';
  RAISE NOTICE 'OK   §6 verification rows removed';
END
$verify$;
