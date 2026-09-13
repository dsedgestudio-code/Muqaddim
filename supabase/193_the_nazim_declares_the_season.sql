-- 193 — THE NAZIM DECLARES THE SEASON, AND THE HALQA FLIPS AT ONCE.
--
-- ── ⚠️ WHY A DECLARATION AND NOT A CALENDAR ───────────────────────────────
--
-- The app computes Hijri dates from the Umm al-Qura tables, which is what
-- every generic Islamic app does and what makes every generic Islamic app
-- wrong in Pakistan roughly every other year. Pakistan follows LOCAL SIGHTING:
-- Ruet-e-Hilal is a committee of people looking at the sky, not an API, and it
-- usually lands a day after the tables.
--
-- An app that says "Eid Mubarak" while its users are still fasting is not a
-- cosmetic bug. It is the app being wrong about the one thing the month is
-- for.
--
-- Muqaddim can get this right where a generic app cannot, because it HAS a
-- Nazim. He taps Confirm on the night of sighting and every phone in the halqa
-- turns over together — which is also the correct social shape: a jamaat keeps
-- the same days, not each household its own.
--
-- ── ⚠️ AND IF HE NEVER TAPS IT ────────────────────────────────────────────
--
-- The owner's instruction: "the nazim does it but if he doesn't then it shifts
-- after one of the predicted date in the calendar." So the fallback is the
-- PREDICTED DATE PLUS ONE DAY, which is what Pakistan usually keeps. A Nazim
-- asleep, on a bad signal, or simply not thinking about the app still leaves
-- his halqa on the right day more often than not — and nothing here has to be
-- maintained for that to keep being true.
--
-- The fallback lives in the CLIENT (`activeSeasonProvider`), not here. It is
-- arithmetic over a lookup table the app already carries, it must work with no
-- network at all (rule 14 — this app works in airplane mode), and putting it
-- in SQL would mean a phone with no signal in Ramadan does not know it is
-- Ramadan. What this patch stores is only the OVERRIDE.
--
-- ── WHAT IS STORED ────────────────────────────────────────────────────────
--
--   ramadan_start   the day fasting began
--   eid_ul_fitr     the day Shawwal was sighted; also ends Ramadan
--   eid_ul_adha     10 Dhu al-Hijjah as actually observed
--
-- Absent means "nobody declared; use the fallback". A date means "this is the
-- day, whatever the tables say".
--
-- ⚠️ RAMADAN'S END IS DERIVED FROM ITS START, NOT FROM THE TABLES. If the
-- Nazim declares a start one day after the tables and the end came from the
-- tables, Ramadan would be twenty-nine days when it should be thirty — the app
-- would call Eid while the halqa fasts its last day. So the client runs
-- Ramadan from the declared start for that Ramadan's own tabular LENGTH, and
-- `eid_ul_fitr` overrides even that when it is sighted early or late.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE DECLARATION REACHES THE PHONES.
--
-- ⚠️ WITHOUT THIS THE WHOLE FEATURE IS A SETTING NOBODY SEES UNTIL THEY
--    RESTART. `org_settings` was never published, so a write here reached no
--    client until something else happened to refetch it. The point of a
--    declaration is that the halqa turns over TOGETHER, at the moment he taps
--    it — that is realtime or it is nothing.
--
-- See `muqaddim-realtime-fails-silently`: a table that is not in the
-- publication fails by going quiet, never by raising.
-- ═══════════════════════════════════════════════════════════════════════════

DO $pub$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname = 'supabase_realtime' AND tablename = 'org_settings'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE org_settings;
    RAISE NOTICE 'OK    org_settings added to supabase_realtime';
  ELSE
    RAISE NOTICE 'OK    org_settings was already published';
  END IF;
END
$pub$;

-- ⚠️ REPLICA IDENTITY FULL, BECAUSE THE KEY IS THE PAYLOAD. The default
-- identity sends only the primary key on an UPDATE, and a client watching for
-- "did `ramadan_start` change" needs the ROW. `org_settings` has four rows and
-- changes a handful of times a year, so the cost of full identity here is
-- nothing.
ALTER TABLE org_settings REPLICA IDENTITY FULL;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE RPC.
--
-- ⚠️ SECURITY INVOKER, DELIBERATELY. `org_settings` already carries the right
--    policies — anyone signed in may read, only `is_nazim()` may write — so a
--    DEFINER function here would bypass a working rule in order to
--    re-implement it, which is how a definer function ends up being the only
--    thing standing between a member and the whole organisation's settings.
--    See `muqaddim-sql-patch-order`: definer functions bypass the halqa seal
--    and have to re-scope themselves. This one does not need to exist as
--    DEFINER, so it does not.
--
-- The function is still worth having over a bare UPSERT from the client: it
-- pins the key to a known set and refuses a date that is obviously a typo.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION declare_season(p_key TEXT, p_date DATE)
RETURNS DATE
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $fn$
DECLARE
  n INTEGER;
