-- 206 — SETTINGS BELONG TO A HALQA, EXCEPT THE ONES THAT BELONG TO EVERYONE.
--
-- ── ⚠️ WHAT IS WRONG TODAY ────────────────────────────────────────────────
--
-- `org_settings` is a flat key/value table with no `halqa_id` and no seal, and
-- its write policy is bare `is_nazim()` — which is true for ANY active Nazim of
-- ANY halqa. Measured on the live database:
--
--     org_settings   halqa_id: no   rows: 4   halqa_seal: NO
--     POL org_settings_write [ALL/PERM] is_nazim() | is_nazim()
--
-- So the moment a second halqa exists, its Nazim can rewrite the first one's
-- prayer coordinates. The four live rows are `area_name`, `latitude`,
-- `longitude` and `timezone` — the second and third drive prayer times and the
-- adhan alarm. Karachi and Lahore are a thousand kilometres apart, which is
-- twenty to thirty minutes on Fajr and Maghrib. One shared row means one of
-- those two cities is simply told the wrong time to pray.
--
-- ── ⚠️ AND WHAT IS DELIBERATELY *NOT* WRONG ───────────────────────────────
--
-- The season declarations — `ramadan_start`, `eid_ul_fitr`, `eid_ul_adha` —
-- live in this same table and are SHARED ON PURPOSE. The owner's decision, in
-- his words: these are Islamic events, not local ones, "so it doesn't matter
-- if it is shared, it is good that it is shared, one person just allows it all
-- so it is less cluttered for us."
--
-- That is why this patch does not simply seal the table. A row with a NULL
-- `halqa_id` is a row that belongs to everybody, and the seal below admits it
-- on purpose. `can_see_halqa(NULL)` is FALSE by design (patch 158), so the
-- ordinary `halqa_seal` would have hidden every declaration from everyone.
--
-- ── WHAT CHANGES ──────────────────────────────────────────────────────────
--
--   · `halqa_id` is added, NULL meaning "shared by the whole organisation"
--   · the four location rows move to the founding halqa
--   · the primary key moves off `key` — two halqas both need a `latitude`
--   · reads are sealed: your halqa's rows, plus the shared ones
--   · writes require `is_nazim()` AND the row being yours (or shared)
--   · `is_ramadan()` reads the shared row explicitly rather than by luck
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE COLUMN, AND THE FOUR ROWS THAT ARE NOT SHARED
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE org_settings ADD COLUMN IF NOT EXISTS halqa_id uuid REFERENCES halqas(id);

COMMENT ON COLUMN org_settings.halqa_id IS
  'The halqa this setting belongs to. NULL means the whole organisation — '
  'used only by the season declarations, which are Islamic calendar events '
  'and shared by the owner''s decision. Everything else is per halqa.';

-- ⚠️ THE PRIMARY KEY HAS TO MOVE. It is `key`, so two halqas cannot both hold
-- a `latitude` row. A surrogate id takes over and the real identity becomes
-- (halqa_id, key) — with NULLS NOT DISTINCT so two NULL-halqa rows of the same
-- key collide rather than quietly coexisting, which is what a plain UNIQUE
-- would have allowed. PG 17 here; the clause needs 15 or later.
ALTER TABLE org_settings ADD COLUMN IF NOT EXISTS id uuid DEFAULT gen_random_uuid();
UPDATE org_settings SET id = gen_random_uuid() WHERE id IS NULL;
ALTER TABLE org_settings ALTER COLUMN id SET NOT NULL;

DO $pk$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_constraint
              WHERE conrelid = 'org_settings'::regclass
                AND conname  = 'org_settings_pkey'
                AND pg_get_constraintdef(oid) = 'PRIMARY KEY (key)') THEN
    ALTER TABLE org_settings DROP CONSTRAINT org_settings_pkey;
    ALTER TABLE org_settings ADD  CONSTRAINT org_settings_pkey PRIMARY KEY (id);
    RAISE NOTICE 'OK    §1 primary key moved from (key) to (id)';
  ELSE
    RAISE NOTICE 'SKIP  §1 primary key already moved';
  END IF;
END;
$pk$;

DROP INDEX IF EXISTS org_settings_scope_key;
CREATE UNIQUE INDEX org_settings_scope_key
  ON org_settings (halqa_id, key) NULLS NOT DISTINCT;

-- The four live rows are location, not calendar: they belong to the halqa that
-- has been using them. Guarded so a re-run cannot move a later halqa's rows.
UPDATE org_settings
   SET halqa_id = (SELECT id FROM halqas ORDER BY created_at LIMIT 1)
 WHERE halqa_id IS NULL
   AND key IN ('area_name', 'latitude', 'longitude', 'timezone');


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE SEAL THAT ADMITS A SHARED ROW
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ NOT THE STANDARD `halqa_seal`. That is `can_see_halqa(halqa_id)`, and
-- `can_see_halqa(NULL)` is FALSE by design — so the ordinary seal would hide
-- every season declaration from every reader. This one says the same thing
-- plus "or it belongs to everybody".
DROP POLICY IF EXISTS org_settings_seal ON org_settings;
CREATE POLICY org_settings_seal ON org_settings
  AS RESTRICTIVE FOR ALL TO authenticated
  USING      (halqa_id IS NULL OR can_see_halqa(halqa_id))
  WITH CHECK (halqa_id IS NULL OR can_see_halqa(halqa_id));

