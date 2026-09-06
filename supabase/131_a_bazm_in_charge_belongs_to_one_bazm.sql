-- ═══════════════════════════════════════════════════════════════════════════
-- 131 · A BAZM IN-CHARGE BELONGS TO ONE BAZM
--
-- Run AFTER 130. IDEMPOTENT. Fixes `assign_role`, adds the two scope helpers
-- every narrowed policy will use, and scopes `can_write_program`. No column
-- dropped, no row deleted, no earlier patch edited.
--
-- ── ⚠️ THE LIVE BUG THIS FIXES ─────────────────────────────────────────────
-- `assign_role` contains this, and it is not a subtlety:
--
--     UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
--      WHERE is_bazm_incharge AND id <> p_profile_id;
--
-- It DEMOTES EVERY OTHER BAZM IN-CHARGE. That was correct when the schema
-- allowed exactly one in the organisation — `uniq_one_bazm_incharge` enforced
-- it, so "the other one" always meant "the outgoing one", and this was a
-- handover. Patch 130 replaced that index with one In-Charge per Bazm, and the
-- moment a SECOND Bazm gets an In-Charge, this line strips the FIRST.
--
-- The circle equivalent already knows better: it demotes only the outgoing
-- In-Charge OF THAT CIRCLE. The Bazm branch is brought in line.
--
-- ── AND THE ONE THAT WOULD HAVE LOOKED LIKE A BROKEN PATCH ─────────────────
-- `assign_role(p_profile_id, p_new_role, p_circle_id, p_pocket_id)` has no
-- bazm parameter. It REQUIRES a circle for `circle_incharge` and a pocket for
-- `pocket_incharge`, and requires nothing for `bazm_incharge` — because until
-- 130 there was nothing to require. So a newly appointed Bazm In-Charge gets
-- `bazm_id = NULL`, and once 132 narrows every policy to
-- `bazm_id = my_bazm_id()`, they open the app to nothing: no pockets, no
-- programmes, no expenses, and no error saying why.
--
-- That is why this patch comes BEFORE the narrowing rather than with it.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE TWO SCOPE HELPERS
--
-- Every policy 132 narrows asks one of two questions: "is this pocket mine?"
-- or "is this person in one of my pockets?" Written once here so the answer
-- lives in one place — 24 inlined EXISTS clauses would be 24 places to get it
-- wrong, and 24 places to fix when the org chart next changes.
--
-- ⚠️ BOTH ARE STABLE, NOT VOLATILE. They are read-only and called once per row
-- in a policy; STABLE lets the planner cache the result within a statement,
-- which on a roster query is the difference between one lookup and hundreds.
--
-- ⚠️ BOTH RETURN FALSE FOR A NON-BAZM-IN-CHARGE, rather than raising. A policy
-- is a filter, not a gate: raising inside one turns "you cannot see this row"
-- into "the whole query failed", which is a worse experience and a worse bug
-- report.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION bazm_owns_pocket(p_pocket UUID)
RETURNS BOOLEAN AS $$
  SELECT is_bazm_incharge()
     AND p_pocket IS NOT NULL
     AND EXISTS (
           SELECT 1 FROM pockets
            WHERE id = p_pocket
              AND bazm_id IS NOT NULL
              AND bazm_id = my_bazm_id());
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

COMMENT ON FUNCTION bazm_owns_pocket(UUID) IS
  'Is this pocket run by the calling Bazm In-Charge? False for everyone else. '
  'The `bazm_id IS NOT NULL` guard matters: without it, an In-Charge with no '
  'Bazm would match every pocket that also has none.';

CREATE OR REPLACE FUNCTION bazm_owns_member(p_member UUID)
RETURNS BOOLEAN AS $$
  SELECT is_bazm_incharge()
     AND p_member IS NOT NULL
     AND EXISTS (
           SELECT 1
             FROM org_members om
             JOIN pockets p ON p.id = om.pocket_id
            WHERE om.id = p_member
              AND om.member_type = 'pocket'
              AND p.bazm_id IS NOT NULL
              AND p.bazm_id = my_bazm_id());
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

COMMENT ON FUNCTION bazm_owns_member(UUID) IS
  'Is this org_member in one of the calling Bazm In-Charge''s pockets? Joins '
  'through the pocket because a member has no bazm_id of its own — a Bazm has '
  'no direct members, only pockets (patch 130).';

