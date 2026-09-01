-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 114: THE ORG WALL, AND A LOOK OVER THE OTHER CIRCLES
-- ═══════════════════════════════════════════════════════════════════════════
--
--   §1  BUILD_18 item 39 — the Nazim's wall reaches Roufka, not In-Charges
--   §2  BUILD_18 item 29 — the Nazim wants the other circles' walls at a glance
--   §3  Verification
--
-- ═══════════════════════════════════════════════════════════════════════════


-- ── §1. THE ORG WALL IS FOR PEOPLE WHO HOLD SOMETHING ──────────────────────
--
-- `wall_select_org` (99v §4) reads:
--
--     is_nazim() OR EXISTS (SELECT 1 FROM profiles
--       WHERE id = auth.uid() AND role = 'roofka' AND is_active)
--
-- The rank alone. That was a deliberate shortcut — "every In-Charge holds the
-- Roufka rank plus a flag, so the rank alone covers them" — and it is true in
-- one direction only. It also covers the UNASSIGNED Roufka: somebody promoted
-- and holding nothing yet, who is exactly the person `isUnassignedRoofka`
-- exists to name. The owner's report is that the Nazim's noticeboard is
-- reaching them instead of the In-Charges.
--
-- ⚠️ ASSUMPTION, STATED SO IT CAN BE OVERRULED IN ONE LINE. "In-Charges" here
-- is read as EVERYONE HOLDING A RESPONSIBILITY, not only the three scope
-- In-Charges: the Finance Roufka and the Library Roufka each run a department
-- of the Jamiyat, and cutting them out of the org-wide noticeboard would be a
-- second bug wearing the first one's clothes. The only people this removes are
-- Roufkas holding nothing at all. If the owner means the three scope
-- In-Charges strictly, delete the `department` line below.
DROP POLICY IF EXISTS "wall_select_org" ON wall_posts;
CREATE POLICY "wall_select_org" ON wall_posts FOR SELECT
  USING (wall_type = 'org' AND (
    is_nazim() OR EXISTS (
      SELECT 1 FROM profiles
       WHERE id = auth.uid()
         AND is_active
         AND (is_circle_incharge OR is_bazm_incharge OR is_pocket_incharge
              OR department IN ('finance', 'library')))
  ));

-- ⚠️ AND THE FAN-OUT HAS TO MOVE WITH IT. `trigger_wall_notify()` (99v §5)
-- tells `p.role = 'roofka'` about every org post, and its own comment says it
-- matches `wall_select_org`. Left alone it would keep notifying an unassigned
-- Roufka about a post the policy above now refuses to open — a notification
-- leading nowhere, which is worse than silence. The two audiences are one rule
-- and have to be edited together.
--
-- Reproduced verbatim from 99v except for the `org` branch of the WHERE. The
-- whole body is restated because `CREATE OR REPLACE` replaces all of it, so
-- anything left out here would be deleted rather than inherited.
CREATE OR REPLACE FUNCTION trigger_wall_notify() RETURNS TRIGGER AS $$
DECLARE
  v_who   TEXT;
  v_where TEXT;
BEGIN
  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.posted_by;

  IF NEW.wall_type = 'circle' THEN
    SELECT name INTO v_where FROM circles WHERE id = NEW.circle_id;
  ELSIF NEW.wall_type = 'pocket' THEN
    SELECT name INTO v_where FROM pockets WHERE id = NEW.pocket_id;
  ELSE
    v_where := 'Jamiyat';
  END IF;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         COALESCE(v_where, 'Your wall'),
         COALESCE(v_who, 'Your In-Charge') ||
           CASE WHEN NEW.asks_rsvp THEN ' is asking: ' ELSE ' posted: ' END ||
           CASE WHEN length(NEW.content) > 90
                THEN left(NEW.content, 90) || '…'
                ELSE NEW.content END,
         CASE WHEN NEW.asks_rsvp THEN 'wall_rsvp' ELSE 'wall_post' END,
         jsonb_build_object('post_id',    NEW.id,
                            'wall_type',  NEW.wall_type,
                            'asks_rsvp',  NEW.asks_rsvp,
                            'program_id', NEW.program_id)
    FROM profiles p
   WHERE p.is_active
     AND p.id <> NEW.posted_by
     AND ((NEW.wall_type = 'circle' AND p.circle_id = NEW.circle_id)
       OR (NEW.wall_type = 'pocket' AND p.pocket_id = NEW.pocket_id)
       -- Matches `wall_select_org` above: telling somebody about a post they
       -- cannot open is worse than not telling them.
       OR (NEW.wall_type = 'org' AND (
             p.role = 'nazim'
             OR p.is_circle_incharge OR p.is_bazm_incharge OR p.is_pocket_incharge
             OR p.department IN ('finance', 'library'))));

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;


