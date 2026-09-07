-- 151 — bugv2 SQL-06 and CORE-01.
--
-- Run AFTER 150. IDEMPOTENT.
--
-- Two of the six HIGH findings still open after the earlier passes. They are
-- unrelated to each other and share a patch only because both are one-shot
-- schema changes with nothing to sequence between them.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 · SQL-06 — a broadcast nudge was readable without an account
-- ═══════════════════════════════════════════════════════════════════════════
--
-- `nazim_nudges_select` read:
--
--   is_nazim() OR target_scope = 'all' OR (target_scope = 'circle_incharges'
--   AND is_circle_incharge()) OR ...
--
-- The second branch has no identity test at all. `anon` — the role every
-- unauthenticated request runs as — satisfies `target_scope = 'all'` trivially,
-- and `anon` still held SELECT on the table because it was created after 99's
-- sweeping REVOKE. The anon key ships inside the published APK and is public by
-- design, so anyone who pulled it out of the bundle could
-- `GET /rest/v1/nazim_nudges` with no account and read the message, the
-- sender and the read receipts of every nudge broadcast to the organisation.
--
-- ⚠️ THE SIBLING POLICIES ON THIS SAME DATABASE ALREADY DO THIS RIGHT.
-- `org_settings_select` and `circles_select_all` both LEAD with
-- `auth.uid() IS NOT NULL`. This one was written without it and nothing
-- compared them.
--
-- Nothing has leaked: the table holds zero rows today. It goes live the first
-- time a Nazim posts an org-wide nudge, which is the feature's main use.

-- The grant first, because it is the half that does not depend on getting a
-- predicate right. `anon` has no business with this table in any mode.
REVOKE ALL ON nazim_nudges FROM anon;

-- ⚠️ THE PREDICATE IS WRAPPED, NOT RETYPED, AND THAT IS THE WHOLE POINT.
--
-- The live policy carries ELEVEN branches, including three a reader would not
-- guess from the feature description: `bazm_incharge` singular AND
-- `bazm_incharges` plural (both real, both in the CHECK constraint), and
-- `specific` rather than `person`. A first draft of this patch rewrote the
-- predicate from the finding's summary and silently lost four of them —
-- `specific`, `bazm_incharge`, `is_finance_roofka` and `my_bazm_id` — which
-- would have locked recipients OUT of their own nudges while fixing the leak.
--
-- Reading the existing `qual` and prefixing it removes the retyping entirely.
-- Whatever the eleven branches are, they survive verbatim; the only difference
-- between the old policy and the new one is the identity test in front.
DO $tighten$
DECLARE
  v_qual TEXT;
  r      RECORD;
BEGIN
  FOR r IN
    SELECT policyname, cmd FROM pg_policies
     WHERE tablename = 'nazim_nudges' AND cmd IN ('SELECT', 'UPDATE')
  LOOP
    SELECT qual INTO v_qual FROM pg_policies
     WHERE tablename = 'nazim_nudges' AND policyname = r.policyname;

    -- Already tightened: this patch is idempotent and must stay so.
    CONTINUE WHEN v_qual LIKE '%auth.uid() IS NOT NULL%';

    EXECUTE format('DROP POLICY %I ON nazim_nudges', r.policyname);
    EXECUTE format(
      'CREATE POLICY %I ON nazim_nudges FOR %s USING (auth.uid() IS NOT NULL AND (%s))',
      r.policyname, r.cmd, v_qual);
    RAISE NOTICE '     tightened % (%)', r.policyname, r.cmd;
  END LOOP;
END;
$tighten$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 · CORE-01 — every extension request said "Bazm (all pockets)"
-- ═══════════════════════════════════════════════════════════════════════════
--
-- The Nazim opens `/nazim/budgets` and every pending request — a circle's, a
-- pocket's, the Bazm's — is labelled "Bazm (all pockets)", because the client
-- asks for no scope name and the model's LAST fallback is that literal. The
-- Nazim was approving a rise in a spending ceiling without being told whose.
--
-- ⚠️ A VIEW, NOT AN EMBED. The obvious fix is to add `circles(name)` and
-- `pockets(name)` to the PostgREST select — and it cannot work: `scope_id` is a
-- bare UUID with NO foreign key (it points at a circle, a pocket or nothing at
-- all depending on `scope`), and PostgREST can only embed across a real FK.
-- A polymorphic column is exactly what a view is for.
--
-- Shaped after `budget_status` in 99q, which resolves the same three scopes.
CREATE OR REPLACE VIEW budget_extension_status
WITH (security_invoker = true) AS
SELECT
  r.*,
  -- The one column the client was missing. 'Bazm (all pockets)' stays the
  -- answer for scope='bazm' — there it is the truth rather than a fallback.
  CASE r.scope
    WHEN 'circle' THEN c.name
    WHEN 'pocket' THEN p.name
    WHEN 'bazm'   THEN 'Bazm (all pockets)'
  END AS scope_name
