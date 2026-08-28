-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — ORG SETTINGS
--
-- Global configuration accessible by all authenticated users, managed by Nazim.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS org_settings (
  key text PRIMARY KEY,
  value text,
  updated_at timestamptz DEFAULT now(),
  updated_by uuid REFERENCES auth.users(id)
);

INSERT INTO org_settings (key, value) VALUES ('area_name', 'Muqaddim')
ON CONFLICT (key) DO NOTHING;

ALTER TABLE org_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "org_settings_select" ON org_settings;
CREATE POLICY "org_settings_select" ON org_settings FOR SELECT
USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "org_settings_write" ON org_settings;
CREATE POLICY "org_settings_write" ON org_settings FOR ALL
USING (is_nazim()) WITH CHECK (is_nazim());

GRANT SELECT, INSERT, UPDATE, DELETE ON org_settings TO authenticated;
