-- 199 — THE ZONE ABOVE THE ILAQA, AND ANCESTRY AS COLUMNS.
--
-- ── THE ORGANISATION, AS THE OWNER DESCRIBES IT ───────────────────────────
--
--     ZONE
--      ├─ Ilaqa  ×n                  the zone's "circles"
--      └─ committee group            run by the Zone head himself
--           └─ Committee ×n
--
--     ILAQA
--      ├─ Halqa  ×n                  the ilaqa's "circles"
--      └─ committee group            run by the Ilaqa head himself
--           └─ Committee ×n
--
--     HALQA  ── Circle ×n · Bazm ── Pocket ×n      (all of this exists)
--
-- One figure repeated. This patch adds only the rung above the ilaqa; the
-- committees come later, and they are the first thing in this product that
-- will not belong to a halqa at all.
--
-- ── ⚠️ DENORMALISED ON PURPOSE, AND THIS IS THE LOAD-BEARING DECISION ──────
--
-- Owner: "the connecting part will be the Ilaqa ID… going one up, the one
-- thing that will matter is zone ID."
--
-- `can_see_halqa()` is called by the restrictive seal on **46 tables**, on
-- every read. A recursive walk behind that is how a data-heavy app begins to
-- hang, and the owner has set an explicit bar against exactly that. Depth is
-- FIXED — zone, ilaqa, halqa — so ancestry is stored, not computed, the check
-- stays a flat indexable equality, and `can_see_halqa` stays `STABLE` so the
-- planner evaluates it once per statement instead of once per row. Patch 158
-- already relies on that.
--
-- ⚠️ A COPIED ID NEEDS A CASCADE. Boundaries are redrawn rarely but they are
-- redrawn, and a stale `zone_id` inside the security function is not a display
-- bug, it is a leak. §3 keeps the copy honest.
--
-- Nothing reads these columns yet: patch 200 widens `can_see_halqa` to use
-- them. This patch is therefore inert and safe to apply on its own.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE ZONE
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS zones (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name        text NOT NULL UNIQUE,
  avatar_url  text,
  is_active   boolean NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE zones IS
  'The tier above the ilaqa. Karachi sits above this in the real '
  'organisation and is deliberately NOT modelled — the owner could not '
  'specify what its head does, and a guessed tier is worse than an absent '
  'one. Adding it later is a table, a column and a role.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  ANCESTRY, STORED
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE ilaqas ADD COLUMN IF NOT EXISTS zone_id uuid REFERENCES zones(id);
ALTER TABLE halqas ADD COLUMN IF NOT EXISTS zone_id uuid REFERENCES zones(id);

-- ⚠️ INDEXED, BECAUSE THE SEAL COMPARES THEM ON EVERY READ. Unindexed these
-- are a sequential scan per statement at exactly the scale this exists for.
CREATE INDEX IF NOT EXISTS ilaqas_zone_idx ON ilaqas(zone_id);
CREATE INDEX IF NOT EXISTS halqas_zone_idx ON halqas(zone_id);
CREATE INDEX IF NOT EXISTS halqas_ilaqa_idx ON halqas(ilaqa_id);

-- Two tables carry `halqa_id` and never got an index for it. The seal filters
-- on that column on every read of both.
CREATE INDEX IF NOT EXISTS fast_log_halqa_idx ON fast_log(halqa_id);
CREATE INDEX IF NOT EXISTS member_transfers_halqa_idx ON member_transfers(halqa_id);

-- A halqa's zone is its ilaqa's zone. No-op today — every zone_id is NULL —
-- and correct the moment a zone exists.
UPDATE halqas h
   SET zone_id = i.zone_id
  FROM ilaqas i
 WHERE i.id = h.ilaqa_id
   AND h.zone_id IS DISTINCT FROM i.zone_id;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE CASCADE — what keeps the copy honest
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION cascade_unit_ancestry() RETURNS TRIGGER AS $$
BEGIN
  IF TG_TABLE_NAME = 'ilaqas' THEN
    -- An ilaqa moved zone: every halqa under it follows.
    UPDATE halqas SET zone_id = NEW.zone_id WHERE ilaqa_id = NEW.id;
    RETURN NEW;
  END IF;

  -- A halqa was created or moved ilaqa: it inherits that ilaqa's zone.
  -- BEFORE, so the value is right in the row being written rather than
  -- corrected by a second UPDATE afterwards.
  SELECT i.zone_id INTO NEW.zone_id FROM ilaqas i WHERE i.id = NEW.ilaqa_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

DROP TRIGGER IF EXISTS trg_ilaqa_ancestry ON ilaqas;
CREATE TRIGGER trg_ilaqa_ancestry
  AFTER UPDATE OF zone_id ON ilaqas
  FOR EACH ROW EXECUTE FUNCTION cascade_unit_ancestry();

DROP TRIGGER IF EXISTS trg_halqa_ancestry ON halqas;
CREATE TRIGGER trg_halqa_ancestry
  BEFORE INSERT OR UPDATE OF ilaqa_id ON halqas
  FOR EACH ROW EXECUTE FUNCTION cascade_unit_ancestry();


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VISIBILITY OF THE ZONE ITSELF
--
-- ⚠️ NOT SEALED, AND DELIBERATELY. `zones` carries no `halqa_id`, so 156's
-- sealing loop will not touch it. A zone's NAME is not private — a member
-- seeing "Zone 2" exists leaks nothing, and the rows inside it are sealed
-- individually. `ilaqas` is the same today.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE zones ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS zones_select ON zones;
CREATE POLICY zones_select ON zones FOR SELECT TO authenticated USING (true);

GRANT SELECT ON zones TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  VERIFICATION — no notification sent, no row created
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_bad INT;
  v_col INT;
BEGIN
  SELECT count(*) INTO v_col FROM information_schema.columns
   WHERE table_schema='public' AND column_name='zone_id'
     AND table_name IN ('ilaqas','halqas');
  IF v_col <> 2 THEN
    RAISE EXCEPTION 'FAIL  §5 expected zone_id on both ilaqas and halqas, found %', v_col;
  END IF;
  RAISE NOTICE 'OK    §5 zone_id exists on ilaqas and halqas';

  -- The denormalised copy agrees with the foreign key it copies.
  SELECT count(*) INTO v_bad
    FROM halqas h JOIN ilaqas i ON i.id = h.ilaqa_id
   WHERE h.zone_id IS DISTINCT FROM i.zone_id;
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'FAIL  §5 % halqa(s) disagree with their ilaqa on the zone', v_bad;
  END IF;
  RAISE NOTICE 'OK    §5 every halqa agrees with its ilaqa on the zone';

  -- Both triggers are armed. A denormalised column without its cascade is the
  -- failure this patch is most likely to ship.
  IF NOT EXISTS (SELECT 1 FROM pg_trigger
                  WHERE tgname='trg_ilaqa_ancestry' AND NOT tgisinternal) THEN
    RAISE EXCEPTION 'FAIL  §5 trg_ilaqa_ancestry is not armed';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger
                  WHERE tgname='trg_halqa_ancestry' AND NOT tgisinternal) THEN
    RAISE EXCEPTION 'FAIL  §5 trg_halqa_ancestry is not armed';
  END IF;
  RAISE NOTICE 'OK    §5 both ancestry triggers are armed';

  -- And the columns the seal will compare are indexed.
  IF NOT EXISTS (SELECT 1 FROM pg_indexes
                  WHERE schemaname='public' AND indexname='halqas_zone_idx') THEN
    RAISE EXCEPTION 'FAIL  §5 halqas.zone_id is not indexed';
  END IF;
  RAISE NOTICE 'OK    §5 the ancestry columns are indexed';
END;
$verify$;