-- ── §2. THE OTHER CIRCLES, AT A GLANCE ─────────────────────────────────────
--
-- The Nazim can already read every circle wall — `wall_select_circle`
-- (00_schema §950) leads with `is_nazim()`. What they cannot do is see them
-- WITHOUT opening each circle in turn, and "is anything happening out there"
-- is a question about all of them at once.
--
-- ⚠️ SECURITY INVOKER, LIKE EVERY OTHER SUMMARY IN THIS APP. A DEFINER
-- function here would hand every caller a digest of every circle's wall no
-- matter what RLS says about them. As an invoker function it is a convenience
-- for whoever may already read those rows and a no-op for everybody else — a
-- Circle In-Charge calling it gets their own circle back, which is correct and
-- needs no separate guard.
--
-- `DISTINCT ON` rather than a window function: one row per circle, newest
-- first, and Postgres can satisfy it straight off the ordering.
CREATE OR REPLACE FUNCTION circle_wall_overview()
RETURNS TABLE (
  circle_id     UUID,
  circle_name   TEXT,
  post_id       UUID,
  content       TEXT,
  author_name   TEXT,
  created_at    TIMESTAMPTZ,
  replies       BIGINT
) AS $$
  SELECT DISTINCT ON (c.id)
         c.id,
         c.name,
         w.id,
         w.content,
         p.full_name,
         w.created_at,
         -- Every circle is listed, including the silent ones: a circle whose
         -- wall has been quiet for a month is the most useful row on this
         -- screen, and a JOIN would drop exactly that row.
         COALESCE((SELECT COUNT(*) FROM wall_post_responses r
                    WHERE r.post_id = w.id), 0)
    FROM circles c
    LEFT JOIN wall_posts w
      ON w.circle_id = c.id AND w.wall_type = 'circle'
    LEFT JOIN profiles p ON p.id = w.posted_by
   ORDER BY c.id, w.created_at DESC NULLS LAST;
$$ LANGUAGE sql SECURITY INVOKER STABLE SET search_path = public, pg_temp;

GRANT EXECUTE ON FUNCTION circle_wall_overview() TO authenticated;


-- ── §3. VERIFICATION ───────────────────────────────────────────────────────

-- The point of §1: rank alone is no longer the test.
SELECT 'org wall is gated on responsibility, not rank' AS check,
       CASE WHEN qual LIKE '%is_circle_incharge%'
             AND qual NOT LIKE '%''roofka''%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename = 'wall_posts'
  AND policyname = 'wall_select_org';

SELECT 'the fan-out matches the policy' AS check,
       CASE WHEN prosrc LIKE '%p.is_circle_incharge%'
             AND prosrc NOT LIKE '%p.role = ''roofka''%'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname = 'trigger_wall_notify';

SELECT 'circle_wall_overview is INVOKER, not DEFINER' AS check,
       CASE WHEN NOT prosecdef THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname = 'circle_wall_overview';

-- One row per circle, silent circles included.
SELECT 'one row per circle' AS check,
       (SELECT COUNT(*) FROM circles) AS circles,
       (SELECT COUNT(*) FROM circle_wall_overview()) AS rows_returned,
       CASE WHEN (SELECT COUNT(*) FROM circles)
               = (SELECT COUNT(*) FROM circle_wall_overview())
            THEN 'OK' ELSE 'FAIL' END AS status;
