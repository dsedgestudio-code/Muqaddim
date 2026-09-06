-- ═══════════════════════════════════════════════════════════════════════════
-- 141 · THE ORG CAN SAY WHERE IT IS
--
-- Run AFTER 140. IDEMPOTENT. Seeds `org_settings` with the location the app
-- has had hardcoded since it was written, and closes the default ACL on that
-- table. No policy changes — `org_settings_write` already restricts writes to
-- `is_nazim()` and it is correct.
--
-- ── WHY THESE KEYS AND NOT A LONGER LIST ───────────────────────────────────
-- Owner instruction, 2026-09-05: "give them all that they could need and
-- that's all — just the need, not the want." The test applied was whether a
-- value is WRONG for somebody until they can change it:
--
--   area_name  · stamped into every filed PDF and CSV via `orgName`. Already
--                in this table; it simply had no write path in the app.
--   latitude   · prayer times, the qibla compass and the adhan alarm are all
--   longitude    computed for Karachi (24.8607, 67.0011) in `prayer_location
--   timezone     .dart`. For a unit anywhere else every prayer time in the app
--                is wrong, and a wrong prayer time is not a preference.
--
-- Deliberately NOT included, because the app is correct without them and they
-- are tuning rather than truth: streak and badge thresholds, attendance grace
-- periods, library loan length.
--
-- ⚠️ AND NOT THE LEADERBOARD SEASON. `period_index()` derives a 10-day block
-- from day-of-year deterministically, and every sealed snapshot on record was
-- keyed by it. Making it editable would not reconfigure history, it would
-- silently reinterpret it.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE ACL
--
-- ⚠️ THIS TABLE CARRIED THE DEFAULT FULL ACL, WHICH INCLUDES TRUNCATE — and
-- TRUNCATE IS NOT FILTERED BY RLS. `org_settings_write` restricts UPDATE and
-- DELETE to the Nazim and does nothing whatsoever about TRUNCATE, so any
-- holder of the public anon key could empty this table and take the
-- organisation's name and location with it. That is bugv2.md SQL-05, and this
-- closes it for the one table this patch makes writable from the app. The
-- other eighteen are still open and are not this patch's business.
-- ═══════════════════════════════════════════════════════════════════════════

REVOKE ALL ON org_settings FROM PUBLIC, anon, authenticated;
-- Reading is for anyone signed in (`org_settings_select`); writing is narrowed
-- to the Nazim by `org_settings_write`. No DELETE and no TRUNCATE for anyone:
-- the settings screen overwrites values, it never removes keys.
GRANT SELECT, INSERT, UPDATE ON org_settings TO authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2 THE SEED
--
-- The values already compiled into the app, written down. Nothing about the
-- app's behaviour changes on the day this runs — that is the point. A missing
-- key would make the client fall back to its own constant anyway; seeding them
-- means the settings screen opens with the real values in the fields instead
-- of three blanks the Nazim has to guess at.
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO org_settings (key, value) VALUES
  ('latitude',  '24.8607'),
  ('longitude', '67.0011'),
  ('timezone',  'Asia/Karachi')
ON CONFLICT (key) DO NOTHING;

-- `area_name` was seeded long ago; this only guarantees it exists.
INSERT INTO org_settings (key, value) VALUES ('area_name', 'Muqaddim')
ON CONFLICT (key) DO NOTHING;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§1 anon can no longer truncate or delete' AS check,
       CASE WHEN NOT has_table_privilege('anon', 'org_settings', 'TRUNCATE')
             AND NOT has_table_privilege('anon', 'org_settings', 'DELETE')
             AND NOT has_table_privilege('anon', 'org_settings', 'UPDATE')
             AND NOT has_table_privilege('anon', 'org_settings', 'SELECT')
            THEN 'OK' ELSE 'FAIL — anon still holds a write grant' END AS status;

SELECT '§1 authenticated kept exactly what the screen needs' AS check,
       CASE WHEN has_table_privilege('authenticated', 'org_settings', 'SELECT')
             AND has_table_privilege('authenticated', 'org_settings', 'INSERT')
             AND has_table_privilege('authenticated', 'org_settings', 'UPDATE')
             AND NOT has_table_privilege('authenticated', 'org_settings', 'TRUNCATE')
             AND NOT has_table_privilege('authenticated', 'org_settings', 'DELETE')
            THEN 'OK' ELSE 'FAIL' END AS status;

SELECT '§1 the Nazim-only write policy is untouched' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL — policy changed' END AS status
FROM pg_policies
WHERE tablename = 'org_settings' AND policyname = 'org_settings_write'
  AND qual = 'is_nazim()' AND with_check = 'is_nazim()';

SELECT '§2 all four keys present' AS check,
       string_agg(key, ', ' ORDER BY key) AS keys,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM org_settings
WHERE key IN ('area_name', 'latitude', 'longitude', 'timezone');

-- ⚠️ THE SEED MUST MATCH THE CONSTANTS THE APP IS ABOUT TO STOP USING. If
-- these drifted, the day this patch ran would be the day everyone's prayer
-- times moved — which is exactly the kind of change nobody would connect to a
-- settings patch.
SELECT '§2 the seeded location is the one the app had compiled in' AS check,
       CASE WHEN (SELECT value FROM org_settings WHERE key='latitude') = '24.8607'
             AND (SELECT value FROM org_settings WHERE key='longitude') = '67.0011'
             AND (SELECT value FROM org_settings WHERE key='timezone') = 'Asia/Karachi'
            THEN 'OK' ELSE 'FAIL — seeding would move everyone''s prayer times'
       END AS status;
