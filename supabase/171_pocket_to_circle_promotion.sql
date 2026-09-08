-- 171 — THE POCKET → CIRCLE PROMOTION, END TO END. Rehearsal: it ROLLS BACK.
--
-- The one everyday flow 169 did not cover, and the only one that moves a person
-- between two In-Charges' rosters — so it is the one where "who may decide"
-- actually matters.
--
--   the BAZM In-Charge raises it (ptc_insert_bazm is the gate)
--   the RECEIVING Circle In-Charge accepts   (or the Nazim of that halqa)
--   the roster row moves: pocket -> circle
--
-- ── ⚠️ THE MOVE IS THE ASSERTION, NOT THE RETURN ───────────────────────────
--
-- `accept_pocket_to_circle` returns void. It marks the request accepted AND
-- moves the `org_members` row, and a version that did only the first would look
-- identical from the caller's side — the request would read "accepted" on both
-- screens while the person stayed in the pocket. Both writes are read back.
--
-- ── ⚠️ AND WHO MAY DECIDE ──────────────────────────────────────────────────
--
-- The guard is `is_nazim_of(halqa) OR (is_circle_incharge() AND to_circle =
-- my_circle_id())`. "A Circle In-Charge" is not enough — it has to be the
-- RECEIVING one. A rehearsal that only tried a plain member would pass against
-- a function that let ANY In-Charge in the organisation accept a transfer into
-- somebody else's circle, so that is the case actually tried.
--
--   WORKS   — it happened, and the state it claims to produce is there.
--   BLOCKED — a decision that must be refused was refused. A pass.
--   OPEN    — a decision that must be refused SUCCEEDED. A defect.
--   BROKEN  — something that should work did not.
--   NONE    — no actor or data of the right shape; nothing proven.

BEGIN;

CREATE TEMP TABLE rehearsal_171 (
  seq     SERIAL,
  section TEXT,
  verdict TEXT,
  subject TEXT,
  note    TEXT
) ON COMMIT DROP;

DO $r$
DECLARE
  v_pic      UUID;   -- the BAZM In-Charge, who raises the request
  v_pocket   UUID;
  v_cic      UUID;   -- the RECEIVING circle's In-Charge, who decides
  v_circle   UUID;
  v_other_ic UUID;   -- an In-Charge of some OTHER circle
  v_plain    UUID;
  v_om       UUID;
  v_req      UUID;
  v_type     TEXT;
  v_in_circ  UUID;
  v_in_pock  UUID;
  v_status   TEXT;
  v_err      TEXT;
