-- 208 — A TITLE BELONGS TO THE HALQA THAT CONFERS IT.
--
-- ── ⚠️ TWO PROBLEMS, ONE OF THEM SILENT SINCE THE FEATURE SHIPPED ─────────
--
-- 1. `ceremonial_titles` has no `halqa_id`, no seal, a global `UNIQUE (name)`
--    and a write policy of bare `is_nazim()` — true for any Nazim of any
--    halqa. The last table in the audit's over-grant list.
--
-- 2. ⚠️ THE TABLE IS EMPTY. `confer_circle_champion_title()` opens with
--
--        SELECT id INTO v_title_id FROM ceremonial_titles
--         WHERE name = 'Circle Champion';
--        IF v_title_id IS NULL THEN RETURN; END IF;
--
--    and there is no such row, so it has returned early every time it has ever
--    run. The laurel on the circle board and the champion's title are built,
--    wired, audited — and have never once been awarded. Same family as the
--    medals bug in 205: a code path that reports success and does nothing.
--
-- ── ⚠️ AND A THIRD THAT 204 CREATED ───────────────────────────────────────
--
-- `SELECT ... INTO` in plpgsql does NOT raise on multiple rows; it silently
-- takes the first. Once titles are per halqa, that lookup would have handed
-- one halqa's title to another halqa's champion, quietly. The rewrite below
-- joins the title to the winner's own halqa instead of looking one up.
--
-- 204 also made `rank_position = 1` true once PER HALQA rather than once
-- overall, which is correct and is what makes a per-halqa title necessary
-- rather than merely tidy.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE COLUMN, THE SEAL, AND UNIQUENESS PER HALQA
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE ceremonial_titles
  ADD COLUMN IF NOT EXISTS halqa_id uuid REFERENCES halqas(id) DEFAULT my_halqa_id();

-- Empty today, so there is nothing to assign; the guard is here for a re-run
-- against a database where somebody has since added one by hand.
UPDATE ceremonial_titles
   SET halqa_id = (SELECT id FROM halqas ORDER BY created_at LIMIT 1)
 WHERE halqa_id IS NULL;

ALTER TABLE ceremonial_titles ALTER COLUMN halqa_id SET NOT NULL;

ALTER TABLE ceremonial_titles DROP CONSTRAINT IF EXISTS ceremonial_titles_name_key;
DROP INDEX IF EXISTS ceremonial_titles_halqa_name;
CREATE UNIQUE INDEX ceremonial_titles_halqa_name
  ON ceremonial_titles (halqa_id, lower(name));

DROP POLICY IF EXISTS halqa_seal ON ceremonial_titles;
CREATE POLICY halqa_seal ON ceremonial_titles
  AS RESTRICTIVE FOR ALL TO authenticated
  USING (can_see_halqa(halqa_id)) WITH CHECK (can_see_halqa(halqa_id));

DROP POLICY IF EXISTS titles_write ON ceremonial_titles;
CREATE POLICY titles_write ON ceremonial_titles
  FOR ALL TO authenticated
  USING      (is_nazim() AND halqa_id = my_halqa_id())
  WITH CHECK (is_nazim() AND halqa_id = my_halqa_id());


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  THE TITLE THAT WAS NEVER THERE
-- ═══════════════════════════════════════════════════════════════════════════

-- ⚠️ THE NAME IS LOAD-BEARING. `confer_circle_champion_title()` finds this row
-- by the literal string 'Circle Champion'. Renaming it here, or in the app,
-- silently turns the feature back off.
INSERT INTO ceremonial_titles (halqa_id, name, description, is_custom)
SELECT h.id, 'Circle Champion',
       'Led the halqa''s circle board at the close of the year.', FALSE
  FROM halqas h
 WHERE h.is_active
   AND NOT EXISTS (SELECT 1 FROM ceremonial_titles t
                    WHERE t.halqa_id = h.id AND lower(t.name) = 'circle champion');

