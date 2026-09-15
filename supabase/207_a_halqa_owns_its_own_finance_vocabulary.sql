-- 207 — A HALQA OWNS ITS OWN FINANCE VOCABULARY, AND IS BORN WITH ONE.
--
-- ── ⚠️ WHAT IS WRONG TODAY ────────────────────────────────────────────────
--
-- `expense_categories` (13 rows) and `donation_types` (3 rows) are the
-- vocabularies every expense and donation is filed against. Measured live:
--
--     expense_categories  halqa_id: no  halqa_seal: NO  UNIQUE (name)
--     donation_types      halqa_id: no  halqa_seal: NO  UNIQUE (name)
--     both write policies: bare is_nazim()
--
-- `is_nazim()` is true for any active Nazim of any halqa, so the second
-- halqa's Nazim can rename the first halqa's categories — and renaming a
-- category changes what every other halqa's past expenses are filed under,
-- with no warning and no audit row. The global `UNIQUE (name)` also means two
-- halqas cannot both have a category called "Transport", which is not a rule
-- anybody chose.
--
-- Owner's decision: each halqa owns its own list, starting from the same
-- thirteen and three. The rest of finance is already per halqa — aanat, funds,
-- expenses and collections all carry a halqa_id — so this makes the vocabulary
-- agree with the ledger it describes.
--
-- ⚠️ SAFE TO SPLIT, AND THAT WAS CHECKED. `expenses.category` is TEXT, not a
-- foreign key, and nothing else references `expense_categories` at all. Only
-- `donations.donation_type_id` references `donation_types`, and `donations` is
-- superseded by the five collection tables. So no row needs renumbering: the
-- existing rows are simply assigned to the halqa that has been using them.
--
-- ── ⚠️ AND ONE BUG 206 LEFT BEHIND ────────────────────────────────────────
--
-- `found_halqa()` reads
--
--     (SELECT value FROM org_settings WHERE key = 'area_name')
--
-- as a scalar. Before 206 there was exactly one such row; there is now one PER
-- HALQA, so that subquery can return several and raise 21000 — "more than one
-- row returned by a subquery used as an expression".
--
-- ⚠️ IT IS NOT REACHABLE TODAY, AND THE PROBE IS WHAT ESTABLISHED THAT. This
-- patch first claimed founding the third halqa would fail outright. Run
-- without the patch, it did not: the whole branch sits behind
-- `IF v_ilaqa IS NULL`, and `Ilaqa 1` has existed since patch 202, so the line
-- never executes. The bug is real and dead — it wakes up only on a database
-- with no ilaqa, which is any fresh install and any future reseed.
--
-- Fixed anyway, because a latent 21000 on the founding path is not worth
-- carrying, but recorded honestly: this is defence, not a repair.
--
-- Idempotent. Safe to re-run.


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE COLUMN, THE BACKFILL, AND THE UNIQUENESS THAT FOLLOWS IT
-- ═══════════════════════════════════════════════════════════════════════════

DO $split$
DECLARE
  t     TEXT;
  v_own UUID := (SELECT id FROM halqas ORDER BY created_at LIMIT 1);
