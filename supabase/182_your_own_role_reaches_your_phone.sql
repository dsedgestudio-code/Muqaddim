-- 182 — A ROLE CHANGE REACHES THE PHONE IT IS ABOUT.
--
-- ── THE REPORT ─────────────────────────────────────────────────────────────
--
-- The Nazim appoints somebody Circle In-Charge. That person opens the app and
-- is shown as a plain member. Fifteen to twenty minutes later it is correct.
-- Owner, observed in production.
--
-- ── WHY, AND IT IS NOT A RACE ──────────────────────────────────────────────
--
-- `currentProfileProvider` is fetched once and then held. It is kept alive by
-- the router's `_ProfileRefresh` listener, so it never auto-disposes — and
-- never re-fetches either. Every `invalidate` of it in the whole app fires on
-- something the person does to THEMSELVES: picking a halqa, editing their own
-- name, a guest becoming a member. Not one fires when somebody ELSE changes
-- their row.
--
-- So the stale role survived until `authStateProvider` happened to emit, and
-- the only thing that eventually makes it emit is Supabase's own token
-- refresh. The fifteen to twenty minutes is that interval. A provider
-- disposal race — the first diagnosis — costs one frame, not twenty minutes.
--
-- The app now re-asks when it is resumed, which fixes the reported case
-- (somebody is told to go and look, so they pick the phone up). This patch is
-- the other half: a change made while they are STARING at the screen arrives
-- in under a second instead of not at all.
--
-- ── WHY THIS IS SAFE ───────────────────────────────────────────────────────
--
-- ⚠️ REALTIME APPLIES RLS TO THE CHANGE FEED. A subscriber is told only about
-- rows it could already SELECT, so publishing this table widens nothing: the
-- 43 seals and the five `profiles_select_*` policies decide exactly as they do
-- for an ordinary query. The client additionally filters to `id=eq.<self>`,
-- so a Nazim — who may read every profile in his halqa — is not woken by all
-- of them.
--
-- ⚠️ AND IT IS A TABLE, NOT A VIEW. A publication will happily accept a view
-- name and then never emit anything, which is one of the three ways realtime
-- in this project has failed silently before. `test/realtime_publication_test`
-- compares this file against the `refreshOnChange` call sites.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 PUBLISH IT
--
-- Guarded: adding a table already in the publication is an error, and this
-- patch must be replayable.
-- ═══════════════════════════════════════════════════════════════════════════

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname = 'supabase_realtime'
       AND schemaname = 'public'
       AND tablename = 'profiles'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE profiles;
  END IF;
END $$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  ok   BOOLEAN;
  kind CHAR;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname='supabase_realtime' AND schemaname='public'
       AND tablename='profiles') INTO ok;
  RAISE NOTICE '%  §1 profiles is in the realtime publication: %',
    CASE WHEN ok THEN 'OK  ' ELSE 'FAIL' END, ok;

  -- ⚠️ A VIEW WOULD BE ACCEPTED AND WOULD NEVER EMIT. Asserting the relkind is
  -- what separates "published" from "published and actually works".
  SELECT c.relkind INTO kind
    FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
   WHERE n.nspname='public' AND c.relname='profiles';
  RAISE NOTICE '%  §1 and it is a table, not a view: %',
    CASE WHEN kind = 'r' THEN 'OK  ' ELSE 'FAIL' END, kind;

  -- The seal is untouched and still restrictive — publishing must not have
  -- been mistaken for a way around it.
  SELECT EXISTS (
    SELECT 1 FROM pg_policy
     WHERE polrelid='public.profiles'::regclass
       AND polname='halqa_seal' AND NOT polpermissive) INTO ok;
  RAISE NOTICE '%  §2 the halqa seal on profiles is still RESTRICTIVE: %',
    CASE WHEN ok THEN 'OK  ' ELSE 'FAIL' END, ok;
END
$v$;

COMMIT;
