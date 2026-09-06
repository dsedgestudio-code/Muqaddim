-- ═══════════════════════════════════════════════════════════════════════════
-- 119 — EVICTION IS NOT A SCORE LEVER
--
-- Run AFTER 118. IDEMPOTENT. One function replaced, no row data touched, no
-- new grant (the REVOKE/GRANT pair below is the same one 99w already ran —
-- kept here so this file is self-contained if it is ever the only one read).
--
-- ── THE ATTACK ─────────────────────────────────────────────────────────────
--
-- 118 §4 scores a circle from TWO DIFFERENT populations of the same members:
--
--   · `eff` and `cons` — the divisor and the consistency multiplier — join
--     `profiles pr ON pr.circle_id = c.id`: CURRENT membership, read live
--     every time the score is computed.
--   · `att` — the numerator — counts attendance through `programs.circle_id`:
--     HISTORICAL, every attendance the circle ever logged.
--
-- Clear one member's `profiles.circle_id` and all three terms move in the
-- In-Charge's favour at once: the member drops out of `eff`'s headcount
-- (raising the pro-rata base every remaining member is credited against),
-- drops out of `cons`'s denominator (raising the consistency rate if they
-- were a weak streak), while every attendance they ever logged stays in
-- `att`'s numerator. Clearing a low-attendance member's `circle_id` can only
-- help the score, never hurt it, and the effect is retroactive over the
-- WHOLE year — it does not matter when this year they are cleared, only that
-- they are cleared before the next 10-day snapshot seals.
--
-- `reject_join_request()` (99w §2) is that lever. Its `status = 'approved'`
-- branch does exactly this write — `UPDATE profiles SET circle_id = NULL` —
-- and until this patch it was gated the same as the ordinary decline-a-
-- newcomer path: `is_nazim() OR (is_circle_incharge() AND v_req.circle_id =
-- my_circle_id())`. That is the very population the leaderboard ranks
-- deciding whether to shrink its own divisor. A Circle In-Charge could call
-- `reject_join_request()` on a member's own already-approved request to evict
-- them, let a 10-day period boundary seal the inflated snapshot, then call
-- `approve_join_request()` on the same request id to bring them straight
-- back — the eviction is fully reversible for the member; the published
-- score is not.
--
-- Spec D-2a already names the rule (docs/superpowers/specs/
-- 2026-09-03-leaderboards-design.md): "A Circle In-Charge may only
-- deactivate. Deleting a member is a request to the Nazim, not an action."
-- Clearing `circle_id` IS that deletion — `my_circle_id()`, every wall and
-- programme policy, and the score's own `eff`/`cons` CTEs all read it as "not
-- a member of this circle any more" — and D-2a's whole argument is that the
-- one operation able to shrink the divisor retroactively must sit with
-- someone who is not being ranked by the outcome.
--
-- ── WHY THE GUARD SITS ON THE `approved` BRANCH ONLY ────────────────────────
--
-- Rejecting a still-PENDING request touches no `profiles` row at all — the
-- requester was never placed, there is nothing to undo and nobody to evict.
-- That is the ordinary decline-a-newcomer flow and stays exactly as available
-- to a Circle In-Charge as it always was; breaking it would be a second bug,
-- not a fix. Only the `status = 'approved'` UNDO — the branch that can eject
-- an existing, already-scored member — now requires the Nazim, who holds no
-- circle and is scored by no board.
--
-- ── HOW THIS FILE WAS BUILT ─────────────────────────────────────────────────
--
-- The deployed function was read first —
--   SELECT pg_get_functiondef(oid) FROM pg_proc WHERE proname = 'reject_join_request';
-- — rather than trusted from 99w's file, which may have drifted from what is
-- actually live. It had not: the body below is that definition verbatim,
-- with exactly one guard added inside the `approved` branch.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE FUNCTION
-- ═══════════════════════════════════════════════════════════════════════════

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
    -- ⚠️ NAZIM ONLY — see the file header. This branch is the leaderboard
    -- eviction lever: the only path that can clear a scored member's
    -- `circle_id` and move 118's `eff`/`cons` populations against them
    -- retroactively, for the whole year, while their attendance history stays
    -- in the numerator. It was previously gated the same as the pending-
    -- request branch above — on the very population the score ranks. Spec
    -- D-2a: a Circle In-Charge may only deactivate; deleting a member is a
    -- request to the Nazim, not an action open to whoever is being ranked by
    -- the result.
    IF NOT is_nazim() THEN
      RAISE EXCEPTION 'Only the Nazim can undo an approved placement — a Circle In-Charge may deactivate a member, not evict one (spec D-2a)';
    END IF;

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


-- ═══════════════════════════════════════════════════════════════════════════
-- § VERIFICATION — every status column must read OK
-- ═══════════════════════════════════════════════════════════════════════════

-- The guard must exist, and it must sit AFTER the `approved` branch opens —
-- LIKE spans newlines, so this only matches if the `approved` check text is
-- followed, later in the same definition, by the new `IF NOT is_nazim()`
-- line and its message.
SELECT '§1 nazim-only guard is on the approved branch' AS check,
       CASE WHEN pg_get_functiondef(p.oid)
                 LIKE '%v_req.status = ''approved'' THEN%IF NOT is_nazim() THEN%Only the Nazim can undo an approved placement%'
            THEN 'OK' ELSE 'FAIL — eviction lever is still open to an In-Charge' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'reject_join_request';

-- The pending-request path must be untouched: the original outer gate — the
-- one that still lets a Circle In-Charge decline a newcomer — must still be
-- present and worded exactly as it always was, and it must come BEFORE the
-- new guard (i.e. it still runs for every call, approved or pending).
SELECT '§1 the ordinary decline-a-newcomer gate is unchanged' AS check,
       CASE WHEN pg_get_functiondef(p.oid)
                 LIKE '%RAISE EXCEPTION ''Only that circle''''s In-Charge can decide this request'';%IF NOT is_nazim() THEN%'
            THEN 'OK' ELSE 'FAIL — the pending-request gate text moved, was removed, or no longer precedes the new guard' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'reject_join_request';

-- Grants are unchanged from 99w: authenticated may still call this (the
-- pending-request flow must keep working), anon may not.
SELECT '§1 grants unchanged — authenticated yes, anon no' AS check,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated,
       has_function_privilege('anon',          p.oid, 'EXECUTE') AS anon,
       CASE WHEN has_function_privilege('authenticated', p.oid, 'EXECUTE')
             AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'reject_join_request';

-- approve_join_request is out of scope for this patch and must be untouched
-- — this file replaces only reject_join_request.
SELECT '§1 approve_join_request was not touched by this file' AS check,
       CASE WHEN pg_get_functiondef(p.oid) LIKE '%Approving twice is a double tap%'
            THEN 'OK' ELSE 'FAIL — unexpected drift in approve_join_request' END AS status
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'approve_join_request';
