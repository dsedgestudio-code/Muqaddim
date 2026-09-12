-- 183 — A SEALED ROW WITH NO HALQA IS A ROW NOBODY WILL EVER SEE.
--
-- ── THE DEFECT CLASS, FOR THE THIRD TIME ───────────────────────────────────
--
-- Forty-three tables carry `halqa_id` and a RESTRICTIVE `halqa_seal` whose
-- USING clause is `can_see_halqa(halqa_id)`. NULL is not equal to anything, so
-- a row written without a halqa is refused to every human being — including
-- the Nazim — forever. Nothing errors. Nothing logs. The row simply is not
-- there, and every count that reads the table is quietly short.
--
-- Forty-two of those tables default the column to `my_halqa_id()`, which reads
-- `auth.uid()`. That is NULL whenever the writer has no session: a migration, a
-- SQL-editor fix, an admin tool, a request made with an expired token. It is
-- also the WRONG halqa whenever a SECURITY DEFINER function writes a row on
-- behalf of somebody else, because the caller and the subject are different
-- people.
--
-- This has now happened three times and been found three times by accident:
--
--   · patch 179 — 18 `org_members` rows, invisible. Every circle roster in the
--     app read empty and the rows sat behind them.
--   · patch 181 — Farooq Zafar's `finance_members` row, invisible. He was
--     missing from his own halqa's finance list.
--   · and the next one, which has not been found yet.
--
-- 179 made `org_members.halqa_id` NOT NULL and stopped there. This finishes
-- the job on every other sealed table, so the next occurrence is an error
-- somebody reads instead of a row nobody finds.
--
-- ── ONE TABLE IS DELIBERATELY LEFT ALONE ───────────────────────────────────
--
-- ⚠️ `profiles.halqa_id` STAYS NULLABLE, AND IT IS THE ONLY ONE THAT MAY.
-- It is the single table with no default, because a brand-new account
-- genuinely has no halqa: `handle_new_user` inserts the row at sign-up and
-- `choose_halqa()` fills the column afterwards. Making it NOT NULL would make
-- registration itself impossible. It is also the one table where a NULL is not
-- a ghost — `profiles.halqa_seal` is `can_see_halqa(halqa_id) OR id =
-- auth.uid()`, so an unplaced person can still read their own row and reach
-- the halqa picker.
--
-- ⚠️ RUN 181 FIRST. This patch refuses to apply while any row still has a NULL
-- halqa, which is correct — and `finance_members` has one until 181 repairs
-- it.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 EVERY SEALED TABLE BUT `profiles`
--
-- Driven off the catalogue rather than a hand-written list of forty-one names:
-- a list would be wrong the first time somebody adds a table, and being wrong
-- would look exactly like being right.
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
DECLARE
  r RECORD;
  n BIGINT;
BEGIN
  FOR r IN
    SELECT c.relname AS t
      FROM pg_class c
      JOIN pg_namespace ns ON ns.oid = c.relnamespace
      JOIN pg_attribute a ON a.attrelid = c.oid
                         AND a.attname = 'halqa_id'
                         AND a.attnum > 0
                         AND NOT a.attisdropped
                         AND NOT a.attnotnull
     WHERE ns.nspname = 'public'
       AND c.relkind = 'r'
       AND c.relname <> 'profiles'
     ORDER BY c.relname
  LOOP
    -- Said out loud before it is enforced, so a failure names the table that
    -- still holds ghosts rather than only the constraint that refused.
    EXECUTE format('SELECT count(*) FROM %I WHERE halqa_id IS NULL', r.t)
      INTO n;

    IF n > 0 THEN
      RAISE EXCEPTION
        '% still holds % row(s) with no halqa — repair them before sealing '
        'the column (see patches 179 and 181 for the shape of the repair)',
        r.t, n;
    END IF;

    EXECUTE format('ALTER TABLE %I ALTER COLUMN halqa_id SET NOT NULL', r.t);
    RAISE NOTICE 'INFO §1 sealed %', r.t;
  END LOOP;
END $$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_open  BIGINT;
  n_total BIGINT;
  v_ok    BOOLEAN;
  v_msg   TEXT;
BEGIN
  SELECT count(*) FILTER (WHERE NOT a.attnotnull), count(*)
    INTO n_open, n_total
    FROM pg_class c
    JOIN pg_namespace ns ON ns.oid = c.relnamespace
    JOIN pg_attribute a ON a.attrelid = c.oid AND a.attname = 'halqa_id'
                       AND a.attnum > 0 AND NOT a.attisdropped
   WHERE ns.nspname = 'public' AND c.relkind = 'r';

  -- One remaining nullable column, and it must be `profiles`.
  RAISE NOTICE '%  §1 sealed tables still accepting a null halqa: % of %',
    CASE WHEN n_open = 1 THEN 'OK  ' ELSE 'FAIL' END, n_open, n_total;

  SELECT NOT a.attnotnull INTO v_ok
    FROM pg_attribute a
   WHERE a.attrelid = 'public.profiles'::regclass AND a.attname = 'halqa_id';
  RAISE NOTICE '%  §1 and the one left open is profiles, so a new account can '
               'still register: %',
    CASE WHEN v_ok THEN 'OK  ' ELSE 'FAIL' END, v_ok;

  -- ── §2 THE GHOST NOW FAILS LOUDLY ───────────────────────────────────────
  -- ⚠️ THIS IS THE WHOLE POINT OF THE PATCH, SO IT IS EXERCISED, NOT ASSERTED.
  -- A session-less insert is exactly what produced all three incidents. It
  -- must now raise rather than write a row nobody can read.
  BEGIN
    INSERT INTO pockets (circle_id, name)
    VALUES ((SELECT id FROM circles LIMIT 1), 'GHOST REHEARSAL');
    RAISE NOTICE 'FAIL §2 a session-less insert still wrote an invisible row';
  EXCEPTION WHEN not_null_violation THEN
    RAISE NOTICE 'OK    §2 a session-less insert now fails loudly instead of '
                 'writing a row nobody can see';
  WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'INFO  §2 refused for another reason first: %', v_msg;
  END;

  -- ── §3 AND REGISTRATION IS UNAFFECTED ───────────────────────────────────
  -- The one thing this patch could plausibly break: `handle_new_user` inserts
  -- a profile with no halqa at sign-up, and `choose_halqa()` fills it in
  -- afterwards. If `profiles.halqa_id` had been swept up with the other forty
  -- one, nobody could ever sign up again.
  --
  -- ⚠️ TESTED BY CLEARING THE COLUMN, NOT BY INSERTING A NEW ROW. `profiles.id`
  -- is a foreign key to `auth.users`, so a rehearsal insert with an invented
  -- id fails on the FK and reports "registration is broken" when nothing of
  -- the sort is true — which is exactly what the first draft of this block
  -- did. Setting an existing profile's halqa to NULL asks the real question:
  -- does this column still accept one.
  BEGIN
    PERFORM set_config('muqaddim.privileged_op', 'on', true);
    UPDATE profiles SET halqa_id = NULL
     WHERE id = (SELECT id FROM profiles LIMIT 1);
    PERFORM set_config('muqaddim.privileged_op', 'off', true);
    RAISE NOTICE 'OK    §3 profiles still accepts a null halqa, so a new '
                 'account can still register and pick one';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    RAISE NOTICE 'FAIL  §3 registration is broken by this patch: %', v_msg;
  END;

  RAISE EXCEPTION 'rollback the rehearsal';
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the rehearsal' THEN
    RAISE NOTICE 'FAIL §2 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
