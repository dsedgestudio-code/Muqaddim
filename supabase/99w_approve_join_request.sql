-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 99w · APPROVING A JOIN REQUEST ACTUALLY PLACES THE MEMBER
--
-- ⚠️ THIS FIXES A LIVE LOCKOUT. An approved member could not get in.
--
-- ── WHAT WAS BROKEN ───────────────────────────────────────────────────────
-- The client's `approve()` did two writes: insert an `org_members` row, then
-- mark the request approved. It never set `profiles.circle_id` — and it CANNOT.
-- 99 §3 revokes table-wide UPDATE on `profiles` and grants back exactly
-- `(full_name, phone)`, later `avatar_url` (99s). `circle_id` is unwritable
-- from any client by design, because it decides what a person can see.
--
-- So an approved member was left with:
--     org_members            → a row saying they belong to the circle
--     circle_join_requests   → status 'approved'
--     profiles.circle_id     → still NULL
--
-- Everything that decides where a member goes reads `profiles.circle_id`.
-- `my_circle_id()` returned NULL, so the circle wall was empty, the programme
-- list was empty, and `dashboardFor` parked them on the waiting screen — which
-- went on saying their request was pending, forever, for a request that had
-- already been approved.
--
-- It was invisible until now only because unplaced members used to be routed
-- to the member dashboard anyway. The routing is correct; this was always the
-- real bug underneath it.
--
-- ── WHY AN RPC ────────────────────────────────────────────────────────────
-- Not merely for the transaction, though that matters — the client's own
-- comment already noted the two-write hazard. The decisive reason is that the
-- write is PRIVILEGED. Granting `circle_id` to clients so the app could set it
-- would let any member PATCH themselves into any circle and read it. The
-- placement has to happen somewhere the client cannot reach, with the
-- authorisation checked inside.
--
-- ── ⚠️ THE FIRST RUN OF THIS FILE FAILED ─────────────────────────────────
--     P0001: Privilege fields on profiles may only be changed via assign_role()
--     at guard_profile_privileges() line 18
--
-- `circle_id` is one of NINE guarded columns on `profiles`
-- (01_hardening §A): a BEFORE UPDATE trigger rejects any change to them unless
-- `muqaddim.privileged_op` is 'on'. SECURITY DEFINER does NOT exempt you — the
-- trigger fires whoever the statement runs as. Every write to `circle_id` in
-- this file now raises the flag first, exactly as `assign_role()` does.
--
-- The editor runs the script in one transaction, so that failure rolled the
-- whole thing back: no RPC was created, and `approve()` in the app is calling a
-- function that does not exist yet. Re-run this file as it now stands.
--
-- Run AFTER 99v_attendance_and_org.sql. Idempotent — safe to re-run.
--
-- ⚠️ READ EVERY `status` COLUMN IN §4. §3 REPAIRS EXISTING ROWS.
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. The RPC ────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION approve_join_request(p_request_id UUID)
RETURNS VOID AS $$
DECLARE
  v_req    circle_join_requests%ROWTYPE;
  v_name   TEXT;
  v_phone  TEXT;