DROP POLICY IF EXISTS org_settings_write ON org_settings;
CREATE POLICY org_settings_write ON org_settings
  FOR ALL TO authenticated
  USING      (is_nazim() AND (halqa_id IS NULL OR halqa_id = my_halqa_id()))
  WITH CHECK (is_nazim() AND (halqa_id IS NULL OR halqa_id = my_halqa_id()));

COMMENT ON POLICY org_settings_write ON org_settings IS
  'A Nazim edits his own halqa''s settings, and may declare a season for '
  'everybody — the shared rows are deliberately writable by any Nazim, which '
  'is the owner''s decision that one declaration serves the whole '
  'organisation.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE SHARED ROW, READ ON PURPOSE
-- ═══════════════════════════════════════════════════════════════════════════

-- `is_ramadan()` selected `WHERE key = 'ramadan_start'` and relied on there
-- being exactly one such row in the table. After §1 that is a property of
-- convention rather than of the schema, and a subquery that returns two rows
-- raises 21000 rather than answering wrongly — which would take the season
-- away from the whole app. Named explicitly instead.
CREATE OR REPLACE FUNCTION public.is_ramadan(p_on date DEFAULT CURRENT_DATE)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
  WITH declared AS (
    SELECT NULLIF(btrim(value), '')::DATE AS d
      FROM org_settings
     WHERE key = 'ramadan_start'
       -- 206: the SHARED row. A declaration is organisation-wide.
       AND halqa_id IS NULL
  ),
  win AS (
    SELECT
      COALESCE(
        (SELECT d FROM declared
          WHERE d IS NOT NULL AND abs(d - r.starts_on) <= 45),
        r.starts_on
      ) AS s,
      r.ends_on - r.starts_on AS len
    FROM hijri_ramadan r
    -- Every year whose window could plausibly contain p_on. Two rows at most.
    WHERE p_on BETWEEN r.starts_on - 60 AND r.ends_on + 60
  )
  SELECT COALESCE(bool_or(p_on >= s AND p_on < s + len), false) FROM win;
$function$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  DECLARING A SEASON WRITES A SHARED ROW
-- ═══════════════════════════════════════════════════════════════════════════

-- `declare_season` upserts on `key`, which was the primary key and is not any
-- more. Rewritten by substitution against the LIVE body so none of its
-- validation — the key whitelist, the sanity window, the clearing branch —
-- is retyped and silently altered.
DO $rewrite$
DECLARE
  v_def text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_def
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'declare_season';

  IF v_def IS NULL THEN
    RAISE NOTICE 'SKIP  §4 declare_season does not exist';
  ELSIF position('halqa_id' in v_def) > 0 THEN
    RAISE NOTICE 'SKIP  §4 declare_season already names halqa_id';
  ELSE
    -- Every upsert in that body targets the season keys, which are shared, so
    -- the conflict target becomes the shared-row index rather than the old
    -- primary key.
    v_def := replace(v_def, 'ON CONFLICT (key)', 'ON CONFLICT (halqa_id, key)');
    v_def := replace(v_def, 'INSERT INTO org_settings (key, value',
                            'INSERT INTO org_settings (halqa_id, key, value');
    v_def := replace(v_def, 'VALUES (p_key,', 'VALUES (NULL, p_key,');
    EXECUTE v_def;
    RAISE NOTICE 'OK    §4 declare_season rewritten to write a shared row';
  END IF;
END;
$rewrite$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  v_n INT;
BEGIN
  SELECT count(*) INTO v_n FROM org_settings
   WHERE halqa_id IS NULL AND key IN ('area_name','latitude','longitude','timezone');
  IF v_n <> 0 THEN
    RAISE EXCEPTION 'FAIL  §5 % location row(s) are still shared by every halqa', v_n;
  END IF;
  RAISE NOTICE 'OK    §5 every location setting belongs to a halqa';

  IF NOT EXISTS (SELECT 1 FROM pg_indexes
                  WHERE schemaname='public' AND indexname='org_settings_scope_key') THEN
    RAISE EXCEPTION 'FAIL  §5 the (halqa_id, key) uniqueness is missing';
  END IF;
  RAISE NOTICE 'OK    §5 (halqa_id, key) is unique, NULLS NOT DISTINCT';

  IF NOT EXISTS (SELECT 1 FROM pg_policies
                  WHERE schemaname='public' AND tablename='org_settings'
                    AND policyname='org_settings_seal' AND permissive='RESTRICTIVE') THEN
    RAISE EXCEPTION 'FAIL  §5 org_settings has no restrictive seal';
  END IF;
  RAISE NOTICE 'OK    §5 org_settings is sealed';

  -- ⚠️ THE ONE THAT MATTERS. A shared declaration must survive the seal, or
  -- Ramadan quietly stops arriving for everybody.
  IF (SELECT count(*) FROM org_settings WHERE halqa_id IS NULL) > 0 THEN
    RAISE NOTICE 'OK    §5 % shared row(s) present',
      (SELECT count(*) FROM org_settings WHERE halqa_id IS NULL);
  ELSE
    RAISE NOTICE 'INFO  §5 no shared rows yet — none declared';
  END IF;
END;
$verify$;
