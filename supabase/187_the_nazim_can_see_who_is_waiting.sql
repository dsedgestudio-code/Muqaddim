-- 187 — THE NAZIM CAN SEE WHO IS WAITING, AND THAT BREAKS A REAL DEADLOCK.
--
-- ── THE DEADLOCK, WHICH IS THE OWNER'S OWN ─────────────────────────────────
--
-- Farooq asked it and the owner sharpened it: a brand-new halqa is created and
-- a Nazim is seated. It has no members and no In-Charges. Now:
--
--   · a member joins a circle only when a Circle In-Charge approves them, and
--   · a Circle In-Charge is appointed only from an existing member.
--
-- On an empty halqa that is a closed loop with no way in.
--
-- ── EXCEPT IN THE DATABASE, WHERE IT IS NOT ────────────────────────────────
--
-- Rehearsed end to end before writing a line of this: a new account can pick a
-- halqa with no In-Charge alive (`choose_halqa` asks only that the halqa
-- exists), the Nazim can see that unplaced profile (`profiles_select_nazim` is
-- `is_nazim_of(halqa_id)`, which does not care whether they are placed), he can
-- promote them with `set_member_rank`, and he can seat them with `assign_role`.
-- Four steps, all OK.
--
-- ⚠️ SO THE DEADLOCK IS IN THE APP, NOT THE SCHEMA. `roofkaList` — the only
-- list of people the Nazim has — is `profiles WHERE role = 'roofka'`. A person
-- who has just registered is `role = 'member'`, so he is in no list the Nazim
-- can open, and there is no button to promote somebody who is not on a screen.
-- Every permission needed already exists and none of them can be reached.
--
-- ── WHAT THIS ADDS, AND WHAT IT DELIBERATELY DOES NOT ──────────────────────
--
-- ⚠️ CLAUDE.md SAYS "THE NAZIM NEVER SEES JOIN REQUESTS", AND THAT RULE STILL
-- HOLDS. It is enforced here, not merely in the UI: `cjr_select_circle_ic` and
-- `cjr_select_own` are the only SELECT policies on `circle_join_requests`, so
-- the Nazim cannot read that table and this function does not give him a way
-- to. It is READ ONLY and returns no request id, so there is nothing here to
-- approve with and no approval path is opened. Accepting somebody into a
-- circle remains the In-Charge's, exactly as before.
--
-- What it returns is who is standing outside: the people in HIS halqa who are
-- in no circle and no pocket, the circle they asked for if they asked for one,
-- and how long they have been waiting. His actions from that screen are
-- "promote to Rufqa" and "make Circle In-Charge" — the two things only he can
-- do, and the two things that unstick an empty halqa.
--
-- Owner's design, 2026-09-12, and his instruction overrides the general rule
-- for this one read.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 WHO IS WAITING
--
-- ⚠️ DEFINER FOR ONE REASON: the circle NAME comes from a table the Nazim
-- cannot read. Everything else here he can already select. The function takes
-- no arguments and scopes itself to `my_halqa_id()`, so there is no id to pass
-- and no other halqa to reach — the rule patch 161 exists to enforce.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.waiting_members()
RETURNS TABLE (
  profile_id     UUID,
  full_name      TEXT,
  phone          TEXT,
  rank           TEXT,
  registered_at  TIMESTAMPTZ,
  asked_for      TEXT,
  asked_at       TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_halqa UUID;
BEGIN
  v_halqa := my_halqa_id();

  -- Only the Nazim. A Circle In-Charge has his own pending list and no
  -- business with the people who have not chosen his circle.
  IF v_halqa IS NULL OR NOT is_nazim_of(v_halqa) THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT
    p.id,
    COALESCE(p.full_name, 'Member'),
    p.phone,
    p.role,
    p.created_at,
    c.name,
    r.created_at
  FROM profiles p
  -- ⚠️ THE LATEST PENDING REQUEST, NOT ALL OF THEM. Somebody who asked for one
  -- circle, was refused and asked for another would otherwise appear twice on
  -- a screen whose whole job is to be a short list of people to act on.
  LEFT JOIN LATERAL (
    SELECT cjr.circle_id, cjr.created_at
      FROM circle_join_requests cjr
     WHERE cjr.requester_id = p.id
       AND cjr.status = 'pending'
     ORDER BY cjr.created_at DESC
     LIMIT 1
  ) r ON TRUE
  LEFT JOIN circles c ON c.id = r.circle_id
  WHERE p.halqa_id = v_halqa
    AND p.is_active
    AND p.circle_id IS NULL
    AND p.pocket_id IS NULL
    -- The Nazim is not waiting for himself, and neither is anybody who already
    -- holds an office without a scope — Finance and Library sit in no circle.
    AND p.role NOT IN ('nazim', 'nazim_ilaqa')
    AND p.department = 'general'
    AND NOT p.is_circle_incharge
    AND NOT p.is_bazm_incharge
    AND NOT p.is_pocket_incharge
  -- Longest wait first: the screen is a queue, and the person who has been
  -- standing there since March should not be below somebody who arrived today.
  ORDER BY COALESCE(r.created_at, p.created_at);
END;
$fn$;

REVOKE ALL ON FUNCTION public.waiting_members() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.waiting_members() TO authenticated;

COMMENT ON FUNCTION public.waiting_members() IS
  'People in the caller halqa who are in no circle and no pocket, with the '
  'circle they asked for if any. Nazim only, read only, returns no request id '
  'so it opens no approval path — accepting into a circle stays the In-Charge''s.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim UUID; v_cic UUID; v_halqa UUID; v_newbie UUID; v_circle UUID; n BIGINT;
BEGIN
  SELECT id, halqa_id INTO v_nazim, v_halqa FROM profiles
   WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_cic FROM profiles
   WHERE is_circle_incharge AND is_active LIMIT 1;

  -- Make somebody unplaced for the length of this block.
  SELECT id INTO v_newbie FROM profiles
   WHERE id <> v_nazim AND role <> 'nazim' LIMIT 1;
  PERFORM set_config('muqaddim.privileged_op','on',true);
  UPDATE profiles SET role='member', circle_id=NULL, pocket_id=NULL,
                      is_circle_incharge=FALSE, is_pocket_incharge=FALSE,
                      is_bazm_incharge=FALSE, department='general',
                      halqa_id=v_halqa
   WHERE id = v_newbie;
  PERFORM set_config('muqaddim.privileged_op','off',true);

  -- ── The Nazim sees him ──────────────────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  SELECT count(*) INTO n FROM waiting_members() w WHERE w.profile_id = v_newbie;
  RAISE NOTICE '%  §1 the Nazim can see an unplaced member: %',
    CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END, n;

  -- ⚠️ AND STILL CANNOT READ THE REQUESTS THEMSELVES. If this ever returns a
  -- row, the rule has been broken by something other than this function and
  -- the Nazim has an approval surface nobody designed.
  SELECT count(*) INTO n FROM circle_join_requests;
  RAISE NOTICE '%  §1 and still cannot read circle_join_requests: % row(s)',
    CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;

  RESET ROLE;

  -- ── A Circle In-Charge gets nothing ─────────────────────────────────────
  IF v_cic IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_cic, 'role','authenticated')::text, true);
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO n FROM waiting_members();
    RAISE NOTICE '%  §1 a Circle In-Charge gets an empty list: %',
      CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;
    RESET ROLE;
  END IF;

  -- ── And a seated In-Charge is not "waiting" ─────────────────────────────
  -- ⚠️ THE SITTING IN-CHARGE IS STOOD DOWN FIRST. `uniq_one_circle_incharge_
  -- per_circle` is a real constraint and the first draft of this block tripped
  -- it — which failed the rehearsal for a reason that had nothing to do with
  -- what it was asking.
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;
  PERFORM set_config('muqaddim.privileged_op','on',true);
  UPDATE profiles SET is_circle_incharge = FALSE
   WHERE is_circle_incharge AND circle_id = v_circle;
  UPDATE profiles SET is_circle_incharge = TRUE, circle_id = v_circle
   WHERE id = v_newbie;
  PERFORM set_config('muqaddim.privileged_op','off',true);

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO n FROM waiting_members() w WHERE w.profile_id = v_newbie;
  RAISE NOTICE '%  §1 once seated he leaves the waiting list: %',
    CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;
  RESET ROLE;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'FAIL §2 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
