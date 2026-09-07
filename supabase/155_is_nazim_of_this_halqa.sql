-- 155 — STAGE 1c: the seal. `is_nazim()` becomes `is_nazim_of(halqa_id)`.
--
-- Run AFTER 154. IDEMPOTENT. See HALQA.md.
--
-- ── THIS IS THE PATCH THE WHOLE PROJECT IS ABOUT ────────────────────────────
--
-- 79 policies across 42 tables use `is_nazim()` as a bypass. It asks "do I
-- hold the rank" and is true for EVERY Nazim in the region, so each of those
-- policies currently means "the Nazim sees everything, because there is only
-- one". The instant a second halqa exists they all mean "either Nazim sees
-- everything", and the seal never existed.
--
-- `is_nazim_of(halqa_id)` asks "do I run THIS halqa" — the question those
-- policies were always trying to ask and could not, because there was only
-- ever one answer.
--
-- ── ⚠️ THE PREDICATES ARE REWRITTEN, NEVER RETYPED ──────────────────────────
--
-- Each policy's existing `qual` and `with_check` are read out of `pg_policies`
-- and only the token `is_nazim()` is substituted. Everything else survives
-- character for character.
--
-- This is not fastidiousness. Patch 151 tightened three nudge policies and a
-- first draft that retyped them from a summary silently lost four of eleven
-- branches — which would have locked recipients out of their own nudges while
-- fixing a leak. Across 79 policies, hand-rewriting would lose something and
-- the loss would look like a permissions bug months later.
--
-- ── WHAT IS LEFT ALONE ──────────────────────────────────────────────────────
--
-- Policies on GLOBAL tables keep bare `is_nazim()`: any Nazim may write the
-- shared book catalogue or a taxonomy, which is what "global" means. They are
-- identified by having no `halqa_id` column at all, so the rule needs no list
-- to drift out of date.
--
-- `audit_log` is the one exception and gets its scope from `actor_id`, because
-- it is append-only and could not be given a column. See 154.

BEGIN;

DO $seal$
DECLARE
  r          RECORD;
  v_qual     TEXT;
  v_check    TEXT;
  v_sql      TEXT;
  v_scoped   TEXT;
  v_done     INT := 0;
  v_skipped  INT := 0;
BEGIN
  FOR r IN
    SELECT p.policyname, p.tablename, p.cmd, p.permissive, p.roles,
           p.qual, p.with_check,
           EXISTS (SELECT 1 FROM information_schema.columns co
                    WHERE co.table_name = p.tablename
                      AND co.column_name = 'halqa_id') AS has_halqa
      FROM pg_policies p
     WHERE p.schemaname = 'public'
       AND (p.qual LIKE '%is_nazim()%' OR p.with_check LIKE '%is_nazim()%')
     ORDER BY p.tablename, p.policyname
  LOOP
    -- What this table's rows are scoped BY.
    IF r.tablename = 'audit_log' THEN
      -- Append-only, so no column: derive it from who acted.
      v_scoped := '(SELECT pr.halqa_id FROM profiles pr WHERE pr.id = actor_id)';
    ELSIF r.has_halqa THEN
      v_scoped := 'halqa_id';
    ELSE
      -- A global table. Any Nazim may act on it; that is what global means.
      v_skipped := v_skipped + 1;
      CONTINUE;
    END IF;

    v_qual  := replace(COALESCE(r.qual, ''),
                       'is_nazim()', format('is_nazim_of(%s)', v_scoped));
    v_check := replace(COALESCE(r.with_check, ''),
                       'is_nazim()', format('is_nazim_of(%s)', v_scoped));

    EXECUTE format('DROP POLICY %I ON %I', r.policyname, r.tablename);

    v_sql := format('CREATE POLICY %I ON %I AS %s FOR %s TO %s',
               r.policyname, r.tablename,
               CASE WHEN r.permissive = 'PERMISSIVE' THEN 'PERMISSIVE'
                    ELSE 'RESTRICTIVE' END,
               r.cmd,
               array_to_string(r.roles, ', '));

    IF r.qual IS NOT NULL THEN
      v_sql := v_sql || format(' USING (%s)', v_qual);
    END IF;
    IF r.with_check IS NOT NULL THEN
      v_sql := v_sql || format(' WITH CHECK (%s)', v_check);
    END IF;

    EXECUTE v_sql;
    v_done := v_done + 1;
  END LOOP;

  RAISE NOTICE 'sealed % policies, left % on global tables', v_done, v_skipped;
END;
$seal$;

-- ── Proof ───────────────────────────────────────────────────────────────────
DO $verify$
DECLARE
  v_leaky  TEXT;
  v_sealed INT;
  v_nazim  UUID;
  v_halqa  UUID;
  v_seen   INT;
BEGIN
  -- (a) No policy on a halqa-scoped table still trusts the bare predicate.
  SELECT string_agg(format('%s.%s', p.tablename, p.policyname), ', ')
    INTO v_leaky
    FROM pg_policies p
   WHERE p.schemaname = 'public'
     AND (p.qual LIKE '%is_nazim()%' OR p.with_check LIKE '%is_nazim()%')
     AND (EXISTS (SELECT 1 FROM information_schema.columns co
                   WHERE co.table_name = p.tablename
                     AND co.column_name = 'halqa_id')
          OR p.tablename = 'audit_log');
  IF v_leaky IS NULL THEN
    RAISE NOTICE 'OK   no scoped table still trusts bare is_nazim()';
  ELSE
    RAISE NOTICE 'FAIL still leaky: %', v_leaky;
  END IF;

  SELECT COUNT(*) INTO v_sealed FROM pg_policies
   WHERE schemaname = 'public'
     AND (qual LIKE '%is_nazim_of(%' OR with_check LIKE '%is_nazim_of(%');
  RAISE NOTICE 'OK   % policies now ask which halqa', v_sealed;

  -- (b) ⚠️ AND THE NAZIM CAN STILL SEE HIS OWN. A seal that also locks out the
  --     person it was written for is the failure this stage is most likely to
  --     produce, and it would look identical to success in a policy dump.
  SELECT id, halqa_id INTO v_nazim, v_halqa
    FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);

  SELECT COUNT(*) INTO v_seen FROM circles;
  IF v_seen > 0 THEN
    RAISE NOTICE 'OK   the Nazim still reads his own circles (%)', v_seen;
  ELSE
    RAISE NOTICE 'FAIL the Nazim can no longer see any circle';
  END IF;

  SELECT COUNT(*) INTO v_seen FROM profiles;
  IF v_seen > 1 THEN
    RAISE NOTICE 'OK   the Nazim still reads his own members (%)', v_seen;
  ELSE
    RAISE NOTICE 'FAIL the Nazim can no longer see the roster';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);
END;
$verify$;

COMMIT;
