-- 153 — STAGE 1a: the halqa exists, and everybody belongs to one.
--
-- Run AFTER 152. IDEMPOTENT. See HALQA.md for the agreed design.
--
-- ── WHAT THIS PATCH DOES, AND WHAT IT DELIBERATELY DOES NOT ─────────────────
--
-- Adds the tenant and puts every existing person in it. It changes NO policy
-- and seals NOTHING yet — after this runs the app behaves exactly as it did
-- before, because `is_nazim()` is untouched and nothing reads `halqa_id`.
--
-- That is on purpose. Sealing is 42 tables and 79 policies, and doing it in
-- one patch with the schema change means a mistake in either is
-- indistinguishable from a mistake in the other. This is the half that can be
-- proven on its own: one halqa, everyone in it, and every existing test still
-- green.
--
-- ── WHY A COLUMN AND NOT A JOIN ─────────────────────────────────────────────
--
-- Every scoped row could reach its halqa by walking circle → halqa or
-- pocket → circle → halqa. Denormalising instead means each of the 79 policies
-- gains `halqa_id = my_halqa_id()` rather than a subquery, which matters when
-- the predicate runs per row on every read of every table in the app.
--
-- The cost is that the column has to be kept true on write. Later patches set
-- it by DEFAULT from `my_halqa_id()`, so a client that has never heard of
-- halqas still writes the right one.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · The tenant
-- ═══════════════════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS halqas (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Named and pictured by its own Nazim, exactly as a circle is (patch 126).
  -- ⚠️ The name is PUBLIC: registration asks a stranger to pick his halqa
  -- before he picks a circle, so every halqa's name is visible to anyone who
  -- opens the app. That is the accepted cost of leaving registration open.
  name        TEXT NOT NULL,
  avatar_url  TEXT,

  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Two halqas may not share a name; the picker would be unusable.
  CONSTRAINT halqas_name_unique UNIQUE (name)
);

COMMENT ON TABLE halqas IS
  'The tenant. One Nazim runs one halqa; an Ilaqa contains several. See HALQA.md.';

-- ⚠️ PAPOSH IS NOT A PLACEHOLDER. It is the organisation this app was built
-- for and has been running as, confirmed by the sitting Nazim''s own address,
-- nazimpaposh@gmail.com. Everything that exists today belongs to it.
INSERT INTO halqas (name)
SELECT 'Paposh'
 WHERE NOT EXISTS (SELECT 1 FROM halqas);

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · Everybody belongs to one
-- ═══════════════════════════════════════════════════════════════════════════
--
-- ⚠️ NULLABLE, AND IT HAS TO BE. An UNASSIGNED NAZIM holds the rank and no
-- halqa — that is the whole point of the rank/seat split — and so does a
-- brand-new registration before it picks one. NOT NULL here would make both
-- states unrepresentable.
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS halqa_id UUID REFERENCES halqas(id);

COMMENT ON COLUMN profiles.halqa_id IS
  'The halqa this person belongs to. NULL means unassigned — an ex-Nazim '
  'between seats, or a registration that has not picked one yet.';

CREATE INDEX IF NOT EXISTS profiles_halqa_idx ON profiles(halqa_id);

-- Backfill: every existing person is in Paposh. There is only one halqa, so
-- there is no judgement to make here and no row that could go elsewhere.
UPDATE profiles
   SET halqa_id = (SELECT id FROM halqas ORDER BY created_at LIMIT 1)
 WHERE halqa_id IS NULL;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · The two primitives every policy will be rewritten against
-- ═══════════════════════════════════════════════════════════════════════════

-- The caller's halqa, or NULL when they hold no seat.
CREATE OR REPLACE FUNCTION public.my_halqa_id()
RETURNS uuid
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT halqa_id FROM profiles WHERE id = auth.uid();
$fn$;