BEGIN
  IF p_key NOT IN ('ramadan_start', 'eid_ul_fitr', 'eid_ul_adha') THEN
    RAISE EXCEPTION 'Not a season that can be declared: %', p_key
      USING HINT = 'Expected ramadan_start, eid_ul_fitr or eid_ul_adha.';
  END IF;

  -- ⚠️ A SANITY WINDOW, NOT A SECURITY CONTROL. The risk here is not an
  -- attacker, it is a thumb: a year typed wrong puts an entire halqa into
  -- Ramadan for twelve months, and the only person who can undo it is the one
  -- who did it. Anything inside a year either way is a decision; anything
  -- outside it is a mistake.
  IF p_date IS NOT NULL
     AND (p_date < CURRENT_DATE - INTERVAL '90 days'
          OR p_date > CURRENT_DATE + INTERVAL '400 days') THEN
    RAISE EXCEPTION 'That date is % — too far away to be this year''s %',
      p_date, replace(p_key, '_', ' ')
      USING HINT = 'Check the year.';
  END IF;

  -- ⚠️ CLEARING BLANKS THE VALUE; IT DOES NOT DELETE THE ROW.
  --
  -- The first draft used DELETE and the rehearsal refused it with 42501 —
  -- `authenticated` holds INSERT, SELECT and UPDATE on `org_settings` and no
  -- DELETE. That is a grant failure, not a policy one, and the right fix is
  -- NOT to grant DELETE: this table also holds `latitude`, `longitude` and
  -- `timezone`, and a DELETE grant would put "silently break prayer times and
  -- the Qibla for the whole organisation" one fat thumb away from a Nazim who
  -- only meant to undo a declaration.
  --
  -- A NULL value reads exactly the same to the client — nothing declared, fall
  -- back to the prediction — and it keeps `updated_by` and `updated_at`, so
  -- there is a record of who withdrew it and when.
  -- ⚠️ BOTH REFUSAL SHAPES ARE CAUGHT, BECAUSE RLS USES BOTH.
  --
  -- A blocked INSERT RAISES (`new row violates row-level security policy`),
  -- while a blocked UPDATE silently writes nothing — so a check for one misses
  -- the other. The raise is caught and reworded; the silent case is caught by
  -- `GET DIAGNOSTICS` below, which is the right tool here and not `IF NOT
  -- FOUND`.
  --
  -- The rewording is not decoration: this message is shown to the person who
  -- tapped, and "new row violates row-level security policy for table
  -- org_settings" tells a Nazim nothing and frightens everybody else.
  BEGIN
    INSERT INTO org_settings (key, value, updated_at, updated_by)
    VALUES (p_key, p_date::TEXT, NOW(), auth.uid())
    ON CONFLICT (key) DO UPDATE
      SET value = EXCLUDED.value,
          updated_at = NOW(),
          updated_by = EXCLUDED.updated_by;
  EXCEPTION WHEN insufficient_privilege OR check_violation THEN
    RAISE EXCEPTION 'Only the Nazim can declare when the season begins.';
  END;

  GET DIAGNOSTICS n = ROW_COUNT;
  IF n = 0 THEN
    RAISE EXCEPTION 'Only the Nazim can declare when the season begins.';
  END IF;

  RETURN p_date;
END
$fn$;

REVOKE ALL ON FUNCTION declare_season(TEXT, DATE) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION declare_season(TEXT, DATE) TO authenticated;

COMMENT ON FUNCTION declare_season(TEXT, DATE) IS
  'Nazim-only. Records the day Ramadan or an Eid actually began, overriding '
  'the Umm al-Qura prediction the app falls back to. NULL clears it.';

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION — rehearsed as a real member and as the real Nazim.
--
-- ⚠️ A GUARD TEST MUST BE SEEN TO FAIL. §3.2 asserts that a plain member is
--    REFUSED. If that block ever stops raising, this whole patch is a member
--    with the power to tell the organisation when to stop fasting.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  v_nazim  UUID;
  v_member UUID;
  v_got    DATE;
  v_msg    TEXT;
  v_pub    BOOLEAN;
