-- 188 — THE NAZIM MAY ACCEPT SOMEBODY, AND ONLY FROM THE WAITING SCREEN.
--
-- ── THE OWNER'S DECISION, 2026-09-12 ───────────────────────────────────────
--
-- Patch 187 returned no request id on purpose, so that the Waiting screen
-- could show who was standing outside without becoming an approval queue. That
-- was the wrong call and it was mine to bring to him rather than make: the
-- owner's ruling is that the Nazim CAN accept a waiting person into the circle
-- they asked for, from this screen and from no other.
--
-- ── WHAT CHANGES, AND WHAT DOES NOT ────────────────────────────────────────
--
-- Only the shape of what `waiting_members()` returns. No policy is touched and
-- no permission is granted, because none is needed: `approve_join_request` has
-- always admitted the Nazim —
--
--     is_nazim_of(...) OR (is_circle_incharge() AND circle_id = my_circle_id())
--
-- — so the capability has existed since that function was written and has
-- simply never had a screen. This gives it one.
--
-- ⚠️ ACCEPT ONLY. NO DECLINE, ON THE OWNER'S INSTRUCTION. Turning somebody away
-- is a judgement about a person and stays with the In-Charge who knows them.
-- `reject_join_request` is not called from anything the Nazim can open, and
-- this patch does not change that.
--
-- ⚠️ AND THE NAZIM STILL CANNOT READ `circle_join_requests`. Its only SELECT
-- policies remain `cjr_select_circle_ic` and `cjr_select_own`. He gets one id
-- for one waiting person through a DEFINER function scoped to his own halqa —
-- not the table, not a queue, and nothing for any halqa but his. CLAUDE.md's
-- rule stands everywhere except this one deliberate door, which is the whole
-- reason the door is narrow.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE SAME LIST, PLUS THE ONE ID THE SCREEN NEEDS
--
-- ⚠️ DROPPED, NOT REPLACED. `CREATE OR REPLACE FUNCTION` cannot change a
-- `RETURNS TABLE` signature — it fails with "cannot change return type of
-- existing function", which is a clearer error than most but still stops the
-- patch dead if the DROP is forgotten.
-- ═══════════════════════════════════════════════════════════════════════════

DROP FUNCTION IF EXISTS public.waiting_members();

CREATE FUNCTION public.waiting_members()
RETURNS TABLE (
  profile_id     UUID,
  full_name      TEXT,
  phone          TEXT,
  rank           TEXT,
  registered_at  TIMESTAMPTZ,
  asked_for      TEXT,
  asked_at       TIMESTAMPTZ,
  -- The pending request, when there is one. Null for somebody who has picked
  -- a halqa but not yet a circle — they are waiting too, and the screen offers
  -- them no Accept button because there is nothing to accept them into.
  request_id     UUID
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
    r.created_at,
    r.id
  FROM profiles p
  -- ⚠️ THE LATEST PENDING REQUEST, NOT ALL OF THEM. Somebody who asked for one
  -- circle, was refused and asked for another would otherwise appear twice on
  -- a screen whose whole job is to be a short list of people to act on.
  LEFT JOIN LATERAL (
    SELECT cjr.id, cjr.circle_id, cjr.created_at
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
  'circle they asked for and that request id. Nazim only. The id is there so '
  'he can ACCEPT from the Waiting screen — the owner''s one deliberate door; '
  'declining stays the In-Charge''s and he still cannot read the table.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim UUID; v_cic UUID; v_halqa UUID; v_newbie UUID; v_circle UUID;
  v_req UUID; n BIGINT; v_msg TEXT;
BEGIN
  SELECT id, halqa_id INTO v_nazim, v_halqa FROM profiles
   WHERE role='nazim' AND is_active LIMIT 1;
  SELECT id INTO v_cic FROM profiles
   WHERE is_circle_incharge AND is_active LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;

  -- Somebody unplaced, with a pending request, for the length of this block.
  SELECT id INTO v_newbie FROM profiles
   WHERE id <> v_nazim AND role <> 'nazim' LIMIT 1;
  PERFORM set_config('muqaddim.privileged_op','on',true);
  UPDATE profiles SET role='member', circle_id=NULL, pocket_id=NULL,
                      is_circle_incharge=FALSE, is_pocket_incharge=FALSE,
                      is_bazm_incharge=FALSE, department='general',
                      halqa_id=v_halqa
   WHERE id = v_newbie;
  PERFORM set_config('muqaddim.privileged_op','off',true);

  -- ⚠️ CLEARED FIRST. `circle_join_requests` is unique on (requester_id,
  -- circle_id), and this database already holds one from an earlier test — so
  -- the first draft of this block failed on a duplicate key and reported
  -- nothing about what it was actually asking.
  DELETE FROM circle_join_requests WHERE requester_id = v_newbie;

  INSERT INTO circle_join_requests (requester_id, circle_id, status, halqa_id)
  VALUES (v_newbie, v_circle, 'pending', v_halqa) RETURNING id INTO v_req;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim, 'role','authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  -- ── The id reaches the screen ───────────────────────────────────────────
  SELECT count(*) INTO n FROM waiting_members() w
   WHERE w.profile_id = v_newbie AND w.request_id = v_req;
  RAISE NOTICE '%  §1 the waiting row carries its request id: %',
    CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END, n;

  -- ⚠️ AND THE TABLE ITSELF IS STILL SHUT. One id through a scoped function is
  -- the door; the table is not.
  SELECT count(*) INTO n FROM circle_join_requests;
  RAISE NOTICE '%  §1 and he still cannot read circle_join_requests: % row(s)',
    CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;

  -- ── He can accept ───────────────────────────────────────────────────────
  BEGIN
    PERFORM approve_join_request(v_req);
    SELECT count(*) INTO n FROM profiles
     WHERE id = v_newbie AND circle_id = v_circle;
    RAISE NOTICE '%  §1 the Nazim can accept a waiting person: %',
      CASE WHEN n = 1 THEN 'OK  ' ELSE 'FAIL' END, n;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §1 he was refused: %', v_msg;
  END;

  -- ── And once placed he leaves the list ──────────────────────────────────
  SELECT count(*) INTO n FROM waiting_members() w WHERE w.profile_id = v_newbie;
  RAISE NOTICE '%  §1 once accepted he leaves the waiting list: %',
    CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;

  RESET ROLE;

  -- ── A Circle In-Charge still gets nothing from this function ────────────
  IF v_cic IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_cic, 'role','authenticated')::text, true);
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO n FROM waiting_members();
    RAISE NOTICE '%  §1 a Circle In-Charge gets an empty list: %',
      CASE WHEN n = 0 THEN 'OK  ' ELSE 'FAIL' END, n;
    RESET ROLE;
  END IF;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'FAIL §2 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