BEGIN
  -- ⚠️ THE BAZM IN-CHARGE PROPOSES, NOT THE POCKET IN-CHARGE. The insert
  -- policy is `ptc_insert_bazm` — `bazm_owns_pocket(from_pocket_id)` — and the
  -- Dart side agrees: `PromotionActions.propose` is documented "Bazm side", and
  -- says outright that the Bazm In-Charge cannot put anyone into a circle. The
  -- first run of this rehearsal used the Pocket In-Charge and reported BROKEN,
  -- which was the wrong actor rather than a broken policy.
  SELECT id INTO v_pic FROM profiles
   WHERE is_active AND is_bazm_incharge LIMIT 1;

  -- `bazm_owns_pocket` reads auth.uid(), so the pocket has to be chosen while
  -- wearing his claims.
  IF v_pic IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_pic)::text, true);
    SELECT po.id INTO v_pocket
      FROM pockets po
     WHERE bazm_owns_pocket(po.id)
       AND EXISTS (SELECT 1 FROM org_members om
                    WHERE om.pocket_id = po.id AND om.member_type = 'pocket')
     LIMIT 1;
  END IF;

  SELECT p.id, p.circle_id INTO v_cic, v_circle
    FROM profiles p
   WHERE p.is_active AND p.is_circle_incharge AND p.circle_id IS NOT NULL
   LIMIT 1;

  SELECT id INTO v_other_ic FROM profiles
   WHERE is_active AND is_circle_incharge AND circle_id IS NOT NULL
     AND circle_id <> v_circle LIMIT 1;

  SELECT id INTO v_plain FROM profiles
   WHERE is_active AND role = 'member' AND NOT is_circle_incharge
     AND NOT is_pocket_incharge LIMIT 1;

  -- Somebody on that pocket's roster to move.
  SELECT id INTO v_om FROM org_members
   WHERE pocket_id = v_pocket AND member_type = 'pocket' LIMIT 1;

  IF v_pic IS NULL OR v_cic IS NULL OR v_om IS NULL THEN
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('0 cast', 'NONE', 'promotion',
            'need a seated Bazm In-Charge over a pocket with a roster, and a Circle '
            || 'In-Charge; pic=' || COALESCE(v_pic::text,'-')
            || ' cic=' || COALESCE(v_cic::text,'-')
            || ' member=' || COALESCE(v_om::text,'-'));
    RETURN;
  END IF;

  -- ── §1 THE BAZM IN-CHARGE RAISES IT ────────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_pic)::text, true);
  BEGIN
    SET LOCAL ROLE authenticated;
    INSERT INTO pocket_to_circle_requests
      (org_member_id, from_pocket_id, to_circle_id, initiated_by)
    VALUES (v_om, v_pocket, v_circle, v_pic)
    RETURNING id INTO v_req;
    RESET ROLE;
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('1 raise', 'WORKS', 'the Bazm In-Charge can raise a promotion',
            'request ' || v_req::text);
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE; v_err := SQLERRM;
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('1 raise', 'BROKEN', 'the Bazm In-Charge can raise a promotion',
            v_err);
  END;

  IF v_req IS NULL THEN RETURN; END IF;

  -- ── §2 THE WRONG CIRCLE'S IN-CHARGE MUST NOT DECIDE IT ───────────────────
  IF v_other_ic IS NULL THEN
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('2 refused', 'NONE', 'another circle''s In-Charge must not accept',
            'only one circle has a seated In-Charge');
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_other_ic)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      PERFORM accept_pocket_to_circle(v_req);
      RESET ROLE;
      INSERT INTO rehearsal_171(section, verdict, subject, note)
      VALUES ('2 refused', 'OPEN',
              'another circle''s In-Charge must not accept', 'it SUCCEEDED');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      INSERT INTO rehearsal_171(section, verdict, subject, note)
      VALUES ('2 refused', 'BLOCKED',
              'another circle''s In-Charge must not accept', SQLERRM);
    END;
  END IF;

  -- A plain member certainly must not.
  IF v_plain IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_plain)::text, true);
    BEGIN
      SET LOCAL ROLE authenticated;
      PERFORM accept_pocket_to_circle(v_req);
      RESET ROLE;
      INSERT INTO rehearsal_171(section, verdict, subject, note)
      VALUES ('2 refused', 'OPEN', 'a member must not accept', 'it SUCCEEDED');
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      INSERT INTO rehearsal_171(section, verdict, subject, note)
      VALUES ('2 refused', 'BLOCKED', 'a member must not accept', SQLERRM);
    END;
  END IF;

  -- ── §3 THE RECEIVING IN-CHARGE ACCEPTS, AND THE PERSON MOVES ─────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_cic)::text, true);
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM accept_pocket_to_circle(v_req);
    RESET ROLE;

    SELECT member_type, circle_id, pocket_id
      INTO v_type, v_in_circ, v_in_pock
      FROM org_members WHERE id = v_om;
    SELECT status INTO v_status
      FROM pocket_to_circle_requests WHERE id = v_req;

    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('3 accept',
            CASE WHEN v_type = 'circle' AND v_in_circ = v_circle
                      AND v_in_pock IS NULL AND v_status = 'accepted'
                 THEN 'WORKS' ELSE 'BROKEN' END,
            'accepting moves the roster row',
            'member_type=' || COALESCE(v_type,'null')
            || ' circle=' || CASE WHEN v_in_circ = v_circle THEN 'the receiving one'
                                  ELSE COALESCE(v_in_circ::text,'null') END
            || ' pocket=' || COALESCE(v_in_pock::text,'null')
            || ' request=' || COALESCE(v_status,'null'));
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE; v_err := SQLERRM;
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('3 accept', 'BROKEN', 'accepting moves the roster row', v_err);
  END;

  -- ── §4 AND IT CANNOT BE DECIDED TWICE ────────────────────────────────────
  -- Without this the same person could be moved again, or a rejection could
  -- overwrite an acceptance after the fact.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_cic)::text, true);
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM accept_pocket_to_circle(v_req);
    RESET ROLE;
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('4 once', 'OPEN', 'a decided request cannot be decided again',
            'accepting twice SUCCEEDED');
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('4 once', 'BLOCKED', 'a decided request cannot be decided again',
            SQLERRM);
  END;

  -- ── §5 AND THE TABLE ITSELF IS NOT WRITABLE ──────────────────────────────
  -- 99a §3 revoked table UPDATE precisely so the only way to decide a request
  -- is the RPC, which moves the roster row in the same transaction. A direct
  -- UPDATE would flip the status and leave the person where they were.
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_cic)::text, true);
  BEGIN
    SET LOCAL ROLE authenticated;
    UPDATE pocket_to_circle_requests SET status = 'accepted' WHERE id = v_req;
    RESET ROLE;
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('5 rpc only', 'OPEN', 'the status must not be writable directly',
            'a direct UPDATE SUCCEEDED');
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    INSERT INTO rehearsal_171(section, verdict, subject, note)
    VALUES ('5 rpc only', 'BLOCKED', 'the status must not be writable directly',
            SQLERRM);
  END;

EXCEPTION WHEN OTHERS THEN
  BEGIN RESET ROLE; EXCEPTION WHEN OTHERS THEN NULL; END;
  INSERT INTO rehearsal_171(section, verdict, subject, note)
  VALUES ('!', 'BROKEN', 'rehearsal aborted', SQLERRM);
END
$r$;

SELECT seq, section, verdict, subject, note
  FROM rehearsal_171
 ORDER BY
   CASE verdict WHEN 'OPEN' THEN 0 WHEN 'BROKEN' THEN 1 ELSE 2 END, seq;

ROLLBACK;