BEGIN
  IF v_own IS NULL THEN
    RAISE EXCEPTION 'FAIL  §1 there is no halqa to assign the existing lists to';
  END IF;

  FOREACH t IN ARRAY ARRAY['expense_categories', 'donation_types'] LOOP
    -- ⚠️ DEFAULT my_halqa_id() SO THE CLIENT NEED NOT CHANGE. Every write to
    -- these tables comes from a Nazim with a session. Nothing here is written
    -- by pg_cron — which is the trap 204 was about, and the reason the seeding
    -- in §3 names the column explicitly instead of leaning on this.
    EXECUTE format(
      'ALTER TABLE %I ADD COLUMN IF NOT EXISTS halqa_id uuid
         REFERENCES halqas(id) DEFAULT my_halqa_id()', t);
    EXECUTE format('UPDATE %I SET halqa_id = $1 WHERE halqa_id IS NULL', t)
      USING v_own;
    EXECUTE format('ALTER TABLE %I ALTER COLUMN halqa_id SET NOT NULL', t);

    -- The global UNIQUE (name) has to go: two halqas may both have a
    -- "Transport". Uniqueness is per halqa from here.
    EXECUTE format('ALTER TABLE %I DROP CONSTRAINT IF EXISTS %I', t, t || '_name_key');
    EXECUTE format('DROP INDEX IF EXISTS %I', t || '_halqa_name');
    EXECUTE format('CREATE UNIQUE INDEX %I ON %I (halqa_id, lower(name))',
                   t || '_halqa_name', t);

    -- The seal, exactly as every other tenant table has it.
    EXECUTE format('DROP POLICY IF EXISTS halqa_seal ON %I', t);
    EXECUTE format(
      'CREATE POLICY halqa_seal ON %I AS RESTRICTIVE FOR ALL TO authenticated
         USING (can_see_halqa(halqa_id)) WITH CHECK (can_see_halqa(halqa_id))', t);

    RAISE NOTICE 'OK    §1 % is per halqa, sealed, unique per (halqa, name)', t;
  END LOOP;
END;
$split$;

-- ⚠️ CASE-INSENSITIVE UNIQUENESS, WHICH THE OLD CONSTRAINT WAS NOT.
-- `found_halqa` already refuses "paposh" beside "Paposh" for the same reason:
-- these names go in a picker, and two entries a person reads as identical is a
-- trap rather than a choice.
COMMENT ON INDEX expense_categories_halqa_name IS
  'One name per halqa, compared case-insensitively.';


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  WRITES ARE THE NAZIM'S, AND ONLY OVER HIS OWN LIST
-- ═══════════════════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS expense_categories_write ON expense_categories;
CREATE POLICY expense_categories_write ON expense_categories
  FOR ALL TO authenticated
  USING      (is_nazim() AND halqa_id = my_halqa_id())
  WITH CHECK (is_nazim() AND halqa_id = my_halqa_id());

DROP POLICY IF EXISTS dtype_write_nazim  ON donation_types;
DROP POLICY IF EXISTS dtype_update_nazim ON donation_types;
DROP POLICY IF EXISTS donation_types_write ON donation_types;
CREATE POLICY donation_types_write ON donation_types
  FOR ALL TO authenticated
  USING      (is_nazim() AND halqa_id = my_halqa_id())
  WITH CHECK (is_nazim() AND halqa_id = my_halqa_id());


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  A NEW HALQA IS BORN WITH A VOCABULARY
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.seed_halqa_config(p_halqa uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF p_halqa IS NULL THEN RETURN; END IF;

  -- ⚠️ A FIXED LIST, NOT A COPY OF ANOTHER HALQA'S. Copying the founding
  -- halqa would make every new halqa inherit whatever Paposh had renamed or
  -- retired that week, so two halqas founded a month apart would start
  -- differently for no reason anybody chose. These are the thirteen and the
  -- three the organisation started with.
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
END;
$function$;

REVOKE ALL ON FUNCTION public.seed_halqa_config(uuid) FROM PUBLIC, anon, authenticated;


-- `found_halqa`, with the 21000 fixed and the seeding added. Reproduced from
-- `pg_get_functiondef` on the live database, not from the patch that made it.
CREATE OR REPLACE FUNCTION public.found_halqa(p_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_name  TEXT := NULLIF(BTRIM(p_name), '');
  v_halqa UUID;
  v_ilaqa UUID;
BEGIN
  IF v_name IS NULL THEN
    RAISE EXCEPTION 'A halqa needs a name' USING ERRCODE = '22023';
  END IF;
  IF length(v_name) > 60 THEN
    RAISE EXCEPTION 'That name is too long' USING ERRCODE = '22023';
  END IF;
  -- ⚠️ CASE-INSENSITIVE, THOUGH THE UNIQUE CONSTRAINT IS NOT. The names go
  -- into a picker a stranger uses to find his own halqa; "Paposh" and
  -- "paposh" sitting next to each other there is a trap, not a choice.
  IF EXISTS (SELECT 1 FROM halqas WHERE lower(name) = lower(v_name)) THEN
    RAISE EXCEPTION 'A halqa called % already exists', v_name
      USING ERRCODE = '23505';
  END IF;

  INSERT INTO halqas (name) VALUES (v_name) RETURNING id INTO v_halqa;

  -- ⚠️ 207: SEEDED BEFORE ANYTHING ELSE CAN NEED IT. A halqa whose finance
  -- vocabulary is empty cannot record its first expense, and the first thing
  -- a new halqa does is spend money.
  PERFORM seed_halqa_config(v_halqa);

  -- The region comes into being with the second halqa.
  IF (SELECT COUNT(*) FROM halqas) >= 2 THEN
    SELECT id INTO v_ilaqa FROM ilaqas ORDER BY created_at LIMIT 1;
    IF v_ilaqa IS NULL THEN
      -- ⚠️ 207: `ORDER BY ... LIMIT 1`, BECAUSE 206 MADE THIS ROW PER HALQA.
      -- As a bare scalar subquery this can raise 21000 once two halqas have
      -- named themselves. Unreachable while an ilaqa exists — this whole
      -- branch is behind `IF v_ilaqa IS NULL` and `Ilaqa 1` has been there
      -- since 202 — so it is latent rather than live, and it wakes on any
      -- database founded from scratch. 206 fixed the same shape in
      -- `is_ramadan()`, where it was reachable, and missed this one.
      INSERT INTO ilaqas (name)
      VALUES (COALESCE(NULLIF((SELECT value FROM org_settings
                                WHERE key = 'area_name'
                                ORDER BY halqa_id NULLS FIRST
                                LIMIT 1), ''), 'Ilaqa'))
      RETURNING id INTO v_ilaqa;
    END IF;
    UPDATE halqas SET ilaqa_id = v_ilaqa WHERE ilaqa_id IS NULL;
  END IF;

  RETURN v_halqa;
END;
$function$;


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

DO $verify$
DECLARE
  t   TEXT;
  v_n INT;
BEGIN
  FOREACH t IN ARRAY ARRAY['expense_categories', 'donation_types'] LOOP
    EXECUTE format('SELECT count(*) FROM %I WHERE halqa_id IS NULL', t) INTO v_n;
    IF v_n <> 0 THEN
      RAISE EXCEPTION 'FAIL  §4 % has % row(s) belonging to no halqa', t, v_n;
    END IF;

    SELECT count(*) INTO v_n FROM pg_policies
     WHERE schemaname='public' AND tablename=t
       AND policyname='halqa_seal' AND permissive='RESTRICTIVE';
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'FAIL  §4 % has no restrictive halqa_seal', t;
    END IF;

    SELECT count(*) INTO v_n FROM pg_constraint
     WHERE conrelid = t::regclass AND contype='u'
       AND pg_get_constraintdef(oid) = 'UNIQUE (name)';
    IF v_n <> 0 THEN
      RAISE EXCEPTION 'FAIL  §4 % still has a global UNIQUE (name)', t;
    END IF;
  END LOOP;
  RAISE NOTICE 'OK    §4 both vocabularies are per halqa, sealed, and no '
               'longer globally unique by name';

  -- ⚠️ THE SUBQUERY THAT WOULD HAVE BROKEN THE THIRD HALQA.
  IF position('ORDER BY halqa_id NULLS FIRST' in
              (SELECT prosrc FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
                WHERE n.nspname='public' AND p.proname='found_halqa')) = 0 THEN
    RAISE EXCEPTION 'FAIL  §4 found_halqa still reads area_name as a bare '
                    'scalar subquery and will raise 21000 on the third halqa';
  END IF;
  RAISE NOTICE 'OK    §4 found_halqa survives more than one area_name';

  IF position('seed_halqa_config' in
              (SELECT prosrc FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
                WHERE n.nspname='public' AND p.proname='found_halqa')) = 0 THEN
    RAISE EXCEPTION 'FAIL  §4 a new halqa is founded with no finance vocabulary';
  END IF;
  RAISE NOTICE 'OK    §4 a new halqa is seeded at founding';
END;
$verify$;