-- ⚠️ THE REPLACEMENT FOR `is_nazim()`, AND THE DIFFERENCE IS THE WHOLE POINT.
--
-- `is_nazim()` asks "do I hold the rank" and is true for EVERY Nazim in the
-- region. Used as a policy bypass — which is what all 79 of them do — it hands
-- Nazim A the contents of halqa B the instant a second one exists.
--
-- This asks "do I run THIS halqa", which is the question those policies were
-- always trying to ask and could not, because there was only ever one answer.
--
-- ⚠️ FALSE FOR AN UNASSIGNED NAZIM, deliberately. He holds the rank and no
-- seat, so there is no halqa he runs and nothing he should see. The waiting
-- screen is what he gets instead.
CREATE OR REPLACE FUNCTION public.is_nazim_of(p_halqa uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT p_halqa IS NOT NULL
     AND EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid()
                    AND role = 'nazim'
                    AND is_active
                    AND halqa_id = p_halqa);
$fn$;

REVOKE ALL ON FUNCTION public.my_halqa_id()      FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.is_nazim_of(uuid)  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_halqa_id()     TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_nazim_of(uuid) TO authenticated;

-- The table itself: readable by anyone signed in (the picker needs the names),
-- writable by nobody yet — founding a halqa is stage 2 and goes through a
-- definer function, not a client INSERT.
ALTER TABLE halqas ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "halqas_select" ON halqas;
CREATE POLICY "halqas_select" ON halqas FOR SELECT
  USING (auth.uid() IS NOT NULL);

REVOKE ALL ON halqas FROM anon;
GRANT SELECT ON halqas TO authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 · Proof
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_halqa   UUID;
  v_orphans INT;
  v_nazim   UUID;
  v_member  UUID;
BEGIN
  SELECT id INTO v_halqa FROM halqas ORDER BY created_at LIMIT 1;

  IF (SELECT count(*) FROM halqas) = 1 THEN
    RAISE NOTICE 'OK   §1 exactly one halqa exists (%)',
      (SELECT name FROM halqas LIMIT 1);
  ELSE
    RAISE NOTICE 'FAIL §1 % halqas — stage 1 assumes one', (SELECT count(*) FROM halqas);
  END IF;

  -- (a) Nobody is left behind. An orphan here is a person who would see
  --     nothing at all the moment sealing lands.
  SELECT COUNT(*) INTO v_orphans FROM profiles WHERE halqa_id IS NULL;
  IF v_orphans = 0 THEN
    RAISE NOTICE 'OK   §2 all % profiles are in Paposh',
      (SELECT count(*) FROM profiles);
  ELSE
    RAISE NOTICE 'FAIL §2 % profiles have no halqa', v_orphans;
  END IF;

  -- (b) `is_nazim_of` agrees with `is_nazim` for the sitting Nazim, and
  --     refuses everybody else. Tested as the real accounts rather than
  --     asserted: this predicate is about to carry 79 policies.
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim'  AND is_active LIMIT 1;
  SELECT id INTO v_member FROM profiles WHERE role <> 'nazim' AND is_active LIMIT 1;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  IF is_nazim_of(v_halqa) AND my_halqa_id() = v_halqa THEN
    RAISE NOTICE 'OK   §3 the sitting Nazim runs Paposh';
  ELSE
    RAISE NOTICE 'FAIL §3 the Nazim does not read as running his own halqa';
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);
  IF NOT is_nazim_of(v_halqa) AND my_halqa_id() = v_halqa THEN
    RAISE NOTICE 'OK   §3 a member is in Paposh and does not run it';
  ELSE
    RAISE NOTICE 'FAIL §3 a member reads as running the halqa';
  END IF;

  -- (c) ⚠️ THE ONE THAT MATTERS MOST: a made-up halqa id must be refused even
  --     to the Nazim. If this passes for him, `is_nazim_of` is behaving like
  --     `is_nazim` and the seal would be worthless.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  IF NOT is_nazim_of(gen_random_uuid()) AND NOT is_nazim_of(NULL) THEN
    RAISE NOTICE 'OK   §3 the Nazim does NOT run a halqa that is not his';
  ELSE
    RAISE NOTICE 'FAIL §3 is_nazim_of() is answering like is_nazim()';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
END;
$verify$;

COMMIT;
