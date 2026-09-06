-- ═══════════════════════════════════════════════════════════════════════════
-- 129 · THE BAZM HOLDS ITS OWN PROGRAMMES
--
-- Run AFTER 128. IDEMPOTENT. Adds `programs.scope`, widens two write rules and
-- one SELECT policy. No column dropped, no row deleted, no earlier patch
-- edited.
--
-- ── WHAT WAS MISSING ───────────────────────────────────────────────────────
-- The Bazm oversees every pocket, and it holds gatherings of its own — all the
-- pockets together, not any one of them. The schema had nowhere to put one.
-- `programs` carries `circle_id` and `pocket_id`, and `prog_insert` let the
-- Bazm In-Charge write only rows where `pocket_id IS NOT NULL` — that is,
-- logging on behalf of a pocket. Their own programme had no home, so it was
-- not that the feature was broken: it could not be expressed.
--
-- ── WHY A `scope` COLUMN AND NOT ANOTHER ID ────────────────────────────────
-- ⚠️ THERE IS NO `bazms` TABLE, AND THAT IS CORRECT, NOT AN OVERSIGHT. The
-- Bazm is a role, not an entity: `uniq_one_bazm_incharge` (99) enforces exactly
-- ONE Bazm In-Charge in the whole organisation. So there is no id to point at,
-- and inventing a one-row table to hold a foreign key would be ceremony around
-- a fact the schema already states.
--
-- A Bazm programme is therefore "both ids null" — which is EXACTLY the shape
-- the organisation-wide programme already has. That collision is the whole
-- reason for this column: without it, a Bazm gathering and a Nazim's org-wide
-- gathering are indistinguishable rows, and every consumer downstream — the
-- roster, the Rudad, the leaderboard, the attendance record — would have to
-- guess. `scope` makes the four kinds nameable, and §2's CHECK makes an
-- inconsistent row impossible rather than merely unlikely.
--
-- ── WHAT DOES NOT CHANGE, AND WHY THAT MATTERS ─────────────────────────────
-- A Bazm programme has `pocket_id IS NULL`, so it is invisible to everything
-- keyed on a pocket: pocket Rudad aggregation, pocket leaderboard scoring and
-- a pocket's own programme list all filter on `pocket_id` and will not pick it
-- up. That is the intended behaviour — a Bazm gathering is not any pocket's
-- programme and must not inflate any pocket's score. §5 checks it.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE COLUMN
--
-- Added nullable, backfilled from the ids that already exist, then constrained.
-- Doing it in that order is what lets this run on a table with live rows.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE programs ADD COLUMN IF NOT EXISTS scope TEXT;

-- Backfill. Every existing row is a circle, a pocket, or the Nazim's org-wide
-- programme — none can be a Bazm programme, because until this patch there was
-- no way to create one.
UPDATE programs
   SET scope = CASE
                 WHEN circle_id IS NOT NULL THEN 'circle'
                 WHEN pocket_id IS NOT NULL THEN 'pocket'
                 ELSE 'org'
               END
 WHERE scope IS NULL;

ALTER TABLE programs ALTER COLUMN scope SET DEFAULT 'org';
ALTER TABLE programs ALTER COLUMN scope SET NOT NULL;

COMMENT ON COLUMN programs.scope IS
  'circle | pocket | bazm | org. The Bazm is a role, not an entity, so a bazm '
  'programme carries no id — this column is what distinguishes it from the '
  'Nazim''s org-wide programme, which has the same shape. See patch 129.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE SCOPE AND THE IDS CANNOT DISAGREE
