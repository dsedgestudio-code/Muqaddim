-- 181 — THE FINANCE LEDGER IS SHOWING TWO PEOPLE UNDER THE WRONG NAMES,
--        AND ONE OF THEM IS INVISIBLE.
--
-- ── WHAT IS ON THE LIVE DATABASE RIGHT NOW ─────────────────────────────────
--
--   finance row "New User"  ->  Farooq Zafar   halqa NULL  ** INVISIBLE **
--   finance row "Ali"       ->  Zaid           halqa Paposh
--   finance row "یوشع اویس" ->  یوشع اویس      halqa Paposh   (correct)
--   finance row "M.Yousuf"  ->  M.Yousuf       halqa Paposh   (correct)
--
-- Two of four rows carry a name that is not the person's name, and Farooq
-- Zafar's row carries no halqa at all — so the RESTRICTIVE seal
-- (`can_see_halqa(halqa_id)`, and NULL equals nothing) hides it from every
-- human being including the Nazim. He is missing from his own halqa's finance
-- list and there is no error anywhere to say so.
--
-- ── THREE FAULTS IN `sync_roofka_into_zaati`, AND THEY COMPOUND ────────────
--
-- §A THE NAME IS A SNAPSHOT THAT IS NEVER RE-TAKEN.
--    The trigger fires `AFTER UPDATE OF role` and copies `profiles.full_name`
--    into `finance_members.name`. Nothing re-syncs it afterwards. Farooq was
--    promoted while his profile still said 'New User' — the `handle_new_user`
--    fallback when a sign-up carries no name — and Zaid while his said 'Ali'.
--    Both profiles were corrected later; the ledger was not, and could not be.
--
--    This is the visible half of what the owner described as "self-healing":
--    the profile heals, the money record does not, so the app looks recovered
--    while the ledger stays wrong.
--
-- §B THE INSERT DOES NOT NAME `halqa_id`, so it takes the column default
--    `my_halqa_id()` — which reads `auth.uid()`, THE CALLER. That is the wrong
--    person: this trigger writes a row on behalf of somebody else. Fired from
--    a session-less context — a SQL-editor promotion, exactly what the audit
--    log shows for Farooq, who has no `rank_changed` row at all — it evaluates
--    NULL and mints a row nobody can ever see. Fired by a Nazim acting in
--    another halqa under his ilaqa powers, it files the row in HIS halqa
--    instead of the member's.
--
--    ⚠️ THIS IS PATCH 179's DEFECT, ON A SECOND TABLE. A default that reads
--    `auth.uid()` is not a default when the caller is not the subject.
--
-- §C THE "CLAIM A HAND-TYPED ROW" BRANCH MATCHES BY NAME ACROSS EVERY HALQA.
--    A new Rufqa silently takes over the unlinked finance record of anybody,
--    in any tenant, whose typed name happens to match. With names repeating as
--    they do, this hands one person's contribution history to another. It has
--    not fired yet. It is one common name away from firing.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE TRIGGER
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.sync_roofka_into_zaati()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  adopted UUID;
BEGIN
  -- ── §A A RENAME NOW REACHES THE LEDGER ──────────────────────────────────
  -- The trigger fires on `full_name` as well as `role` from this patch on, so
  -- the name in the finance list follows the name on the profile instead of
  -- freezing at whatever it was on the day of promotion.
  IF NEW.full_name IS DISTINCT FROM OLD.full_name THEN
    UPDATE finance_members
       SET name = NEW.full_name
     WHERE profile_id = NEW.id
       AND name IS DISTINCT FROM NEW.full_name;
  END IF;

  IF NEW.role = 'roofka' AND OLD.role IS DISTINCT FROM 'roofka' THEN
    -- Already linked? Then this is a re-promotion: un-retire and move on.
    UPDATE finance_members
       SET is_active = TRUE,
           name      = NEW.full_name,
           circle_id = NEW.circle_id
     WHERE profile_id = NEW.id
    RETURNING id INTO adopted;

    IF adopted IS NULL THEN
      -- Claim a hand-typed row before making a new one.
      --
      -- ⚠️ WITHIN THIS PERSON'S OWN HALQA — §C. Matching a name is already a
      -- weak key; matching it across every tenant in the database means a new
      -- Rufqa in one halqa can be handed a stranger's contribution history in
      -- another. A hand-typed row was typed by a Finance Rufqa who can only
      -- see his own halqa, so there is never a legitimate cross-halqa match.
      --
      -- ⚠️ ONE ROW, PICKED EXPLICITLY. Two unlinked rows may genuinely carry
      -- the same name — different Finance Roufkas, each having typed the same
      -- person in. Claiming the oldest is arbitrary but stable; claiming both
      -- would put one person on the list twice.
      UPDATE finance_members
         SET profile_id = NEW.id,
             is_active  = TRUE,
             circle_id  = COALESCE(circle_id, NEW.circle_id)
       WHERE id = (
         SELECT id FROM finance_members
          WHERE profile_id IS NULL
            AND halqa_id IS NOT DISTINCT FROM NEW.halqa_id
            AND lower(btrim(name)) = lower(btrim(NEW.full_name))
          ORDER BY created_at
          LIMIT 1
       )
      RETURNING id INTO adopted;
    END IF;

    IF adopted IS NULL THEN
      -- ⚠️ `halqa_id` IS NAMED, NOT DEFAULTED — §B. `NEW.halqa_id` is the
      -- halqa of the person being promoted. The default would be the halqa of
      -- whoever is running the promotion, which is a different question and
      -- sometimes has no answer at all.
      INSERT INTO finance_members
        (roofka_id, profile_id, name, member_type, circle_id, halqa_id)
      VALUES
        -- `roofka_id` records who the row belongs to and is NOT NULL. For an
        -- automatic row that is the person themselves: nobody entered them,
        -- their promotion did.
        (NEW.id, NEW.id, NEW.full_name, 'rufaqa', NEW.circle_id, NEW.halqa_id)
      ON CONFLICT (roofka_id, name) DO UPDATE
        SET profile_id = EXCLUDED.profile_id,
            is_active  = TRUE;
    END IF;

  ELSIF OLD.role = 'roofka' AND NEW.role IS DISTINCT FROM 'roofka' THEN
    UPDATE finance_members
       SET is_active = FALSE
     WHERE profile_id = NEW.id;
  END IF;

  RETURN NEW;