REVOKE ALL ON FUNCTION bazm_owns_pocket(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION bazm_owns_pocket(UUID) TO authenticated;
REVOKE ALL ON FUNCTION bazm_owns_member(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION bazm_owns_member(UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 `assign_role` LEARNS ABOUT BAZMS
--
-- ⚠️ THE WHOLE FUNCTION IS RESTATED. `CREATE OR REPLACE` replaces the entire
-- body, so anything omitted is deleted — the same rule that makes a DROP+CREATE
-- policy dangerous. Every existing branch below is carried over from the live
-- definition; the additions are the `p_bazm_id` parameter, its validation, the
-- requirement for `bazm_incharge`, the scoped demotion, and writing `bazm_id`.
--
-- ⚠️ THE OLD 4-ARGUMENT SIGNATURE IS DROPPED, NOT LEFT BESIDE THE NEW ONE.
-- Postgres would happily keep both as overloads, and a caller passing four
-- arguments would silently get the old, broken behaviour forever. One
-- signature means the app must be updated, which is the point.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS assign_role(UUID, TEXT, UUID, UUID);

CREATE OR REPLACE FUNCTION assign_role(
  p_profile_id UUID,
  p_new_role   TEXT,
  p_circle_id  UUID DEFAULT NULL,
  p_pocket_id  UUID DEFAULT NULL,
  p_bazm_id    UUID DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
  v_grace TIMESTAMPTZ := NOW() + INTERVAL '7 days';
BEGIN
  IF NOT is_nazim() THEN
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
  -- 131: the same existence check the other two scopes have always had.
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
  -- 131: and now so does a Bazm In-Charge. Without this the appointment
  -- succeeds and the person sees nothing once 132 lands.
  IF p_new_role = 'bazm_incharge' AND p_bazm_id IS NULL THEN
    RAISE EXCEPTION 'bazm_incharge requires a bazm';
  END IF;

  -- ⚠️ SCOPED DEMOTION. This used to read
  --   `WHERE is_bazm_incharge AND id <> p_profile_id`
  -- which demoted every Bazm In-Charge in the organisation. With one Bazm that
  -- was a handover; with several it is a coup. Only the outgoing In-Charge OF
  -- THIS BAZM steps down, which is what the circle branch has always done.
  IF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge
       AND bazm_id = p_bazm_id
       AND id <> p_profile_id;
  END IF;

  IF p_new_role = 'circle_incharge' THEN
    UPDATE profiles SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE is_circle_incharge AND circle_id = p_circle_id AND id <> p_profile_id;
  END IF;

  IF p_new_role = 'pocket_incharge' THEN
    UPDATE profiles SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE is_pocket_incharge AND pocket_id = p_pocket_id AND id <> p_profile_id;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    department         = CASE WHEN p_new_role IN ('finance','library')
                              THEN p_new_role ELSE department END,
    circle_id          = COALESCE(p_circle_id, circle_id),
    pocket_id          = COALESCE(p_pocket_id, pocket_id),
    -- 131: the whole reason for the new parameter.
    bazm_id            = COALESCE(p_bazm_id, bazm_id)
  WHERE id = p_profile_id;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE ALL ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION assign_role(UUID, TEXT, UUID, UUID, UUID) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 `programs` GAINS ITS bazm_id
--
-- Patch 129 gave a programme a `scope`, which distinguishes a Bazm gathering
-- from the Nazim's org-wide one. With one Bazm that was enough. With several,
-- `scope = 'bazm'` no longer says WHICH — so §3 above has something to compare
-- against, and the CHECK makes an unattributed Bazm programme impossible.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE programs ADD COLUMN IF NOT EXISTS bazm_id UUID REFERENCES bazms(id);
CREATE INDEX IF NOT EXISTS idx_programs_bazm ON programs(bazm_id);

-- Any bazm-scoped programme created between 129 and now has no bazm; there is
-- exactly one candidate, so attribute it rather than leaving it orphaned.
UPDATE programs
   SET bazm_id = (SELECT id FROM bazms ORDER BY created_at LIMIT 1)
 WHERE scope = 'bazm' AND bazm_id IS NULL
   AND (SELECT COUNT(*) FROM bazms) = 1;

ALTER TABLE programs DROP CONSTRAINT IF EXISTS programs_bazm_needs_id;
ALTER TABLE programs ADD CONSTRAINT programs_bazm_needs_id CHECK (
  (scope <> 'bazm') OR (bazm_id IS NOT NULL)
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 `can_write_program` NARROWS
--
-- The first of the scope narrowings, done here rather than in 132 because it
-- is a FUNCTION and not a policy (and it needs §3's column to exist first): it gates UPDATE on a programme and every
-- attendance record against it, so leaving it wide while the policies narrow
-- would be an inconsistent middle state.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION can_write_program(p_program_id UUID)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM programs p
     WHERE p.id = p_program_id
       AND (is_nazim()
         -- Was `is_bazm_incharge() AND p.pocket_id IS NOT NULL` — any Bazm
         -- In-Charge on any pocket's programme.
         OR bazm_owns_pocket(p.pocket_id)
         -- Their own gathering (patch 129's scope), now scoped to their Bazm.
         OR (p.scope = 'bazm' AND is_bazm_incharge()
             AND p.bazm_id IS NOT DISTINCT FROM my_bazm_id())
         OR (is_pocket_incharge() AND p.pocket_id = my_pocket_id())
         OR (is_circle_incharge() AND p.circle_id = my_circle_id())));
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 both scope helpers exist and are STABLE definers' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname IN ('bazm_owns_pocket','bazm_owns_member')
  AND p.prosecdef AND p.provolatile = 's';

SELECT '§1 helpers guard against a NULL bazm_id' AS check,
       COUNT(*) AS guarded,
       CASE WHEN COUNT(*) = 2 THEN 'OK'
            ELSE 'FAIL — an In-Charge with no Bazm would match every '
                 'unassigned pocket' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname IN ('bazm_owns_pocket','bazm_owns_member')
  AND pg_get_functiondef(p.oid) LIKE '%IS NOT NULL%';

SELECT '§2 the 4-argument assign_role is gone' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — old callers would get the broken behaviour' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname='assign_role'
  AND pg_get_function_identity_arguments(p.oid) = 'uuid, text, uuid, uuid';

SELECT '§2 assign_role demotes only within one Bazm' AS check,
       (pg_get_functiondef(p.oid) LIKE '%bazm_id = p_bazm_id%') AS scoped,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%bazm_id = p_bazm_id%'
            THEN 'OK'
            ELSE 'FAIL — appointing one In-Charge would strip every other' END
         AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname='assign_role';

SELECT '§2 assign_role requires a bazm for bazm_incharge' AS check,
       (pg_get_functiondef(p.oid) LIKE '%bazm_incharge requires a bazm%') AS required,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%bazm_incharge requires a bazm%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname='assign_role';

SELECT '§3 can_write_program is scoped to one Bazm' AS check,
       (pg_get_functiondef(p.oid) LIKE '%bazm_owns_pocket%') AS scoped,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%bazm_owns_pocket%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname='can_write_program';

SELECT '§3 it kept every other role branch' AS check,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%is_circle_incharge%'
             AND pg_get_functiondef(p.oid) LIKE '%is_pocket_incharge%'
             AND pg_get_functiondef(p.oid) LIKE '%is_nazim%'
            THEN 'OK' ELSE 'FAIL — a replace dropped a branch' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname='can_write_program';

SELECT '§4 a bazm programme must name its Bazm' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_constraint WHERE conname = 'programs_bazm_needs_id';

-- ⚠️ THE CHECKS THAT CALL SOMETHING. Everything above reads the catalogue, and
-- this project has shipped two patches whose catalogue checks were green while
-- the code raised on its first real call.
DO $verify$
DECLARE
  v_bazm   UUID;
  v_pocket UUID;
  v_nazim  UUID;
  v_err    TEXT;
BEGIN
  SELECT id INTO v_bazm FROM bazms ORDER BY created_at LIMIT 1;
  SELECT id INTO v_pocket FROM pockets WHERE bazm_id = v_bazm LIMIT 1;
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;

  -- The helpers must RETURN, not raise, for a caller who is not a Bazm
  -- In-Charge. A policy that raises turns "you cannot see this row" into "the
  -- query failed".
  BEGIN
    IF bazm_owns_pocket(v_pocket) THEN
      RAISE NOTICE 'FAIL §5 bazm_owns_pocket said TRUE for a non-In-Charge';
    ELSE
      RAISE NOTICE 'OK   §5 bazm_owns_pocket returns FALSE for a non-In-Charge';
    END IF;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §5 bazm_owns_pocket RAISED instead of returning: %', v_err;
  END;

  BEGIN
    PERFORM bazm_owns_pocket(NULL);
    PERFORM bazm_owns_member(NULL);
    RAISE NOTICE 'OK   §5 both helpers survive a NULL argument';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §5 a helper raised on NULL: %', v_err;
  END;

  -- assign_role must now REFUSE a bazm_incharge with no bazm. If it accepts,
  -- 132 will lock that person out of everything.
  IF v_nazim IS NOT NULL THEN
    BEGIN
      PERFORM assign_role(v_nazim, 'bazm_incharge', NULL, NULL, NULL);
      RAISE NOTICE 'FAIL §5 assign_role accepted bazm_incharge with no bazm';
    EXCEPTION
      WHEN insufficient_privilege THEN
        RAISE NOTICE 'INFO §5 assign_role refused on authority (not a Nazim '
                     'session) — the bazm requirement is unproven here';
      WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
        IF v_err LIKE '%requires a bazm%' THEN
          RAISE NOTICE 'OK   §5 assign_role refuses bazm_incharge with no bazm';
        ELSE
          RAISE NOTICE 'INFO §5 refused for another reason first: %', v_err;
        END IF;
    END;
  END IF;

  -- A bazm programme with no bazm_id must be impossible.
  IF v_nazim IS NOT NULL THEN
    BEGIN
      INSERT INTO programs (name, held_on, logged_by, scope)
      VALUES ('131 must be refused', CURRENT_DATE, v_nazim, 'bazm');
      RAISE NOTICE 'FAIL §5 a bazm programme was accepted with no bazm_id';
      DELETE FROM programs WHERE name = '131 must be refused';
    EXCEPTION WHEN check_violation THEN
      RAISE NOTICE 'OK   §5 a bazm programme without a Bazm is refused';
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
      RAISE NOTICE 'INFO §5 refused, but not by the check: %', v_err;
    END;
  END IF;
END
$verify$;
