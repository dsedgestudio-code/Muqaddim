-- ═══════════════════════════════════════════════════════════════════════════
-- 136 · THE NAZIM FILES A REPORT TOO
--
-- Run AFTER 135. IDEMPOTENT. Widens one CHECK. Nothing else.
--
-- ── THE FOURTH REPORT ──────────────────────────────────────────────────────
-- `report_type` allowed circle, pocket and bazm_summary. The Nazim's report is
-- the fourth and the last: it is the finish line of the whole chain, and the
-- only thing that happens after it is a PDF.
--
-- It is YEARLY, and it aggregates the yearly reports beneath it — each circle
-- and each Bazm files its own twelve-month roll-up first, and the Nazim's
-- gathers those rather than re-adding every monthly row.
--
-- ── WHY THIS PATCH IS ONE LINE ─────────────────────────────────────────────
-- Everything else the Nazim report needs already exists, which is worth
-- stating so the next reader does not go looking:
--   * `rudad_select_nazim` is a bare `is_nazim()` — the Nazim already reads
--     every report, including their own.
--   * `rudad_insert` already leads with `is_nazim()`, so no write branch is
--     needed either.
--   * `is_yearly` and the reserved `month = 0` already exist (99g), and
--     `rudad_reports_month_check` already requires month 0 for a yearly row.
--   * The scope columns stay NULL: a Nazim report belongs to no circle, no
--     pocket and no Bazm — it belongs to the organisation. The unique key
--     rebuilt in 132 reads (nazim, NULL, NULL, NULL, 0, year) under NULLS NOT
--     DISTINCT, which is exactly one Nazim report per year, unenforced by
--     anything else and correct by construction.
--
-- ⚠️ SO THE ONLY THING STANDING IN THE WAY WAS THE CHECK CONSTRAINT, and a
-- constraint is the right place for it to have stood: an unrecognised
-- report_type failed loudly at the insert rather than being stored and
-- rendering as a blank form later.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE rudad_reports DROP CONSTRAINT IF EXISTS rudad_reports_report_type_check;
ALTER TABLE rudad_reports ADD CONSTRAINT rudad_reports_report_type_check CHECK (
  report_type = ANY (ARRAY['circle'::text, 'pocket'::text,
                           'bazm_summary'::text, 'nazim'::text])
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 nazim is an allowed report type' AS check,
       (pg_get_constraintdef(oid) LIKE '%nazim%') AS allowed,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%nazim%' THEN 'OK' ELSE 'FAIL' END
         AS status
FROM pg_constraint WHERE conname = 'rudad_reports_report_type_check';

SELECT '§1 the other three survived the replace' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%circle%'
             AND pg_get_constraintdef(oid) LIKE '%pocket%'
             AND pg_get_constraintdef(oid) LIKE '%bazm_summary%'
            THEN 'OK' ELSE 'FAIL — a report type was dropped' END AS status
FROM pg_constraint WHERE conname = 'rudad_reports_report_type_check';

-- ⚠️ THE WRITE. Patch 132 passed seven catalogue checks and its INSERT found a
-- constraint it had never touched; 133 exists because of it. The same shape of
-- surprise is possible here — `rudad_bazm_needs_id` and the rebuilt unique key
-- both apply to a row this patch has never inserted before.
DO $verify$
DECLARE
  v_nazim UUID;
  v_err   TEXT;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  IF v_nazim IS NULL THEN
    RAISE NOTICE 'SKIP §2 no Nazim to file a test report as';
    RETURN;
  END IF;

  BEGIN
    INSERT INTO rudad_reports (report_type, submitted_by, month, year, is_yearly)
    VALUES ('nazim', v_nazim, 0, 2098, TRUE);
    RAISE NOTICE 'OK   §2 a Nazim yearly report inserts with every scope NULL';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §2 the Nazim report was refused: % (%)', v_err, SQLSTATE;
  END;

  -- One per year, by the unique key rebuilt in 132. Two would mean the
  -- organisation had two different accounts of the same year.
  BEGIN
    INSERT INTO rudad_reports (report_type, submitted_by, month, year, is_yearly)
    VALUES ('nazim', v_nazim, 0, 2098, TRUE);
    RAISE NOTICE 'FAIL §2 a SECOND Nazim report for the same year was accepted';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'OK   §2 only one Nazim report per year is possible';
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'INFO §2 refused, but not by the unique key: %', v_err;
  END;

  -- And the constraint still refuses something it never heard of.
  BEGIN
    INSERT INTO rudad_reports (report_type, submitted_by, month, year)
    VALUES ('markaz', v_nazim, 1, 2098);
    RAISE NOTICE 'FAIL §2 an unknown report_type was accepted';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §2 an unknown report_type is still refused';
  END;

  DELETE FROM rudad_reports WHERE year = 2098;
  RAISE NOTICE 'OK   §2 verification rows removed';
END
$verify$;
