-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 113: A ROOFKA IS A ZAATI CONTRIBUTOR
-- ═══════════════════════════════════════════════════════════════════════════
--
-- BUILD_18 item 17: "any Roufka is added straight into Zaati Aanat".
--
-- Zaati Aanat is the personal contribution of the Rufaqa. Being promoted to
-- Roofka IS what makes somebody a contributor — and yet `finance_members` was
-- a hand-typed list with no link to `profiles` at all. So the Finance Roufka
-- retyped names that the organisation already held, and a promotion showed up
-- in the Zaati grid only if somebody remembered to add it. A person who is
-- missing from that grid is not chased for a contribution, so the omission is
-- silent in exactly the way that costs money.
--
--   §1  finance_members gains a profile link
--   §2  the trigger: promotion adds, demotion retires
--   §3  backfill for every Roofka already promoted
--   §4  Verification
--
-- ⚠️ RETIRE, NEVER DELETE. Demotion sets `is_active = FALSE`. A DELETE would
-- cascade `zaati_aanat_collection` away and silently change last year's
-- collection rate — the same reasoning `setMuaweinActive` already carries.
--
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. THE LINK ───────────────────────────────────────────────────────────
--
-- Nullable, because a Karkun who contributes without holding an app account is
-- a real and permanent case — the same shape as `org_members.profile_id`
-- (rule 20). The link exists so an AUTOMATIC row can be recognised again; it
-- is not a requirement for being on the list.
ALTER TABLE finance_members
  ADD COLUMN IF NOT EXISTS profile_id UUID REFERENCES profiles(id) ON DELETE SET NULL;

-- One finance_members row per person. Partial, so the hand-typed rows with no
-- profile behind them are unaffected — `UNIQUE` alone would collapse every one
-- of them into a single NULL row.
CREATE UNIQUE INDEX IF NOT EXISTS idx_finance_members_profile
  ON finance_members(profile_id)
  WHERE profile_id IS NOT NULL;


-- ── §2. THE TRIGGER ────────────────────────────────────────────────────────
--
-- ⚠️ ADOPT BEFORE INSERTING. If the Finance Roufka has already typed this
-- person in by hand, a blind insert makes TWO rows for one contributor and the
-- Zaati grid shows them twice — two lines to chase, and a total that counts
-- one person's contribution against two names. So an existing unlinked row
-- with the same name is claimed rather than duplicated.
--
-- SECURITY DEFINER because the person doing the promoting is the Nazim, who
-- has no write on `finance_members` and should not be given one.
CREATE OR REPLACE FUNCTION sync_roofka_into_zaati()
RETURNS TRIGGER AS $$
DECLARE
  adopted UUID;
BEGIN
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
      -- ⚠️ ONE ROW, PICKED EXPLICITLY. `RETURNING ... INTO` raises if the
      -- UPDATE touches more than one row, and two unlinked rows may genuinely
      -- carry the same name — different Finance Roufkas, each having typed the
      -- same person in. Claiming the oldest is arbitrary but stable; claiming
      -- both would put one person on the list twice.
      UPDATE finance_members
         SET profile_id = NEW.id,
             is_active  = TRUE,
             circle_id  = COALESCE(circle_id, NEW.circle_id)
       WHERE id = (
         SELECT id FROM finance_members
          WHERE profile_id IS NULL
            AND lower(btrim(name)) = lower(btrim(NEW.full_name))
          ORDER BY created_at
          LIMIT 1
       )
      RETURNING id INTO adopted;
    END IF;

    IF adopted IS NULL THEN
      INSERT INTO finance_members
        (roofka_id, profile_id, name, member_type, circle_id)
      VALUES
        -- `roofka_id` records who the row belongs to and is NOT NULL. For an
        -- automatic row that is the person themselves: nobody entered them,
        -- their promotion did.
        (NEW.id, NEW.id, NEW.full_name, 'rufaqa', NEW.circle_id)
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
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS trg_sync_roofka_into_zaati ON profiles;
CREATE TRIGGER trg_sync_roofka_into_zaati
  AFTER UPDATE OF role ON profiles
  FOR EACH ROW
  EXECUTE FUNCTION sync_roofka_into_zaati();


-- ── §3. BACKFILL ───────────────────────────────────────────────────────────
--
-- Everybody already promoted, adopted the same way the trigger would have
-- adopted them. Two statements in the same order as the trigger's two
-- branches, so a Roofka who was typed in by hand is claimed rather than
-- duplicated here either.

UPDATE finance_members fm
   SET profile_id = p.id,
       circle_id  = COALESCE(fm.circle_id, p.circle_id)
  FROM profiles p
 WHERE fm.profile_id IS NULL
   AND p.role = 'roofka'
   AND lower(btrim(fm.name)) = lower(btrim(p.full_name))
   -- Only when the name identifies ONE Roofka. Two people called the same
   -- thing must be linked by a person who knows which is which.
   AND (SELECT COUNT(*) FROM profiles p2
         WHERE p2.role = 'roofka'
           AND lower(btrim(p2.full_name)) = lower(btrim(p.full_name))) = 1
   -- …and only when it identifies ONE unlinked row. Without this, two rows
   -- carrying the same typed name would both be given the same profile_id and
   -- the partial unique index in §1 would abort the whole patch.
   AND (SELECT COUNT(*) FROM finance_members fm2
         WHERE fm2.profile_id IS NULL
           AND lower(btrim(fm2.name)) = lower(btrim(fm.name))) = 1;

INSERT INTO finance_members (roofka_id, profile_id, name, member_type, circle_id)
SELECT p.id, p.id, p.full_name, 'rufaqa', p.circle_id
  FROM profiles p
 WHERE p.role = 'roofka'
   AND NOT EXISTS (SELECT 1 FROM finance_members fm WHERE fm.profile_id = p.id)
ON CONFLICT (roofka_id, name) DO NOTHING;


-- ── §4. VERIFICATION ───────────────────────────────────────────────────────

SELECT 'profile_id exists on finance_members' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'finance_members'
  AND column_name = 'profile_id';

SELECT 'the trigger is attached' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgname = 'trg_sync_roofka_into_zaati'
  AND NOT tgisinternal;

-- The point of the whole patch: no promoted Roofka is missing from the list.
SELECT 'every Roofka is a Zaati contributor' AS check,
       COUNT(*) AS roofkas_missing,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM profiles p
WHERE p.role = 'roofka'
  AND NOT EXISTS (
    SELECT 1 FROM finance_members fm
     WHERE fm.profile_id = p.id AND fm.is_active
  );

-- And nobody is on it twice, which is what would double-count a contribution.
SELECT 'nobody is linked twice' AS check,
       COUNT(*) AS duplicated_profiles,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM (
  SELECT profile_id
    FROM finance_members
   WHERE profile_id IS NOT NULL
   GROUP BY profile_id
  HAVING COUNT(*) > 1
) d;
