-- 152 — Who is the Nazim, answerable by anyone signed in.
--
-- Run AFTER 151. IDEMPOTENT.
--
-- ── WHY THIS FUNCTION HAS TO EXIST ──────────────────────────────────────────
--
-- The Nazim's insignia is an OFFICE mark: exactly one person wears it, it
-- passes with the role, and it should appear wherever that person's face does.
-- Deciding whether to draw it means answering one question — "is this person
-- the Nazim" — at every avatar in the app.
--
-- ⚠️ AND NOBODY BUT THE NAZIM CAN ANSWER IT TODAY. `profiles` RLS scopes reads
-- to your own circle plus yourself, and the Nazim belongs to no circle, so:
--
--     GET /profiles?role=eq.nazim   as the Nazim   → 1 row
--                                   as anyone else → []
--
-- Every other role sees an empty list — not an error, just nothing — so a
-- client-side check would silently decide "no Nazim here" for six roles out of
-- seven and the mark would appear only on his own screens. That is the failure
-- this project keeps finding: a check that returns a confident wrong answer.
--
-- ── WHY THIS LEAKS NOTHING ──────────────────────────────────────────────────
--
-- It returns ONE id and nothing else. The Nazim's identity is already visible
-- to the organisation: he posts on the org wall under his own name, he appears
-- on the members leaderboard, and `nazim_summary` is his by definition. This
-- publishes no fact that is not already on a screen — it just makes the fact
-- answerable without handing out read access to his profile row.
--
-- ⚠️ `auth.uid() IS NOT NULL`, THE SAME LEAD 151 HAD TO ADD TO THE NUDGES.
-- A definer function is a hole in RLS by design, so it states who may ask.

CREATE OR REPLACE FUNCTION public.nazim_id()
RETURNS uuid
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
  SELECT id FROM profiles
   WHERE auth.uid() IS NOT NULL
     AND role = 'nazim'
     AND is_active
   -- ⚠️ ORDERED AND LIMITED, THOUGH THERE SHOULD ONLY EVER BE ONE. The schema
   -- does not constrain the count — `assign_role` cannot even grant 'nazim',
   -- so the office is set by hand — and a bare SELECT INTO a scalar context
   -- would raise if a second one ever appeared. An insignia is not worth a
   -- 500 on every screen that draws an avatar; the oldest holder wins and the
   -- duplicate is a data problem to fix, not a crash.
   ORDER BY created_at
   LIMIT 1;
$fn$;

REVOKE ALL ON FUNCTION public.nazim_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.nazim_id() TO authenticated;

COMMENT ON FUNCTION public.nazim_id() IS
  'The sitting Nazim''s profile id, for the office insignia. Readable by any '
  'signed-in member; `profiles` RLS hides the row itself from everyone but him.';

-- ── Proof ───────────────────────────────────────────────────────────────────
DO $verify$
DECLARE
  v_expected UUID;
  v_anon     BOOLEAN;
BEGIN
  SELECT id INTO v_expected FROM profiles
   WHERE role = 'nazim' AND is_active ORDER BY created_at LIMIT 1;

  -- (a) It answers, and answers correctly, for a signed-in NON-Nazim. This is
  --     the whole point: the direct query returns [] for this person.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', (SELECT id FROM profiles
                               WHERE role <> 'nazim' AND is_active
                               ORDER BY created_at LIMIT 1))::text, true);

  IF nazim_id() IS NOT DISTINCT FROM v_expected AND v_expected IS NOT NULL THEN
    RAISE NOTICE 'OK   a signed-in member gets the Nazim id the direct query hides';
  ELSE
    RAISE NOTICE 'FAIL got % expected %', nazim_id(), v_expected;
  END IF;

  -- (b) And says nothing to a caller with no session at all.
  PERFORM set_config('request.jwt.claims', NULL, true);
  v_anon := nazim_id() IS NULL;
  IF v_anon THEN
    RAISE NOTICE 'OK   an unauthenticated caller gets NULL';
  ELSE
    RAISE NOTICE 'FAIL it answers a caller with no session';
  END IF;

  -- (c) anon holds no EXECUTE either, so (b) is belt and braces.
  IF NOT has_function_privilege('anon', 'public.nazim_id()', 'EXECUTE') THEN
    RAISE NOTICE 'OK   anon cannot execute it';
  ELSE
    RAISE NOTICE 'FAIL anon still holds EXECUTE';
  END IF;
END;
$verify$;