BEGIN
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim' LIMIT 1;
  SELECT id INTO v_member FROM profiles WHERE role <> 'nazim'
     AND NOT COALESCE(is_circle_incharge, false) LIMIT 1;

  SELECT EXISTS (SELECT 1 FROM pg_publication_tables
                  WHERE pubname = 'supabase_realtime'
                    AND tablename = 'org_settings') INTO v_pub;
  RAISE NOTICE '%  org_settings is published: %',
    CASE WHEN v_pub THEN 'OK  ' ELSE 'FAIL' END, v_pub;

  -- ── 3.1 the Nazim can declare, and read it back ──────────────────────────
  IF v_nazim IS NULL THEN
    RAISE NOTICE 'SKIP  no nazim in this project to rehearse with';
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_nazim, 'role', 'authenticated')::TEXT, true);
    PERFORM set_config('role', 'authenticated', true);

    v_got := declare_season('ramadan_start', CURRENT_DATE + 30);
    RAISE NOTICE '%  the Nazim declared Ramadan: %',
      CASE WHEN v_got = CURRENT_DATE + 30 THEN 'OK  ' ELSE 'FAIL' END, v_got;

    SELECT value::DATE INTO v_got FROM org_settings WHERE key = 'ramadan_start';
    RAISE NOTICE '%  and it is stored: %',
      CASE WHEN v_got = CURRENT_DATE + 30 THEN 'OK  ' ELSE 'FAIL' END, v_got;

    -- ── 3.3 a typed-wrong year is refused ──────────────────────────────────
    BEGIN
      PERFORM declare_season('ramadan_start', CURRENT_DATE + 900);
      RAISE NOTICE 'FAIL  a date 900 days out was ACCEPTED';
    EXCEPTION WHEN others THEN
      GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
      RAISE NOTICE 'OK    a mistyped year is refused: %', left(v_msg, 52);
    END;

    -- ── 3.4 an unknown key is refused ──────────────────────────────────────
    BEGIN
      PERFORM declare_season('area_name', CURRENT_DATE);
      RAISE NOTICE 'FAIL  an arbitrary org_settings key was WRITABLE';
    EXCEPTION WHEN others THEN
      GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
      RAISE NOTICE 'OK    only the three season keys are accepted';
    END;

    -- ── 3.5 clearing falls back, WITHOUT needing a DELETE grant ────────────
    PERFORM declare_season('ramadan_start', NULL);
    RAISE NOTICE '%  clearing blanks the override (row kept, value NULL)',
      CASE WHEN EXISTS (SELECT 1 FROM org_settings
                         WHERE key = 'ramadan_start' AND value IS NULL)
           THEN 'OK  ' ELSE 'FAIL' END;

    -- And the thing that must NOT have become possible along the way.
    BEGIN
      DELETE FROM org_settings WHERE key = 'latitude';
      RAISE NOTICE 'FAIL  THE NAZIM CAN DELETE latitude — prayer times are '
                   'one thumb from being silently wrong';
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE NOTICE 'OK    no DELETE grant: latitude cannot be removed';
    END;
  END IF;

  -- ── 3.2 A PLAIN MEMBER CANNOT ───────────────────────────────────────────
  IF v_member IS NULL THEN
    RAISE NOTICE 'SKIP  no plain member to rehearse the refusal with';
  ELSE
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_member, 'role', 'authenticated')::TEXT, true);
    PERFORM set_config('role', 'authenticated', true);

    BEGIN
      PERFORM declare_season('ramadan_start', CURRENT_DATE + 30);
      RAISE NOTICE 'FAIL  A MEMBER DECLARED RAMADAN FOR THE WHOLE HALQA';
    EXCEPTION WHEN others THEN
      GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
      RAISE NOTICE 'OK    a member is refused: %', left(v_msg, 48);
    END;
  END IF;

  PERFORM set_config('role', 'postgres', true);
  PERFORM set_config('request.jwt.claims', NULL, true);

  -- Nothing this patch rehearsed is left behind.
  DELETE FROM org_settings
   WHERE key IN ('ramadan_start', 'eid_ul_fitr', 'eid_ul_adha');
  RAISE NOTICE 'OK    rehearsal cleaned up; no season is declared';
END
$v$;

COMMIT;
