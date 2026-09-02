-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — 115: REALTIME FOR THE MONEY
-- ═══════════════════════════════════════════════════════════════════════════
--
-- `109` published the rosters, programmes and attendance and stopped there.
-- The finance tables were left out, and finance is where the app's worst
-- shipped bug lived.
--
-- ⚠️ WHAT THIS IS ACTUALLY FIXING.
--
-- On 2026-09-02, `logAanat` and `logAanatMonths` were found not to call
-- `_refreshSummaries()`. Six of eight write methods did; the two for the
-- branch's MAIN collection stream did not. So a Muawin logged a payment, the
-- row landed in Postgres, and the balance, carry-forward, collection rate and
-- health score on screen went on showing yesterday's figures until the app was
-- restarted. It survived a clean `flutter analyze` and a green suite for weeks.
--
-- That bug was fixed by adding the missing call. This patch is what stops the
-- NEXT one, because the shape of the mistake is structural, not careless:
--
--   * the writers live in `collection_provider.dart`
--   * the summaries live in `finance_provider.dart`
--   * nothing connects them but a hand-written list of eight `ref.invalidate`
--     calls that every new writer has to remember to call
--
-- Cache invalidation as a per-writer courtesy is a bug waiting for its ninth
-- writer. With these tables published, a summary re-runs because the DATA
-- changed, not because somebody remembered — including on the device that did
-- the writing, since Realtime echoes a change back to its author.
--
-- ── WHY THESE TABLES AND NOT THE ONES THE CODE READS ──────────────────────
--
-- `FinanceRepository` reads `finance_monthly_summary`, `aanat_collection_rate`
-- and `finance_health_score`. All three are VIEWS, and a view cannot be
-- published — logical replication carries base-table changes only. Subscribing
-- to a view name would connect, succeed, and never deliver anything.
--
-- So this publishes the base tables those views aggregate over. The Dart side
-- subscribes to the same nine names, and
-- `test/realtime_publication_test.dart` compares the two lists so a typo in
-- either place fails loudly instead of silently.
--
-- `expense_splits` is deliberately NOT here. It re-attributes an expense
-- between pockets; the amount that every summary reads lives on the `expenses`
-- row itself, which is published. Add it if a per-pocket split view ever feeds
-- a card.
--
-- ⚠️ REPLICA IDENTITY STAYS DEFAULT, for the reason `99p` and `109` both give:
-- FULL would put whole rows into the WAL. The consequence is that a DELETE
-- carries only the primary key, so Realtime cannot evaluate RLS against the old
-- row and may withhold the event. Considered per table:
--
--   * Collections are deleted rarely and only by the person who entered them —
--     `deleteFund` and `deleteCauseDonation` both invalidate locally on the
--     device that did it. Another device deleting a payment out from under you
--     is not a case this app has.
--   * `expenses` deletes run from a `Dismissible` on the expenses screen, which
--     refreshes itself.
--   * `month_closes` and `opening_balances` are never deleted — closing is an
--     INSERT and reopening an UPDATE, both of which publish normally. These two
--     are the ones that MUST arrive, because closing a month changes every
--     figure on every finance screen at once.
--
-- Realtime applies RLS to the change feed, so a subscriber is told only about
-- rows it could already SELECT. All nine tables have RLS enabled. Publishing
-- them widens nothing.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── §1. Publish ────────────────────────────────────────────────────────────

-- One statement per table rather than a loop over an array, because
-- `test/realtime_publication_test.dart` greps these files for `ADD TABLE` to
-- prove that every table named in a `refreshOnChange` call is actually
-- published. A subscription to an unpublished table is the worst kind of bug
-- this app has: nothing errors, no test fails, the screen simply never updates.

-- The four collection streams.

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.aanat_collection;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'aanat_collection already published — nothing to do';
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.fund_collection;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'fund_collection already published — nothing to do';
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.zaati_aanat_collection;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'zaati_aanat_collection already published — nothing to do';
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.special_cause_collections;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'special_cause_collections already published — nothing to do';
END $$;

-- The outflow half. Without this, every summary refreshes on income and goes
-- stale on spending, which is worse than not refreshing at all — half-fresh
-- figures are trusted.

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.expenses;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'expenses already published — nothing to do';
END $$;

-- The two that rewrite every figure at once.

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.month_closes;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'month_closes already published — nothing to do';
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.opening_balances;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'opening_balances already published — nothing to do';
END $$;

-- The two rosters. `113` made promotion to Roofka enrol somebody into Zaati
-- Aanat by trigger, so a change here appears in a list nobody touched — which
-- is exactly the case a manual invalidate cannot cover.

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.finance_members;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'finance_members already published — nothing to do';
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.finance_muawineen;
EXCEPTION WHEN duplicate_object THEN
  RAISE NOTICE 'finance_muawineen already published — nothing to do';
END $$;

-- ── §2. Verification ───────────────────────────────────────────────────────
-- Every status column must read OK.

SELECT 'finance realtime' AS check,
       COUNT(*) FILTER (
         WHERE tablename IN ('aanat_collection', 'fund_collection',
                             'zaati_aanat_collection',
                             'special_cause_collections', 'expenses',
                             'month_closes', 'opening_balances',
                             'finance_members', 'finance_muawineen')
       ) AS published_of_9,
       CASE WHEN COUNT(*) FILTER (
              WHERE tablename IN ('aanat_collection', 'fund_collection',
                                  'zaati_aanat_collection',
                                  'special_cause_collections', 'expenses',
                                  'month_closes', 'opening_balances',
                                  'finance_members', 'finance_muawineen')
            ) = 9
            THEN 'OK' ELSE 'FAIL — see published_of_9' END AS status
FROM pg_publication_tables
WHERE pubname = 'supabase_realtime'
  AND schemaname = 'public';

-- RLS must be on for all nine, or publishing them would widen access.
SELECT 'finance rls' AS check,
       string_agg(relname, ', ' ORDER BY relname) AS unprotected,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL — RLS off' END AS status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relrowsecurity = false
  AND c.relname IN ('aanat_collection', 'fund_collection',
                    'zaati_aanat_collection', 'special_cause_collections',
                    'expenses', 'month_closes', 'opening_balances',
                    'finance_members', 'finance_muawineen');
