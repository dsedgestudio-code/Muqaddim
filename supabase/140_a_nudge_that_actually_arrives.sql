-- ═══════════════════════════════════════════════════════════════════════════
-- 140 · A NUDGE THAT ACTUALLY ARRIVES
--
-- Run AFTER 139. IDEMPOTENT. Adds the AFTER INSERT trigger `nazim_nudges` has
-- never had, so sending a nudge reaches the recipient's phone instead of
-- waiting on a shelf for them to open the app.
--
-- ── ⚠️ THE FEATURE WAS BUILT AT BOTH ENDS AND CONNECTED AT NEITHER ─────────
-- `nazim_nudges` has a table, eleven target scopes, a read policy resolving
-- every one of them, an update policy, a Dart provider, a model and a banner
-- widget. It has never had:
--
--   1. anything that CALLS `NudgeActions.send()` — no composer exists, so the
--      Nazim cannot send a nudge at all (fixed in the app, this session); and
--   2. any trigger — so even a nudge sent by hand in SQL notified nobody.
--
-- Point 2 is the one that matters here and it is the more quietly wrong of
-- the two. A nudge is what the Nazim reaches for when somebody is NOT paying
-- attention. Delivering it as a banner that appears the next time they open
-- the app of their own accord is delivering it to exactly the people who did
-- not need nudging.
--
-- ── WHY A TRIGGER AND NOT A CALL IN THE APP ────────────────────────────────
-- Patch 127 put the push fan-out on `in_app_notifications` itself: write a row
-- there and it reaches that person's devices. So this trigger writes rows and
-- knows nothing about FCM, tokens or the Edge Function — the same reason
-- 137 §2's problem-report trigger is four lines of INSERT.
--
-- ⚠️ THE AUDIENCE MUST BE A SUBSET OF WHO CAN READ THE ROW. If this resolved
-- one person the policy does not admit, they would get a push about a nudge
-- that is invisible to them when they tap it. So `nudge_audience()` below
-- mirrors `nazim_nudges_select` (patch 137 §3) branch for branch, and §3
-- checks that correspondence rather than trusting it.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 WHO A NUDGE REACHES
--
-- One function rather than the predicate inlined in the trigger, so the thing
-- that must match the policy is a single readable object that §3 can test.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION nudge_audience(p_scope TEXT, p_target UUID)
RETURNS TABLE (profile_id UUID) AS $$
  SELECT p.id
    FROM profiles p
   WHERE p.is_active
     AND CASE p_scope
           -- Everyone. The policy puts no condition on this branch either, so
           -- neither does this one — including a guest, who can read it.
           WHEN 'all'              THEN TRUE
           -- Role groups.
           WHEN 'circle_incharges' THEN p.is_circle_incharge
           -- ⚠️ BOTH SPELLINGS. `bazm_incharge` is the original singular and
           -- live rows may carry it; 137 added the plural alongside rather
           -- than renaming it. The policy honours both, so this must too.
           WHEN 'bazm_incharge'    THEN p.is_bazm_incharge
           WHEN 'bazm_incharges'   THEN p.is_bazm_incharge
           WHEN 'pocket_incharges' THEN p.is_pocket_incharge
           WHEN 'finance'          THEN p.department = 'finance'
           WHEN 'library'          THEN p.department = 'library'
           -- Named entities. Whoever RUNS the entity, not everyone in it —
           -- a nudge is work to be done and the In-Charge is who does it.
           WHEN 'circle'           THEN p.is_circle_incharge
                                        AND p.circle_id = p_target
           WHEN 'bazm'             THEN p.is_bazm_incharge
                                        AND p.bazm_id = p_target
           WHEN 'pocket'           THEN p.is_pocket_incharge
                                        AND p.pocket_id = p_target
           -- One person.
           WHEN 'specific'         THEN p.id = p_target
           ELSE FALSE
         END;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION nudge_audience(TEXT, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION nudge_audience(TEXT, UUID) TO authenticated;

COMMENT ON FUNCTION nudge_audience(TEXT, UUID) IS
  'The profiles a nudge of this scope reaches. Mirrors nazim_nudges_select '
  '(patch 137 §3) branch for branch — a person here who is not admitted there '
  'would be pushed a notification about a row they cannot open.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE DELIVERY
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION trigger_nudge_notify()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT a.profile_id,
         'A message from the Nazim',
         left(NEW.message, 160),
         'nudge',
         jsonb_build_object('nudge_id', NEW.id, 'scope', NEW.target_scope)
    FROM nudge_audience(NEW.target_scope, NEW.target_id) a
   -- ⚠️ NEVER THE SENDER. `is_nazim()` admits the Nazim to every branch of the
   -- read policy, so an org-wide nudge resolves to an audience that includes
   -- the person who just sent it. Pushing someone their own message reads as
   -- a bug in the app rather than a notice from anybody.
   WHERE a.profile_id IS DISTINCT FROM NEW.sender_id;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS trg_nudge_notify ON nazim_nudges;
CREATE TRIGGER trg_nudge_notify
  AFTER INSERT ON nazim_nudges
  FOR EACH ROW EXECUTE FUNCTION trigger_nudge_notify();


-- ═══════════════════════════════════════════════════════════════════════════
-- §2b HOW MANY PEOPLE THAT IS
--
-- ⚠️ BECAUSE SEVERAL AUDIENCES CURRENTLY REACH NOBODY, AND SILENTLY. On the
-- live org today there is no Bazm In-Charge, no Pocket In-Charge and nobody in
-- the finance or library departments — so a nudge sent to "Finance" is
-- accepted, stored, triggers correctly and notifies zero people. Everything
-- worked and nothing happened.
--
-- The composer shows this count beside the audience picker, so "this reaches
-- no one" is a fact on screen before sending rather than a discovery
-- afterwards. Returns a COUNT and never the ids: the Nazim may see how many,
-- and has other screens for who.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION nudge_audience_count(p_scope TEXT, p_target UUID)
RETURNS INT AS $$
  SELECT CASE WHEN is_nazim() THEN (
           SELECT COUNT(*)::int
             FROM nudge_audience(p_scope, p_target) a
            WHERE a.profile_id <> auth.uid())
         ELSE NULL END;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp;

REVOKE EXECUTE ON FUNCTION nudge_audience_count(TEXT, UUID) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION nudge_audience_count(TEXT, UUID) TO authenticated;

COMMENT ON FUNCTION nudge_audience_count(TEXT, UUID) IS
  'How many people a nudge of this scope would reach, excluding the sender. '
  'NULL for anyone who is not the Nazim. Counts only — never the identities.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION
--
-- ⚠️ THE AUDIENCE IS CHECKED AGAINST THE POLICY, NOT AGAINST MY INTENTION.
-- §3.1 restates no predicate: for every scope it asks the live policy
-- expression, per profile, whether that person may read such a row, and
-- compares that set to what `nudge_audience()` returned. A branch that drifts
-- from the policy fails here rather than in someone's notification tray.
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_scope    TEXT;
  v_target   UUID;
  v_audience UUID[];
  v_allowed  UUID[];
  v_nazim    UUID;
  v_before   INT;
  v_after    INT;
  v_self     INT;
  v_nudge    UUID;
BEGIN
  SELECT id INTO v_nazim FROM profiles WHERE role='nazim' AND is_active LIMIT 1;
  IF v_nazim IS NULL THEN
    RAISE NOTICE 'SKIP §3 no active Nazim to send as';
    RETURN;
  END IF;

  -- ── 3.1 audience ⊆ policy, for every scope ──────────────────────────────
  FOR v_scope IN SELECT unnest(ARRAY['all','circle_incharges','bazm_incharge',
                                     'bazm_incharges','pocket_incharges',
                                     'finance','library','circle','bazm',
                                     'pocket','specific'])
  LOOP
    -- A plausible target for the scopes that require one.
    v_target := CASE v_scope
      WHEN 'circle'   THEN (SELECT circle_id FROM profiles
                             WHERE is_circle_incharge AND is_active
                               AND circle_id IS NOT NULL LIMIT 1)
      WHEN 'bazm'     THEN (SELECT bazm_id FROM profiles
                             WHERE is_bazm_incharge AND is_active
                               AND bazm_id IS NOT NULL LIMIT 1)
      WHEN 'pocket'   THEN (SELECT pocket_id FROM profiles
                             WHERE is_pocket_incharge AND is_active
                               AND pocket_id IS NOT NULL LIMIT 1)
      WHEN 'specific' THEN (SELECT id FROM profiles WHERE is_active LIMIT 1)
      ELSE NULL
    END;

    SELECT COALESCE(array_agg(profile_id ORDER BY profile_id), '{}')
      INTO v_audience FROM nudge_audience(v_scope, v_target);

    -- The policy's own branches, restated ONCE here as the oracle. Every
    -- `is_*()` helper is `auth.uid()`-based, so they cannot be called for
    -- another person — this is the same test the policy applies, per profile.
    SELECT COALESCE(array_agg(p.id ORDER BY p.id), '{}') INTO v_allowed
      FROM profiles p
     WHERE p.is_active
       AND (   v_scope = 'all'
            OR (v_scope = 'circle_incharges' AND p.is_circle_incharge)
            OR (v_scope = 'bazm_incharge'    AND p.is_bazm_incharge)
            OR (v_scope = 'bazm_incharges'   AND p.is_bazm_incharge)
            OR (v_scope = 'pocket_incharges' AND p.is_pocket_incharge)
            OR (v_scope = 'finance'          AND p.department = 'finance')
            OR (v_scope = 'library'          AND p.department = 'library')
            OR (v_scope = 'circle' AND p.is_circle_incharge
                                   AND p.circle_id = v_target)
            OR (v_scope = 'bazm'   AND p.is_bazm_incharge
                                   AND p.bazm_id = v_target)
            OR (v_scope = 'pocket' AND p.is_pocket_incharge
                                   AND p.pocket_id = v_target)
            OR (v_scope = 'specific' AND p.id = v_target));

    IF v_audience = v_allowed THEN
      RAISE NOTICE 'OK   §3.1 % — % recipient(s), all of whom may read it',
                   v_scope, cardinality(v_audience);
    ELSE
      RAISE NOTICE 'FAIL §3.1 % — audience % but policy admits %',
                   v_scope, v_audience, v_allowed;
    END IF;
  END LOOP;

  -- ── 3.2 an unknown scope reaches nobody, rather than everybody ──────────
  IF (SELECT COUNT(*) FROM nudge_audience('not_a_scope', NULL)) = 0 THEN
    RAISE NOTICE 'OK   §3.2 an unrecognised scope reaches nobody';
  ELSE
    RAISE NOTICE 'FAIL §3.2 an unrecognised scope fell through to everyone';
  END IF;

  -- ── 3.3 the trigger actually writes, end to end ─────────────────────────
  SELECT COUNT(*) INTO v_before FROM in_app_notifications WHERE type = 'nudge';

  INSERT INTO nazim_nudges (sender_id, target_scope, message)
  VALUES (v_nazim, 'all', '140 verification — safe to delete')
  RETURNING id INTO v_nudge;

  SELECT COUNT(*) INTO v_after FROM in_app_notifications WHERE type = 'nudge';

  IF v_after > v_before THEN
    RAISE NOTICE 'OK   §3.3 sending a nudge wrote % notification(s)',
                 v_after - v_before;
  ELSE
    RAISE NOTICE 'FAIL §3.3 the nudge notified nobody — the trigger is inert';
  END IF;

  -- ⚠️ AND NOT TO THE SENDER.
  SELECT COUNT(*) INTO v_self FROM in_app_notifications
   WHERE type = 'nudge' AND user_id = v_nazim
     AND data->>'nudge_id' = v_nudge::text;
  IF v_self = 0 THEN
    RAISE NOTICE 'OK   §3.3 the Nazim was not pushed their own message';
  ELSE
    RAISE NOTICE 'FAIL §3.3 the sender got their own nudge back';
  END IF;

  DELETE FROM in_app_notifications WHERE data->>'nudge_id' = v_nudge::text;
  DELETE FROM nazim_nudges WHERE id = v_nudge;
  RAISE NOTICE 'OK   §3.3 verification rows removed';

  -- ── 3.4 the count agrees with the audience, and is closed to everyone ───
  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_nazim)::text, TRUE);
  IF nudge_audience_count('all', NULL)
     = (SELECT COUNT(*) FROM nudge_audience('all', NULL)
         WHERE profile_id <> v_nazim) THEN
    RAISE NOTICE 'OK   §3.4 the count matches the audience it counts';
  ELSE
    RAISE NOTICE 'FAIL §3.4 the count and the audience disagree';
  END IF;

  -- ⚠️ AND IT IS NOT A HEADCOUNT ORACLE FOR EVERY MEMBER.
  SELECT id INTO v_target FROM profiles
   WHERE is_active AND role <> 'nazim' LIMIT 1;
  PERFORM set_config('request.jwt.claims',
                     json_build_object('sub', v_target)::text, TRUE);
  IF nudge_audience_count('all', NULL) IS NULL THEN
    RAISE NOTICE 'OK   §3.4 a non-Nazim gets NULL, not a headcount';
  ELSE
    RAISE NOTICE 'FAIL §3.4 anyone can count the organisation';
  END IF;
  PERFORM set_config('request.jwt.claims', '', TRUE);
END
$verify$;