-- And every halqa founded from here gets it at birth, beside its finance
-- vocabulary. `seed_halqa_config` is reproduced from 207 with this appended;
-- halqa_id is NAMED in both inserts for the reason 207 gives.
CREATE OR REPLACE FUNCTION public.seed_halqa_config(p_halqa uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF p_halqa IS NULL THEN RETURN; END IF;

  -- ⚠️ A FIXED LIST, NOT A COPY OF ANOTHER HALQA'S. Copying the founding
  -- halqa would make every new halqa inherit whatever Paposh had renamed or
  -- retired that week, so two halqas founded a month apart would start
  -- differently for no reason anybody chose.
  --
  -- ⚠️ halqa_id IS NAMED, not left to the column default. The default is
  -- my_halqa_id(), and this runs inside `found_halqa` where the caller's own
  -- halqa is not the one being seeded — and may be NULL entirely. That is the
  -- 204 mistake, and naming the column is how it is not repeated.
  INSERT INTO expense_categories (halqa_id, name, is_active)
  SELECT p_halqa, n, TRUE
    FROM unnest(ARRAY[
      'Asset', 'Bazm e Saathi', 'Credit Fund', 'Dawati Program',
      'Entertainment', 'Event', 'Markaz', 'Others', 'Sport', 'Stationary',
      'Tarbiati Program', 'Transport', 'Utility']) AS n
   ON CONFLICT DO NOTHING;

  INSERT INTO donation_types (halqa_id, name, description, sort_order, is_active)
  VALUES
    (p_halqa, 'General Donation', 'General voluntary donations', 1, TRUE),
    (p_halqa, 'Zakat',            'Obligatory annual almsgiving', 2, TRUE),
    (p_halqa, 'Amanat',           'Funds held in trust',          3, TRUE)
   ON CONFLICT DO NOTHING;

  -- 208: without this row the champion's title cannot be conferred at all.
  INSERT INTO ceremonial_titles (halqa_id, name, description, is_custom)
  VALUES (p_halqa, 'Circle Champion',
          'Led the halqa''s circle board at the close of the year.', FALSE)
   ON CONFLICT DO NOTHING;
END;
$function$;

REVOKE ALL ON FUNCTION public.seed_halqa_config(uuid) FROM PUBLIC, anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  CONFERRING IT TO THE RIGHT CHAMPION
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.confer_circle_champion_title(p_year integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_season UUID;
BEGIN
  -- ⚠️ THE SINGLE TITLE LOOKUP IS GONE. It was
  --     SELECT id INTO v_title_id FROM ceremonial_titles WHERE name = '...'
  -- and `SELECT INTO` does not raise on multiple rows — it takes the first.
  -- With one title per halqa that hands halqa A's title to halqa B's champion,
  -- silently. The title is joined to the winner's own halqa below instead.

  -- The LAST season of p_year on the circle board, by period_index — not
  -- closed_at, same ordering 118/123 already use for `v_prev`, since a
  -- backfilled season's closed_at need not match the period it represents.
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = p_year
   ORDER BY opens_on DESC LIMIT 1;

  IF v_season IS NULL THEN RETURN; END IF;

  -- NEW IN 145: the circle's own record, for the laurel on the board.
  -- ⚠️ ONE PER HALQA NOW. Since 204 `rank_position = 1` is true once per
  -- halqa, so this crowns every halqa's champion rather than one circle in the
  -- whole country.
  --
  -- ⚠️ halqa_id NAMED HERE TOO. `circle_crowns.halqa_id` is NOT NULL DEFAULT
  -- my_halqa_id(), and this runs under pg_cron with no session. It never
  -- surfaced before because the function returned early on the missing title
  -- row — the dry run for this patch is what exposed it, the moment the title
  -- existed and execution reached this line for the first time.
  INSERT INTO circle_crowns (circle_id, year, halqa_id)
  SELECT ls.entity_id, p_year, ls.halqa_id
    FROM leaderboard_standings ls
   WHERE ls.season_id = v_season AND ls.board = 'circle'
     AND ls.is_ranked AND ls.rank_position = 1
  ON CONFLICT (circle_id, year) DO NOTHING;

  WITH winners AS (
    SELECT ic.id AS profile_id, c.halqa_id, t.id AS title_id
    FROM leaderboard_standings ls
    JOIN circles c ON c.id = ls.entity_id
    -- 208: the title belonging to the WINNER'S halqa, joined rather than
    -- looked up. A halqa with no such row confers nothing, which is the same
    -- behaviour the old early return gave, but per halqa instead of globally.
    JOIN ceremonial_titles t
      ON t.halqa_id = c.halqa_id AND lower(t.name) = 'circle champion'
    JOIN LATERAL (
      SELECT p.id FROM profiles p
       WHERE p.circle_id = c.id AND p.is_circle_incharge
       ORDER BY p.created_at, p.id LIMIT 1
    ) ic ON TRUE
    WHERE ls.season_id = v_season
      AND ls.board = 'circle'
      AND ls.is_ranked
      AND ls.rank_position = 1
  ),
  conferred AS (
    -- ⚠️ halqa_id NAMED. This runs from the year-boundary branch of
    -- `leaderboard_build_snapshot()`, which pg_cron calls with no JWT — so the
    -- column default `my_halqa_id()` would be NULL and the whole nightly job
    -- would abort. Exactly the defect 204 fixed one table over.
    INSERT INTO member_title_assignments
      (title_id, entity_type, entity_id, assigned_by, halqa_id)
    SELECT w.title_id, 'profile', w.profile_id, w.profile_id, w.halqa_id
    FROM winners w
    ON CONFLICT (title_id, entity_type, entity_id) DO NOTHING
    RETURNING id, entity_id
  )
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  SELECT c.entity_id, COALESCE(p.full_name, 'unknown'), 'champion_title_conferred',
         'member_title_assignments', c.id,
         jsonb_build_object(
           'title',   'Circle Champion',
           'year',    p_year,
           'profile', c.entity_id,
           'method',  'confer_circle_champion_title() — automatic, no human actor; ' ||
                      'assigned_by is the champion themselves, same precedent as ' ||
                      'promote_user_to_nazim() in 117')
    FROM conferred c
    JOIN profiles p ON p.id = c.entity_id;
END;
$function$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE v_n INT; v_src TEXT;
BEGIN
  SELECT count(*) INTO v_n FROM pg_policies
   WHERE schemaname='public' AND tablename='ceremonial_titles'
     AND policyname='halqa_seal' AND permissive='RESTRICTIVE';
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'FAIL  §4 ceremonial_titles has no restrictive seal';
  END IF;

  SELECT count(*) INTO v_n FROM halqas h
   WHERE h.is_active
     AND NOT EXISTS (SELECT 1 FROM ceremonial_titles t
                      WHERE t.halqa_id = h.id AND lower(t.name)='circle champion');
  IF v_n <> 0 THEN
    RAISE EXCEPTION 'FAIL  §4 % active halqa(s) cannot confer a champion title', v_n;
  END IF;
  RAISE NOTICE 'OK    §4 every active halqa owns a Circle Champion title';

  SELECT regexp_replace(prosrc,'--[^'||chr(10)||']*','','g') INTO v_src
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='confer_circle_champion_title';
  IF position('INTO v_title_id' in v_src) > 0 THEN
    RAISE EXCEPTION 'FAIL  §4 the single-title lookup is back — it takes the '
                    'first row silently and crosses halqas';
  END IF;
  IF position('assigned_by, halqa_id' in v_src) = 0 THEN
    RAISE EXCEPTION 'FAIL  §4 the assignment does not name halqa_id and will '
                    'take my_halqa_id() — NULL under pg_cron';
  END IF;
  RAISE NOTICE 'OK    §4 the title is joined per halqa and halqa_id is named';
END;
$verify$;
