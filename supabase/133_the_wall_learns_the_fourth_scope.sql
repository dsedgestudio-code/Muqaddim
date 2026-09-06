-- ═══════════════════════════════════════════════════════════════════════════
-- 133 · THE WALL LEARNS THE FOURTH SCOPE
--
-- Run AFTER 132. IDEMPOTENT. Replaces one CHECK constraint. Nothing else.
--
-- ── WHAT 132 MISSED, AND HOW IT WAS CAUGHT ─────────────────────────────────
-- 132 added `wall_posts.bazm_id`, widened `wall_posts_wall_type_check` to
-- allow 'bazm', and added `wall_posts_bazm_needs_id`. Every catalogue check
-- passed. Then its DO block inserted a real Bazm wall post and it was refused:
--
--     new row violates check constraint "wall_posts_one_scope"
--
-- A SECOND, older constraint on the same table enumerates the valid
-- (wall_type, circle_id, pocket_id) shapes and knows nothing about a fourth
-- scope. Widening the type list said 'bazm' was a legal VALUE; this one still
-- said no legal SHAPE contained it. The two disagreed and the stricter won.
--
-- ⚠️ THIS IS THE ENTIRE ARGUMENT FOR VERIFICATION THAT WRITES A ROW. Seven
-- catalogue checks in 132 inspected exactly what 132 had just changed and all
-- of them were green. The bug lived in something 132 did not touch and did not
-- know to look at, and only an INSERT could find it. Patch 125 shipped broken
-- past twelve such checks; 127 shipped broken past its own error guard. This
-- one did not ship broken, and the only difference was the write.
--
-- ── THE SHAPE, RESTATED IN FULL ────────────────────────────────────────────
-- Every existing branch is carried over verbatim — a DROP + ADD replaces the
-- whole expression, so a branch left out here is silently permitted rather
-- than merely unmentioned. The only addition is the bazm one.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE wall_posts DROP CONSTRAINT IF EXISTS wall_posts_one_scope;
ALTER TABLE wall_posts ADD CONSTRAINT wall_posts_one_scope CHECK (
     (wall_type = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL
                          AND bazm_id IS NULL)
  OR (wall_type = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL
                          AND bazm_id IS NULL)
  -- A Bazm wall belongs to a Bazm and to neither of the other two. The
  -- `bazm_id IS NOT NULL` half duplicates `wall_posts_bazm_needs_id` (132 §3)
  -- on purpose: this constraint should be readable on its own as the complete
  -- statement of what shapes exist.
  OR (wall_type = 'bazm'   AND bazm_id IS NOT NULL AND circle_id IS NULL
                           AND pocket_id IS NULL)
  OR (wall_type = 'org'    AND circle_id IS NULL AND pocket_id IS NULL
                           AND bazm_id IS NULL)
);


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
--
-- Catalogue first, then the write that would have caught 132's gap. The four
-- shapes are each attempted for real, and so are two that must be refused.
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 the shape constraint knows all four scopes' AS check,
       CASE WHEN pg_get_constraintdef(oid) LIKE '%circle%'
             AND pg_get_constraintdef(oid) LIKE '%pocket%'
             AND pg_get_constraintdef(oid) LIKE '%bazm%'
             AND pg_get_constraintdef(oid) LIKE '%org%'
            THEN 'OK' ELSE 'FAIL — a scope was dropped by the replace' END AS status
FROM pg_constraint WHERE conname = 'wall_posts_one_scope';

DO $verify$
DECLARE
  v_bazm   UUID;
  v_circle UUID;
  v_pocket UUID;
  v_nazim  UUID;
  v_err    TEXT;
  v_tag    TEXT := '133 verification — safe to delete';
BEGIN
  SELECT id INTO v_bazm   FROM bazms   ORDER BY created_at LIMIT 1;
  SELECT id INTO v_circle FROM circles WHERE is_active LIMIT 1;
  SELECT id INTO v_pocket FROM pockets WHERE is_active LIMIT 1;
  SELECT id INTO v_nazim  FROM profiles WHERE role='nazim' AND is_active LIMIT 1;

  IF v_nazim IS NULL OR v_bazm IS NULL THEN
    RAISE NOTICE 'SKIP §2 no Nazim or no Bazm to write against';
    RETURN;
  END IF;

  -- The one 132 could not insert.
  BEGIN
    INSERT INTO wall_posts (wall_type, bazm_id, posted_by, content)
    VALUES ('bazm', v_bazm, v_nazim, v_tag);
    RAISE NOTICE 'OK   §2 a bazm wall post inserts';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §2 bazm wall post still refused: % (%)', v_err, SQLSTATE;
  END;

  -- ⚠️ THE THREE THAT ALREADY WORKED MUST STILL WORK. A DROP + ADD replaces
  -- the whole expression; if this patch had fumbled a branch, the symptom
  -- would be a wall that silently stopped accepting posts.
  IF v_circle IS NOT NULL THEN
    BEGIN
      INSERT INTO wall_posts (wall_type, circle_id, posted_by, content)
      VALUES ('circle', v_circle, v_nazim, v_tag);
      RAISE NOTICE 'OK   §2 a circle wall post still inserts';
    EXCEPTION WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
      RAISE NOTICE 'FAIL §2 the circle wall broke: %', v_err;
    END;
  END IF;

  IF v_pocket IS NOT NULL THEN
    BEGIN
      INSERT INTO wall_posts (wall_type, pocket_id, posted_by, content)
      VALUES ('pocket', v_pocket, v_nazim, v_tag);
      RAISE NOTICE 'OK   §2 a pocket wall post still inserts';
    EXCEPTION WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
      RAISE NOTICE 'FAIL §2 the pocket wall broke: %', v_err;
    END;
  END IF;

  BEGIN
    INSERT INTO wall_posts (wall_type, posted_by, content)
    VALUES ('org', v_nazim, v_tag);
    RAISE NOTICE 'OK   §2 an org wall post still inserts';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL §2 the org wall broke: %', v_err;
  END;

  -- And the two that must be refused: a bazm post with no Bazm, and one
  -- carrying two scopes at once.
  BEGIN
    INSERT INTO wall_posts (wall_type, posted_by, content)
    VALUES ('bazm', v_nazim, v_tag || ' REFUSE');
    RAISE NOTICE 'FAIL §2 a bazm post with no Bazm was accepted';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK   §2 a bazm post with no Bazm is refused';
  END;

  IF v_circle IS NOT NULL THEN
    BEGIN
      INSERT INTO wall_posts (wall_type, bazm_id, circle_id, posted_by, content)
      VALUES ('bazm', v_bazm, v_circle, v_nazim, v_tag || ' REFUSE');
      RAISE NOTICE 'FAIL §2 a bazm post carrying a circle was accepted';
    EXCEPTION WHEN check_violation THEN
      RAISE NOTICE 'OK   §2 a bazm post carrying a circle is refused';
    END;
  END IF;

  DELETE FROM wall_posts WHERE content LIKE '133 verification%';
  RAISE NOTICE 'OK   §2 verification rows removed';
END
$verify$;
