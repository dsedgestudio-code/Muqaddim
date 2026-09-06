-- ═══════════════════════════════════════════════════════════════════════════
-- 130 · THE BAZM IS AN ENTITY
--
-- Run AFTER 129. IDEMPOTENT. Creates `bazms`, adds `bazm_id` to `profiles` and
-- `pockets`, replaces the one-Bazm-In-Charge index, and moves every existing
-- pocket under a first Bazm. No column dropped, no row deleted, no earlier
-- patch edited.
--
-- ── WHAT WAS WRONG, AND IT WAS THE MODEL, NOT A BUG ────────────────────────
-- The Bazm was implemented as a ROLE and nothing else: `profiles
-- .is_bazm_incharge`, plus `uniq_one_bazm_incharge` — a partial unique index
-- on `(true)` — which allowed exactly ONE Bazm In-Charge in the organisation.
-- There was no `bazms` table and no `bazm_id` anywhere in the schema.
--
-- That is not what a Bazm is. A Bazm is an ENTITY, and there are several. The
-- owner's framing is the one to keep: **a Bazm is a mini Nazim.** Where the
-- Nazim presides over circles, a Bazm presides over pockets — and both sit
-- directly under the Nazim as parallel branches:
--
--     Nazim
--     ├── Circles ──── members
--     └── Bazms   ──── Pockets ──── pocket members
--
-- ── ⚠️ `pockets.circle_id` IS NOT REPLACED, AND MUST NOT BE ────────────────
-- A pocket now has TWO parents and they mean different things:
--   `circle_id`  WHERE it is. Geography. Grants no authority — the `Circle`
--                model has said so in prose since it was written: "Pockets are
--                grouped under a circle geographically only — that relation
--                grants the Circle In-Charge no authority over them."
--   `bazm_id`    WHO RUNS IT. Authority. This is the new one.
-- Dropping `circle_id` would destroy the geography and break every screen that
-- groups pockets by area, to express something it never expressed.
--
-- ── A BAZM HAS NO MEMBERS OF ITS OWN ───────────────────────────────────────
-- Only pockets beneath it. So there is deliberately no `org_members.bazm_id`
-- and no membership table here: a Bazm's people ARE its pockets' people, and
-- adding a second way to belong would create two answers to one question.
--
-- ── WHAT THIS PATCH DOES NOT DO ────────────────────────────────────────────
-- It does NOT narrow anybody's access. Today a Bazm In-Charge sees every
-- pocket in the organisation, and after this patch they still do. Narrowing to
-- `bazm_id = my_bazm_id()` is patch 131, on its own, so it can be reverted
-- alone if it locks somebody out of something they needed.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE TABLE
--
-- Shaped like `circles` on purpose. A Bazm is that tier's counterpart, and a
-- reader who knows one should not have to learn a second vocabulary.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS bazms (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT NOT NULL UNIQUE,
  description TEXT,
  -- Soft delete, like circles and pockets. A retired Bazm keeps its pockets
  -- and their whole history; it stops appearing in lists and pickers. There is
  -- no hard delete in this app.
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  -- Its own picture, same rule as circles and pockets (patch 126): NULL means
  -- render the Bazm's monogram, never its In-Charge's face.
  avatar_url  TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE bazms IS
  'A Bazm: the tier between the Nazim and the pockets. Presides over pockets '
  'the way the Nazim presides over circles. Has no members of its own — its '
  'people are its pocketsّ people. See patch 130.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE LINKS
-- ═══════════════════════════════════════════════════════════════════════════

-- Which Bazm an In-Charge runs. Null for everyone else, exactly as
-- `circle_id` is null for a Nazim.
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS bazm_id UUID REFERENCES bazms(id);

-- Who runs this pocket. Nullable: a pocket that has not been placed under a
-- Bazm yet is a real state, and NOT NULL would make this patch unrunnable on a
-- database that already has pockets.
ALTER TABLE pockets ADD COLUMN IF NOT EXISTS bazm_id UUID REFERENCES bazms(id);

CREATE INDEX IF NOT EXISTS idx_pockets_bazm ON pockets(bazm_id);

COMMENT ON COLUMN pockets.bazm_id IS
  'WHO RUNS IT. Distinct from circle_id, which is WHERE IT IS — geography, '
  'granting no authority. See patch 130''s header.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 ONE IN-CHARGE PER BAZM, NOT ONE PER ORGANISATION
--
-- ⚠️ `uniq_one_bazm_incharge` IS A PARTIAL UNIQUE INDEX ON THE CONSTANT
-- `(true)`. That is a clever way to say "at most one row in the whole table
-- may have this flag", and it was right when a Bazm was a role. With several
-- Bazms it is the single thing standing between the schema and the org chart:
-- it makes a second Bazm In-Charge impossible to create.
--
-- Replaced, not merely dropped, so the guarantee moves rather than disappears:
-- one In-Charge per Bazm.
-- ═══════════════════════════════════════════════════════════════════════════

DROP INDEX IF EXISTS uniq_one_bazm_incharge;

CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_incharge_per_bazm
  ON profiles (bazm_id) WHERE is_bazm_incharge;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4 THE SCOPE HELPER
--
-- The counterpart of `my_circle_id()` and `my_pocket_id()`. Patch 131's
-- narrowing is written entirely in terms of this.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION my_bazm_id()
RETURNS UUID AS $$
  SELECT bazm_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public, pg_temp;

REVOKE ALL ON FUNCTION my_bazm_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION my_bazm_id() TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 RLS
--
-- Read is open to any signed-in person — the same rule `circles_select_all`
-- uses. A Bazm's NAME is not a secret; what it presides over is governed by
-- the policies on those tables.
--
-- Write is the Nazim's alone, EXCEPT the picture, which belongs to the Bazm's
-- own In-Charge through a definer function (§6) — the identical division
-- patch 126 settled for circles and pockets.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE bazms ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "bazms_select_all"   ON bazms;
DROP POLICY IF EXISTS "bazms_insert_nazim" ON bazms;
DROP POLICY IF EXISTS "bazms_update_nazim" ON bazms;
DROP POLICY IF EXISTS "bazms_delete_nazim" ON bazms;

CREATE POLICY "bazms_select_all"   ON bazms FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "bazms_insert_nazim" ON bazms FOR INSERT WITH CHECK (is_nazim());
CREATE POLICY "bazms_update_nazim" ON bazms FOR UPDATE USING (is_nazim());
CREATE POLICY "bazms_delete_nazim" ON bazms FOR DELETE USING (is_nazim());

-- Postgres hands `anon` and `authenticated` the full ACL on a new table, and
-- TRUNCATE is NOT filtered by RLS — the hole patches 118 and 127 both had to
-- close. Revoke everything, grant back only what the policies above are for.
REVOKE ALL ON bazms FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON bazms TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §6 THE BAZM'S OWN PICTURE
--
-- Same shape as `set_circle_avatar` (126 §2): role AND scope, because
-- `is_bazm_incharge()` answers "are you A Bazm In-Charge", not "are you THIS
-- Bazm's". With one Bazm that distinction is academic; with three it is the
-- difference between branding your own and branding somebody else's.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS set_bazm_avatar(UUID, TEXT);
CREATE FUNCTION set_bazm_avatar(p_bazm UUID, p_url TEXT)
RETURNS VOID AS $$
BEGIN
  IF NOT (is_bazm_incharge() AND my_bazm_id() = p_bazm) THEN
    RAISE EXCEPTION 'set_bazm_avatar: only a Bazm''s own In-Charge may set its picture'
      USING ERRCODE = '42501';
  END IF;

  UPDATE bazms SET avatar_url = p_url, updated_at = NOW()
   WHERE id = p_bazm AND is_active;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'set_bazm_avatar: bazm % is not an active bazm', p_bazm
      USING ERRCODE = 'P0002';
  END IF;
END;
$$ LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION set_bazm_avatar(UUID, TEXT) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION set_bazm_avatar(UUID, TEXT) TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §7 THE MIGRATION
--
-- There is exactly one Bazm In-Charge today and every pocket was theirs. So
-- the honest migration is to make that arrangement explicit rather than to
-- start empty: create one Bazm, attach that In-Charge, and move every pocket
-- under it.
--
-- ⚠️ THE ALTERNATIVE WOULD HAVE LOCKED SOMEBODY OUT. Patch 131 narrows a Bazm
-- In-Charge to `bazm_id = my_bazm_id()`. If pockets were left unassigned, that
-- narrowing would take effect against a Bazm with no pockets, and the
-- In-Charge would open the app to nothing — no pockets, no programmes, no
-- expenses to review, and no error explaining why. Assigning them here is what
-- makes 131 safe to apply.
--
-- Guarded so re-running changes nothing: the Bazm is created only if no Bazm
-- exists, and pockets move only if they have no Bazm yet.
-- ═══════════════════════════════════════════════════════════════════════════

DO $migrate$
DECLARE
  v_bazm    UUID;
  v_ic      UUID;
  v_pockets INT;
BEGIN
  SELECT id INTO v_bazm FROM bazms ORDER BY created_at LIMIT 1;

  IF v_bazm IS NULL THEN
    INSERT INTO bazms (name, description)
    VALUES ('Bazm', 'Created by patch 130 from the organisation''s existing '
                    'single Bazm arrangement. Rename it, and add more.')
    RETURNING id INTO v_bazm;
    RAISE NOTICE 'OK   §7 created the first Bazm';
  ELSE
    RAISE NOTICE 'INFO §7 a Bazm already exists — created none';
  END IF;

  -- Attach the sitting In-Charge, if there is one and they have no Bazm yet.
  SELECT id INTO v_ic FROM profiles
   WHERE is_bazm_incharge AND bazm_id IS NULL LIMIT 1;
  IF v_ic IS NOT NULL THEN
    UPDATE profiles SET bazm_id = v_bazm WHERE id = v_ic;
    RAISE NOTICE 'OK   §7 attached the sitting Bazm In-Charge to it';
  ELSE
    RAISE NOTICE 'INFO §7 no unattached Bazm In-Charge to place';
  END IF;

  UPDATE pockets SET bazm_id = v_bazm WHERE bazm_id IS NULL;
  GET DIAGNOSTICS v_pockets = ROW_COUNT;
  RAISE NOTICE 'OK   §7 placed % pocket(s) under it', v_pockets;
END
$migrate$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §8 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 bazms exists with RLS on' AS check,
       (SELECT relrowsecurity FROM pg_class WHERE relname='bazms') AS rls,
       CASE WHEN (SELECT relrowsecurity FROM pg_class WHERE relname='bazms')
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§1 bazms has policies (RLS on + none = deny-all)' AS check,
       COUNT(*) AS policies,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies WHERE tablename = 'bazms';

SELECT '§1 anon holds nothing on bazms' AS check,
       COUNT(*) AS grants,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — TRUNCATE is not filtered by RLS' END AS status
FROM information_schema.role_table_grants
WHERE table_name = 'bazms' AND grantee = 'anon';

SELECT '§2 both bazm_id columns exist' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE column_name = 'bazm_id' AND table_name IN ('profiles', 'pockets');

SELECT '§2 pockets kept circle_id (geography survives)' AS check,
       is_nullable,
       CASE WHEN is_nullable = 'NO' THEN 'OK — untouched' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_name = 'pockets' AND column_name = 'circle_id';

SELECT '§3 the one-Bazm-per-ORG index is gone' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — a second Bazm In-Charge is still impossible' END AS status
FROM pg_indexes WHERE indexname = 'uniq_one_bazm_incharge';

SELECT '§3 one In-Charge PER BAZM replaced it' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_indexes WHERE indexname = 'uniq_one_incharge_per_bazm';

SELECT '§6 set_bazm_avatar checks SCOPE, not only role' AS check,
       (pg_get_functiondef(p.oid) LIKE '%my_bazm_id()%') AS scoped,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%my_bazm_id()%'
            THEN 'OK' ELSE 'FAIL — any Bazm IC could brand any Bazm' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname='public' AND p.proname='set_bazm_avatar';

SELECT '§7 every pocket now has a Bazm' AS check,
       COUNT(*) FILTER (WHERE bazm_id IS NULL) AS orphaned,
       CASE WHEN COUNT(*) FILTER (WHERE bazm_id IS NULL) = 0 THEN 'OK'
            ELSE 'FAIL — 131 would lock the In-Charge out of these' END AS status
FROM pockets;

SELECT '§7 the Bazm In-Charge is attached to one' AS check,
       COUNT(*) FILTER (WHERE bazm_id IS NULL) AS unattached,
       CASE WHEN COUNT(*) = 0 THEN 'INFO — no Bazm In-Charge exists yet'
            WHEN COUNT(*) FILTER (WHERE bazm_id IS NULL) = 0 THEN 'OK'
            ELSE 'FAIL — they would see nothing after 131' END AS status
FROM profiles WHERE is_bazm_incharge;

-- ⚠️ THE CHECK THAT CALLS SOMETHING. Every check above reads the catalogue,
-- and this project has now shipped two patches whose catalogue checks were all
-- green while the code raised on its first real call (125) or had its failure
-- swallowed by its own error guard (127).
DO $verify$
DECLARE
  v_bazm UUID;
  v_err  TEXT;
BEGIN
  SELECT id INTO v_bazm FROM bazms LIMIT 1;
  IF v_bazm IS NULL THEN
    RAISE NOTICE 'SKIP §8 no Bazm to exercise the setter against';
    RETURN;
  END IF;

  -- Runs as the patch's own role, which is not any Bazm's In-Charge, so the
  -- guard must refuse it. A permissive setter would silently succeed.
  BEGIN
    PERFORM set_bazm_avatar(v_bazm, 'https://example.invalid/x.jpg');
    RAISE NOTICE 'FAIL §8 set_bazm_avatar accepted a non-In-Charge caller';
  EXCEPTION
    WHEN insufficient_privilege THEN
      RAISE NOTICE 'OK   §8 set_bazm_avatar refuses a non-In-Charge (42501)';
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
      RAISE NOTICE 'FAIL §8 wrong error from set_bazm_avatar: % (%)', v_err, SQLSTATE;
  END;

  -- A second Bazm must now be creatable — the whole point of §3.
  BEGIN
    INSERT INTO bazms (name) VALUES ('130 verification — safe to delete');
    RAISE NOTICE 'OK   §8 a second Bazm can be created';
    DELETE FROM bazms WHERE name = '130 verification — safe to delete';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §8 could not create a second Bazm: % (%)', v_err, SQLSTATE;
  END;
END
$verify$;