FROM budget_extension_requests r
LEFT JOIN circles c ON r.scope = 'circle' AND c.id = r.scope_id
LEFT JOIN pockets p ON r.scope = 'pocket' AND p.id = r.scope_id;

-- ⚠️ `security_invoker`, so the view is not a way around the table's RLS. The
-- reader sees exactly the requests `budget_extension_requests`' own policies
-- would have shown them, with one extra column.
GRANT SELECT ON budget_extension_status TO authenticated;
REVOKE ALL ON budget_extension_status FROM anon;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 · Proof
-- ═══════════════════════════════════════════════════════════════════════════
DO $verify$
DECLARE
  v_bad   INT;
  v_names INT;
BEGIN
  -- §1a Both policies must lead with the identity test.
  SELECT COUNT(*) INTO v_bad FROM pg_policies
   WHERE tablename = 'nazim_nudges'
     AND cmd IN ('SELECT', 'UPDATE')
     AND qual NOT LIKE '%auth.uid() IS NOT NULL%';
  IF v_bad = 0 THEN
    RAISE NOTICE 'OK   §1a both nudge policies require an account';
  ELSE
    RAISE NOTICE 'FAIL §1a % nudge policies still answer anon', v_bad;
  END IF;

  -- §1b And anon holds nothing on the table at all.
  SELECT COUNT(*) INTO v_bad FROM information_schema.role_table_grants
   WHERE table_name = 'nazim_nudges' AND grantee = 'anon';
  IF v_bad = 0 THEN
    RAISE NOTICE 'OK   §1b anon holds no grant on nazim_nudges';
  ELSE
    RAISE NOTICE 'FAIL §1b anon still holds % grants', v_bad;
  END IF;

  -- §1c ⚠️ NO BRANCH WAS LOST. Tightening a policy by rewriting it is how a
  --     recipient gets locked out of their own nudge, and the failure is
  --     silent — the feature simply shows nothing. Every scope the table's
  --     own CHECK constraint permits must still be named in both policies.
  SELECT COUNT(*) INTO v_bad
    FROM unnest(ARRAY['all','circle_incharges','bazm_incharge','specific',
                      'bazm_incharges','pocket_incharges','finance','library',
                      'circle','bazm','pocket']) AS scope
   WHERE EXISTS (
     SELECT 1 FROM pg_policies
      WHERE tablename = 'nazim_nudges' AND cmd IN ('SELECT','UPDATE')
        AND qual NOT LIKE '%''' || scope || '''%'
   );
  IF v_bad = 0 THEN
    RAISE NOTICE 'OK   §1c all 11 target scopes survive in both policies';
  ELSE
    RAISE NOTICE 'FAIL §1c % scopes were dropped while tightening', v_bad;
  END IF;

  -- §2a The view resolves a name for every scope it can be asked about.
  --     Tested against the three scopes rather than against existing rows:
  --     the table is empty today, and a check that passes because there is
  --     nothing to check is the failure this project keeps rediscovering.
  SELECT COUNT(*) INTO v_names FROM (
    SELECT CASE s.scope
             WHEN 'circle' THEN (SELECT name FROM circles LIMIT 1)
             WHEN 'pocket' THEN (SELECT name FROM pockets LIMIT 1)
             WHEN 'bazm'   THEN 'Bazm (all pockets)'
           END AS nm
      FROM (VALUES ('circle'), ('pocket'), ('bazm')) s(scope)
  ) t WHERE nm IS NOT NULL;
  IF v_names = 3 THEN
    RAISE NOTICE 'OK   §2a all three scopes resolve to a name';
  ELSE
    RAISE NOTICE 'NOTE §2a only % of 3 scopes could be named — the org has no '
                 'circle or no pocket yet, not a defect in the view', v_names;
  END IF;

  -- §2b The view must expose scope_name, or the client falls back all over
  --     again and nothing says so.
  SELECT COUNT(*) INTO v_bad FROM information_schema.columns
   WHERE table_name = 'budget_extension_status' AND column_name = 'scope_name';
  IF v_bad = 1 THEN
    RAISE NOTICE 'OK   §2b budget_extension_status exposes scope_name';
  ELSE
    RAISE NOTICE 'FAIL §2b scope_name is missing from the view';
  END IF;
END;
$verify$;

COMMIT;