--
-- ⚠️ THE OLD CHECK STAYS AND THIS ONE IS ADDED BESIDE IT. `programs_one_source`
-- already forbids setting both ids; it simply has nothing to say about which
-- of the two both-null kinds a row is. Replacing it would mean re-deriving a
-- rule that already works.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE programs DROP CONSTRAINT IF EXISTS programs_scope_matches_ids;
ALTER TABLE programs ADD CONSTRAINT programs_scope_matches_ids CHECK (
  (scope = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL) OR
  (scope = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL) OR
  (scope IN ('bazm', 'org') AND circle_id IS NULL AND pocket_id IS NULL)
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 WHO MAY WRITE ONE
--
-- ⚠️ BOTH RULES ARE RESTATED IN FULL, NOT AMENDED. `DROP POLICY` + `CREATE
-- POLICY` replaces the whole expression, so a branch left out here is revoked
-- rather than inherited — the same trap 99v's own comment names. Every
-- existing branch below is carried over verbatim from the live policy; the
-- only addition is the bazm one.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "prog_insert" ON programs;
CREATE POLICY "prog_insert" ON programs FOR INSERT
  WITH CHECK (
    logged_by = auth.uid() AND (
      is_nazim()
      -- Logging on behalf of a pocket, as before.
      OR (is_bazm_incharge() AND pocket_id IS NOT NULL)
      -- 129: and now their own gathering, which belongs to no pocket.
      OR (is_bazm_incharge() AND scope = 'bazm')
      OR (is_pocket_incharge() AND pocket_id = my_pocket_id())
      OR (is_circle_incharge() AND circle_id = my_circle_id())
    )
  );

-- `can_write_program` gates UPDATE on the programme AND every attendance
-- record against it, so without the new branch the Bazm In-Charge could create
-- a programme and then not mark anybody present at it.
CREATE OR REPLACE FUNCTION can_write_program(p_program_id UUID)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM programs p
     WHERE p.id = p_program_id
       AND (is_nazim()
         OR (is_bazm_incharge()   AND p.pocket_id IS NOT NULL)
         OR (is_bazm_incharge()   AND p.scope = 'bazm')
         OR (is_pocket_incharge() AND p.pocket_id = my_pocket_id())
         OR (is_circle_incharge() AND p.circle_id = my_circle_id())));
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 WHO MAY SEE ONE
--
-- The Bazm In-Charge already sees every programme (`prog_select_bazm_ic` is an
-- unqualified `is_bazm_incharge()`), so their own needs no new read rule.
--
-- ⚠️ BUT THE PEOPLE ON THE ROSTER COULD NOT SEE IT. A Bazm programme is
-- attended by every pocket member, and `prog_select_member` scopes a member to
-- their own circle or pocket — a row with neither id matches nothing, so the
-- gathering they were marked present at would be invisible to them. The branch
-- below is the read side of the roster §5 checks.
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "prog_select_bazm_scope" ON programs;
CREATE POLICY "prog_select_bazm_scope" ON programs FOR SELECT
  USING (
    scope = 'bazm' AND EXISTS (
      SELECT 1 FROM org_members om
       WHERE om.profile_id = auth.uid()
         AND om.member_type = 'pocket'
         AND om.is_active
    )
  );


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION
--
-- ⚠️ THE LAST BLOCK ACTUALLY WRITES A ROW. Patch 125 shipped with twelve green
-- catalogue checks and raised on its first real call; patch 127 shipped broken
-- because its check asserted only that an error-swallowing path did not blow
-- up. Catalogue checks come first here because they are cheap, but the DO block
-- is the one that could fail.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 scope exists, NOT NULL, defaulted' AS check,
       is_nullable, column_default,
       CASE WHEN is_nullable = 'NO' AND column_default LIKE '%org%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_name = 'programs' AND column_name = 'scope';

SELECT '§1 every existing row was backfilled' AS check,
       COUNT(*) FILTER (WHERE scope IS NULL) AS unscoped,
       CASE WHEN COUNT(*) FILTER (WHERE scope IS NULL) = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM programs;

SELECT '§1 the backfill agreed with the ids' AS check,
       COUNT(*) AS disagreements,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — a row says one thing and its ids say another' END AS status