BEGIN
  SELECT * INTO v_req FROM circle_join_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'That join request no longer exists';
  END IF;

  -- ⚠️ AUTHORISATION IS CHECKED HERE, NOT BY RLS. SECURITY DEFINER runs as the
  -- owner, so every policy on every table below is bypassed. This function is
  -- the only gate, and it must name the same rule `cjr_update_circle_ic` does:
  -- the In-Charge of the circle being joined, or the Nazim.
  IF NOT (is_nazim()
          OR (is_circle_incharge() AND v_req.circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only that circle''s In-Charge can approve this request';
  END IF;

  -- Approving twice is a double tap, not an error. Returning quietly keeps the
  -- whole function idempotent, which is what makes a retry after a dropped
  -- connection safe.
  IF v_req.status = 'approved' THEN
    RETURN;
  END IF;

  SELECT full_name, phone INTO v_name, v_phone
    FROM profiles WHERE id = v_req.requester_id;

  -- ⚠️ `circle_id` IS A GUARDED PRIVILEGE FIELD. `guard_profile_privileges()`
  -- (01_hardening §A) is a BEFORE UPDATE trigger that raises P0001 on any
  -- change to role, the In-Charge flags, department, circle_id, pocket_id,
  -- handover_until or id — unless `muqaddim.privileged_op` is 'on'. Being
  -- SECURITY DEFINER is NOT enough; the trigger fires regardless of who the
  -- function runs as. `assign_role()` sets the same flag for the same reason.
  --
  -- `is_local => true` scopes it to this transaction, so it cannot leak into
  -- another statement, and it is turned off again immediately after the one
  -- write that needs it.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- ── THE LINE THAT WAS MISSING ────────────────────────────────────────────
  -- Everything downstream reads this column: `my_circle_id()`, every wall and
  -- programme policy, and `dashboardFor` in the app.
  UPDATE profiles
     SET circle_id = v_req.circle_id
   WHERE id = v_req.requester_id;

  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  -- The roster row. Denormalised so member lists render without a join, and so
  -- the record survives if the profile is ever removed.
  INSERT INTO org_members (profile_id, member_type, circle_id, full_name, phone)
  SELECT v_req.requester_id, 'circle', v_req.circle_id,
         COALESCE(v_name, 'Member'), v_phone
   WHERE NOT EXISTS (
     SELECT 1 FROM org_members
      WHERE profile_id = v_req.requester_id AND circle_id = v_req.circle_id);

  UPDATE circle_join_requests
     SET status = 'approved', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;

  -- They are in. Told here rather than by the app, so the notification exists
  -- even if the approving device drops its connection right afterwards.
  PERFORM notify_user(
    v_req.requester_id,
    'You are in',
    'Your request to join ' ||
      COALESCE((SELECT name FROM circles WHERE id = v_req.circle_id), 'the circle')
      || ' was approved.',
    'circle_approved',
    jsonb_build_object('circle_id', v_req.circle_id));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION approve_join_request(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION approve_join_request(UUID) TO authenticated;


-- ── §2. Leaving is privileged too ──────────────────────────────────────────
-- Rejecting after an approval has to be able to UNDO the placement, or a
-- mistaken approval is permanent — the column it set is unwritable from the
-- app. Same gate as §1.

CREATE OR REPLACE FUNCTION reject_join_request(p_request_id UUID)
RETURNS VOID AS $$
DECLARE
  v_req circle_join_requests%ROWTYPE;
BEGIN
  SELECT * INTO v_req FROM circle_join_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'That join request no longer exists';
  END IF;

  IF NOT (is_nazim()
          OR (is_circle_incharge() AND v_req.circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only that circle''s In-Charge can decide this request';
  END IF;

  -- Undo a previous approval, but ONLY if this circle is where they currently
  -- sit. Blanking `circle_id` unconditionally would evict someone who had since
  -- been placed elsewhere.
  IF v_req.status = 'approved' THEN
    -- Same guard as §1: clearing `circle_id` is as privileged as setting it.
    PERFORM set_config('muqaddim.privileged_op', 'on', true);

    UPDATE profiles SET circle_id = NULL
     WHERE id = v_req.requester_id AND circle_id = v_req.circle_id;

    PERFORM set_config('muqaddim.privileged_op', 'off', true);

    DELETE FROM org_members
     WHERE profile_id = v_req.requester_id AND circle_id = v_req.circle_id;
  END IF;

  UPDATE circle_join_requests
     SET status = 'rejected', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION reject_join_request(UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION reject_join_request(UUID) TO authenticated;


-- ── §3. Repair everyone already locked out ─────────────────────────────────
--
-- Every member approved before this patch has an approved request and a NULL
-- `circle_id`. They are stuck on the waiting screen right now, and no action
-- either they or their In-Charge can take will move them — approving again is
-- a no-op on a request that already says approved.
--
-- Placed from the request itself, which is the record of what the In-Charge
-- actually decided. Only where `circle_id` is NULL, so nobody who has since
-- been moved is dragged back.

-- ⚠️ THE FLAG IS REQUIRED HERE TOO — this is the statement that failed with
-- P0001 the first time this file was run. `guard_profile_privileges()` does
-- not care that a human is typing the UPDATE; `circle_id` is guarded for
-- everyone, and the flag is transaction-local so it must be set in the same
-- transaction as the write.
DO $backfill$
BEGIN
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  UPDATE profiles p
     SET circle_id = r.circle_id
    FROM circle_join_requests r
   WHERE r.requester_id = p.id
     AND r.status = 'approved'
     AND p.circle_id IS NULL;

  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END
$backfill$;

-- The roster row may also be missing if the two-step failed between its writes.
INSERT INTO org_members (profile_id, member_type, circle_id, full_name, phone)
SELECT p.id, 'circle', p.circle_id, p.full_name, p.phone
  FROM profiles p
 WHERE p.circle_id IS NOT NULL
   AND NOT EXISTS (
     SELECT 1 FROM org_members o
      WHERE o.profile_id = p.id AND o.circle_id = p.circle_id);


-- ═══════════════════════════════════════════════════════════════════════════
-- §4. VERIFICATION — every `status` column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'both RPCs exist' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('approve_join_request', 'reject_join_request');

-- SECURITY DEFINER is what lets them write `profiles.circle_id` at all. Without
-- it they run as the caller and the column grant refuses them, silently
-- restoring the exact bug this file fixes.
SELECT 'approve is SECURITY DEFINER' AS check,
       CASE WHEN prosecdef THEN 'OK'
            ELSE 'FAIL — it cannot write circle_id' END AS status
FROM pg_proc WHERE proname = 'approve_join_request';

-- A SECURITY DEFINER function bypasses RLS, so its own authorisation check is
-- the only gate. If this ever stops naming is_circle_incharge, ANY signed-in
-- user can place ANY member into ANY circle.
SELECT 'approve checks the caller' AS check,
       CASE WHEN prosrc LIKE '%is_circle_incharge%' AND prosrc LIKE '%is_nazim%'
            THEN 'OK'
            ELSE 'FAIL — anyone could approve anything' END AS status
FROM pg_proc WHERE proname = 'approve_join_request';

-- Without the privileged_op flag the RPC raises P0001 the moment anyone taps
-- Approve — `guard_profile_privileges()` blocks circle_id for everyone,
-- SECURITY DEFINER included. This is the check that would have caught the
-- failed first run of this file.
SELECT 'approve raises the privilege flag' AS check,
       CASE WHEN prosrc LIKE '%muqaddim.privileged_op%'
            THEN 'OK'
            ELSE 'FAIL — approving will raise P0001' END AS status
FROM pg_proc WHERE proname = 'approve_join_request';

-- ...and the guard must still be armed afterwards. A patch that "fixed" this
-- by dropping the trigger would let any client PATCH themselves into a circle.
SELECT 'privilege guard still armed' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK'
            ELSE 'FAIL — profiles are unguarded' END AS status
FROM pg_trigger
WHERE tgrelid = 'profiles'::regclass AND tgname = 'profiles_guard_privileges';

SELECT 'search_path is pinned' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN ('approve_join_request', 'reject_join_request')
  AND 'search_path=public, pg_temp' = ANY(proconfig);

-- THE ONE THIS FILE EXISTS FOR. After §3 nobody may hold an approved request
-- and no circle. Any row here is a member still locked on the waiting screen.
SELECT 'no approved member is unplaced' AS check,
       COUNT(*) AS still_stuck,
       CASE WHEN COUNT(*) = 0 THEN 'OK'
            ELSE 'FAIL — these people cannot get past /waiting' END AS status
FROM profiles p
JOIN circle_join_requests r ON r.requester_id = p.id AND r.status = 'approved'
WHERE p.circle_id IS NULL;

-- Every placed member should also have their roster row.
SELECT 'every placed member has a roster row' AS check,
       COUNT(*) AS missing,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM profiles p
WHERE p.circle_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM org_members o
                   WHERE o.profile_id = p.id AND o.circle_id = p.circle_id);

-- Informational: who this patch just let in.
SELECT 'members placed by this run' AS check,
       c.name AS circle,
       COUNT(*) AS members,
       'INFO' AS status
FROM profiles p
JOIN circles c ON c.id = p.circle_id
GROUP BY c.name ORDER BY 3 DESC;
