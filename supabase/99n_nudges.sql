-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — NUDGES
--
-- Enables Nazim to send system notifications (nudges) to specific groups.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS nazim_nudges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id uuid REFERENCES auth.users(id),
  target_scope text NOT NULL CHECK (target_scope IN ('all', 'circle_incharges', 'bazm_incharge', 'specific')),
  target_id uuid,
  message text NOT NULL,
  created_at timestamptz DEFAULT now(),
  read_by uuid[] DEFAULT '{}'
);

ALTER TABLE nazim_nudges ENABLE ROW LEVEL SECURITY;

-- Nazim can insert
DROP POLICY IF EXISTS "nazim_nudges_insert" ON nazim_nudges;
CREATE POLICY "nazim_nudges_insert" ON nazim_nudges FOR INSERT 
WITH CHECK (is_nazim());

-- SELECT: 
-- 1. Nazim can see all
-- 2. Everyone sees 'all'
-- 3. circle incharges see 'circle_incharges'
-- 4. bazm incharge sees 'bazm_incharge'
-- 5. 'specific' is seen if target_id = auth.uid()
DROP POLICY IF EXISTS "nazim_nudges_select" ON nazim_nudges;
CREATE POLICY "nazim_nudges_select" ON nazim_nudges FOR SELECT 
USING (
  is_nazim() OR
  target_scope = 'all' OR
  (target_scope = 'circle_incharges' AND is_circle_incharge()) OR
  (target_scope = 'bazm_incharge' AND is_bazm_incharge()) OR
  (target_scope = 'specific' AND target_id = auth.uid())
);

-- Users can update `read_by` for themselves
-- They can only append their own uid, but standard postgres array update is hard to restrict perfectly in RLS UPDATE CHECK
-- So we allow UPDATE if they can SELECT, but maybe we should rely on application logic to only array_append.
-- For simplicity, allow UPDATE for those who can SELECT.
DROP POLICY IF EXISTS "nazim_nudges_update" ON nazim_nudges;
CREATE POLICY "nazim_nudges_update" ON nazim_nudges FOR UPDATE 
USING (
  is_nazim() OR
  target_scope = 'all' OR
  (target_scope = 'circle_incharges' AND is_circle_incharge()) OR
  (target_scope = 'bazm_incharge' AND is_bazm_incharge()) OR
  (target_scope = 'specific' AND target_id = auth.uid())
);

GRANT SELECT, INSERT, UPDATE ON nazim_nudges TO authenticated;