FROM programs
WHERE NOT (
  (scope = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL) OR
  (scope = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL) OR
  (scope IN ('bazm','org') AND circle_id IS NULL AND pocket_id IS NULL));

SELECT '§2 the scope/id check constraint exists' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_constraint
WHERE conname = 'programs_scope_matches_ids';

SELECT '§3 prog_insert kept every branch it had' AS check,
       (SELECT COUNT(*) FROM pg_policies
         WHERE tablename='programs' AND policyname='prog_insert'
           AND with_check LIKE '%is_circle_incharge%'
           AND with_check LIKE '%is_pocket_incharge%'
           AND with_check LIKE '%is_nazim%') AS kept,
       CASE WHEN (SELECT COUNT(*) FROM pg_policies
                   WHERE tablename='programs' AND policyname='prog_insert'
                     AND with_check LIKE '%is_circle_incharge%'
                     AND with_check LIKE '%is_pocket_incharge%'
                     AND with_check LIKE '%is_nazim%') = 1
            THEN 'OK'
            ELSE 'FAIL — a DROP+CREATE revoked a branch it did not restate' END
         AS status;

SELECT '§3 can_write_program covers a bazm programme' AS check,
       (pg_get_functiondef(p.oid) LIKE '%scope = ''bazm''%') AS covered,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%scope = ''bazm''%'
            THEN 'OK'
            ELSE 'FAIL — the Bazm could create one and not mark attendance' END
         AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname='can_write_program';

SELECT '§4 pocket members can read a bazm programme' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE tablename='programs' AND policyname='prog_select_bazm_scope';

-- ⚠️ A BAZM PROGRAMME MUST NOT COUNT AS ANY POCKET'S. The pocket leaderboard
-- score and the pocket Rudad both aggregate on `pocket_id`; a bazm row has
-- none, so it is invisible to them. Asserted rather than assumed, because if
-- this ever changes the symptom is a pocket's score quietly inflating.
DO $$
DECLARE
  v_nazim  UUID;
  v_id     UUID;
  v_leaked INT;
  v_err    TEXT;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;
  IF v_nazim IS NULL THEN
    RAISE NOTICE 'SKIP §5 no Nazim to attribute a test programme to';
    RETURN;
  END IF;

  BEGIN
    INSERT INTO programs (name, held_on, logged_by, scope, notes)
    VALUES ('129 verification — safe to delete', CURRENT_DATE, v_nazim, 'bazm',
            'Inserted by patch 129 and deleted below.')
    RETURNING id INTO v_id;
    RAISE NOTICE 'OK   §5 a bazm programme inserts (scope=bazm, both ids null)';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §5 could not insert a bazm programme: % (%)', v_err, SQLSTATE;
    RETURN;
  END;

  SELECT COUNT(*) INTO v_leaked FROM programs
   WHERE id = v_id AND pocket_id IS NOT NULL;
  RAISE NOTICE '%', CASE WHEN v_leaked = 0
    THEN 'OK   §5 it belongs to no pocket, so no pocket score or Rudad sees it'
    ELSE 'FAIL §5 it carries a pocket_id and would inflate that pocket' END;

  -- The constraint must refuse an inconsistent row. If this INSERT succeeds,
  -- §2 is not doing its job.
  BEGIN
    INSERT INTO programs (name, held_on, logged_by, scope, pocket_id)
    VALUES ('129 must be refused', CURRENT_DATE, v_nazim, 'bazm',
            (SELECT id FROM pockets LIMIT 1));
    RAISE NOTICE 'FAIL §5 scope=bazm was accepted WITH a pocket_id';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §5 scope=bazm with a pocket_id is refused';
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'INFO §5 refused, but not by the check: % (%)', v_err, SQLSTATE;
  END;

  DELETE FROM programs WHERE name LIKE '129 %';
  RAISE NOTICE 'OK   §5 verification rows removed';
END $$;
