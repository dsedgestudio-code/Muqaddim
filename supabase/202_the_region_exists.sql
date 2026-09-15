-- 202 — THE REGION EXISTS.
--
-- Patches 199-201 built the tier ladder and nothing stood on it: `zones` and
-- `ilaqas` were empty, so `ilaqa_halqa_board()` returned nothing for anybody
-- and none of the work was reachable from the app.
--
-- ⚠️ PLACEHOLDER NAMES, BY THE OWNER'S CHOICE. Paposh Nagar's real ilaqa and
-- zone were not to hand, and inventing them would put fiction into production
-- data that people later read as fact. "Zone 1" and "Ilaqa 1" are obviously
-- provisional, and both are plain text columns — renaming them through the app
-- costs nothing and breaks nothing, because every relationship is by id.
--
-- ⚠️ THE ZONE LINK IS NOT SET BY HAND. `halqas.zone_id` is filled by 199's
-- BEFORE trigger from the ilaqa's zone. Setting it here as well would be a
-- second source of truth for the same fact, and the two would disagree the
-- first time somebody moved an ilaqa.
--
-- Idempotent: re-running adopts the existing rows rather than making more.

DO $seed$
DECLARE
  v_zone  uuid;
  v_ilaqa uuid;
  v_moved int;
BEGIN
  SELECT id INTO v_zone FROM zones WHERE name = 'Zone 1';
  IF v_zone IS NULL THEN
    INSERT INTO zones (name) VALUES ('Zone 1') RETURNING id INTO v_zone;
    RAISE NOTICE 'OK    created Zone 1';
  ELSE
    RAISE NOTICE 'SKIP  Zone 1 already exists';
  END IF;

  SELECT id INTO v_ilaqa FROM ilaqas WHERE name = 'Ilaqa 1';
  IF v_ilaqa IS NULL THEN
    INSERT INTO ilaqas (name, zone_id) VALUES ('Ilaqa 1', v_zone)
      RETURNING id INTO v_ilaqa;
    RAISE NOTICE 'OK    created Ilaqa 1 in Zone 1';
  ELSE
    UPDATE ilaqas SET zone_id = v_zone WHERE id = v_ilaqa AND zone_id IS DISTINCT FROM v_zone;
    RAISE NOTICE 'SKIP  Ilaqa 1 already exists';
  END IF;

  -- Every halqa with no ilaqa joins this one. Today that is Paposh alone.
  UPDATE halqas SET ilaqa_id = v_ilaqa WHERE ilaqa_id IS NULL;
  GET DIAGNOSTICS v_moved = ROW_COUNT;
  RAISE NOTICE 'OK    % halqa(s) joined Ilaqa 1', v_moved;
END;
$seed$;

DO $verify$
DECLARE v_bad int;
BEGIN
  SELECT count(*) INTO v_bad FROM halqas WHERE ilaqa_id IS NULL;
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'FAIL  % halqa(s) still belong to no ilaqa', v_bad;
  END IF;

  -- The cascade filled the zone. If this is wrong, 199's trigger is not armed.
  SELECT count(*) INTO v_bad
    FROM halqas h JOIN ilaqas i ON i.id = h.ilaqa_id
   WHERE h.zone_id IS DISTINCT FROM i.zone_id;
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'FAIL  % halqa(s) disagree with their ilaqa on the zone', v_bad;
  END IF;
  RAISE NOTICE 'OK    every halqa has an ilaqa, and its zone agrees';
END;
$verify$;