END;
$fn$;

-- ⚠️ AND THE TRIGGER LISTENS TO `full_name` NOW. Recreating it is the whole of
-- §A: without this line the function above would keep its rename branch and
-- never be called for a rename.
DROP TRIGGER IF EXISTS trg_sync_roofka_into_zaati ON profiles;
CREATE TRIGGER trg_sync_roofka_into_zaati
  AFTER UPDATE OF role, full_name ON profiles
  FOR EACH ROW EXECUTE FUNCTION sync_roofka_into_zaati();

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE FOUR ROWS THAT ARE ALREADY WRONG
--
-- Halqa first, then name: giving Farooq's row its halqa back is what makes it
-- visible, and there is no point correcting a name nobody can read.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE finance_members f
   SET halqa_id = p.halqa_id
  FROM profiles p
 WHERE f.halqa_id IS NULL
   AND p.id = f.profile_id
   AND p.halqa_id IS NOT NULL;

-- ⚠️ GUARDED AGAINST THE UNIQUE KEY. `finance_members` is unique on
-- (roofka_id, name); if correcting a name would collide with another row of
-- the same owner, that row is left alone for a human to look at rather than
-- failing the whole patch.
UPDATE finance_members f
   SET name = p.full_name
  FROM profiles p
 WHERE p.id = f.profile_id
   AND f.name IS DISTINCT FROM p.full_name
   AND NOT EXISTS (
     SELECT 1 FROM finance_members g
      WHERE g.roofka_id = f.roofka_id
        AND g.name = p.full_name
        AND g.id <> f.id);

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_name   BIGINT;
  n_halqa  BIGINT;
  v_p      UUID;
  v_old    TEXT;
  v_seen   TEXT;
BEGIN
  SELECT count(*) INTO n_name
    FROM finance_members f JOIN profiles p ON p.id = f.profile_id
   WHERE f.name IS DISTINCT FROM p.full_name;
  RAISE NOTICE '%  §2 finance rows under the wrong name: %',
    CASE WHEN n_name = 0 THEN 'OK  ' ELSE 'FAIL' END, n_name;

  SELECT count(*) INTO n_halqa FROM finance_members WHERE halqa_id IS NULL;
  RAISE NOTICE '%  §2 finance rows nobody can see: %',
    CASE WHEN n_halqa = 0 THEN 'OK  ' ELSE 'FAIL' END, n_halqa;

  -- ── §A EXERCISED, NOT ASSERTED ──────────────────────────────────────────
  -- The repair closes today's gap; only the trigger stops it reopening. This
  -- renames somebody and asks whether the ledger followed.
  SELECT f.profile_id INTO v_p FROM finance_members f
   WHERE f.profile_id IS NOT NULL LIMIT 1;

  IF v_p IS NOT NULL THEN
    SELECT full_name INTO v_old FROM profiles WHERE id = v_p;

    PERFORM set_config('muqaddim.privileged_op', 'on', true);
    UPDATE profiles SET full_name = v_old || ' (renamed)' WHERE id = v_p;
    PERFORM set_config('muqaddim.privileged_op', 'off', true);

    SELECT name INTO v_seen FROM finance_members WHERE profile_id = v_p LIMIT 1;
    RAISE NOTICE '%  §A a rename reaches the finance ledger: %',
      CASE WHEN v_seen = v_old || ' (renamed)' THEN 'OK  ' ELSE 'FAIL' END,
      COALESCE(v_seen, 'NULL');
  END IF;

  -- ── §B THE HALQA COMES FROM THE PERSON, NOT THE CALLER ──────────────────
  -- Promoting somebody with NO session at all is the exact shape that minted
  -- Farooq's invisible row. `my_halqa_id()` is NULL here; the row must still
  -- land in the member's halqa.
  SELECT p.id INTO v_p FROM profiles p
   WHERE p.role <> 'roofka' AND p.halqa_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM finance_members f WHERE f.profile_id = p.id)
   LIMIT 1;

  IF v_p IS NULL THEN
    RAISE NOTICE 'SKIP §B nobody unpromoted left to rehearse with';
  ELSE
    PERFORM set_config('muqaddim.privileged_op', 'on', true);
    UPDATE profiles SET role = 'roofka' WHERE id = v_p;
    PERFORM set_config('muqaddim.privileged_op', 'off', true);

    SELECT (f.halqa_id = p.halqa_id)::text INTO v_seen
      FROM finance_members f JOIN profiles p ON p.id = f.profile_id
     WHERE f.profile_id = v_p;
    RAISE NOTICE '%  §B a session-less promotion still files it in the '
                 'MEMBER''s halqa: %',
      CASE WHEN v_seen = 'true' THEN 'OK  ' ELSE 'FAIL' END,
      COALESCE(v_seen, 'no row written');
  END IF;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'FAIL §3 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
