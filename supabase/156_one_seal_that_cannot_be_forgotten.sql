-- 156 — STAGE 1d: one RESTRICTIVE policy per table, and the seal is absolute.
--
-- Run AFTER 155. IDEMPOTENT. See HALQA.md.
--
-- ── WHY 155 WAS NOT ENOUGH ──────────────────────────────────────────────────
--
-- 155 replaced `is_nazim()` with `is_nazim_of(halqa_id)` in 71 policies, which
-- was necessary and not sufficient. An audit of what remained found 16 more
-- policies that never mentioned `is_nazim()` and still read across halqas:
--
--   * TEN of them are `is_finance_roofka()` — the SAME flaw one tier down. It
--     asks "am I a Finance Rufqa" with no scope, so a Finance Rufqa in halqa
--     two would read halqa one's collections, expenses, zakat and balances.
--     `is_library_roofka`, `is_circle_incharge`, `is_pocket_incharge` and
--     `is_bazm_incharge` have the identical shape wherever they appear alone.
--
--   * `leaderboard_standings.standings_select` is literally `true`.
--
-- ── AND WHY THIS IS THE FIX RATHER THAN 16 MORE REWRITES ────────────────────
--
-- Rewriting them one at a time fixes the sixteen found today and nothing about
-- the seventeenth. Every policy added from here — by me, in stage 2 and 3, or
-- by anyone later — would have to remember the halqa, and the one that forgot
-- would leak silently, because a policy that returns too MUCH looks exactly
-- like one that works.
--
-- A RESTRICTIVE policy is combined with AND against every permissive policy on
-- the table, existing and future. So one per table says, once and for all:
-- whatever else you are allowed to see here, it must be in your halqa. A new
-- permissive policy cannot widen past it. There is nothing to remember.
--
-- ⚠️ SECURITY DEFINER FUNCTIONS STILL BYPASS THIS, exactly as they bypass RLS
-- today — they run as the table owner. That is unchanged and is how every RPC
-- in the app already works; it is not a hole this patch opens.

BEGIN;

DO $seal$
DECLARE
  r        RECORD;
  v_using  TEXT;
  v_done   INT := 0;
BEGIN
  FOR r IN
    SELECT cls.relname AS t
      FROM pg_class cls JOIN pg_namespace n ON n.oid = cls.relnamespace
     WHERE n.nspname = 'public' AND cls.relkind = 'r' AND cls.relrowsecurity
       AND (EXISTS (SELECT 1 FROM information_schema.columns co
                     WHERE co.table_name = cls.relname
                       AND co.column_name = 'halqa_id')
            OR cls.relname = 'audit_log')
     ORDER BY cls.relname
  LOOP
    IF r.t = 'audit_log' THEN
      -- No column of its own: it is append-only and could not be backfilled.
      -- Its scope is whose action was recorded. See 154.
      v_using := 'actor_id IN (SELECT pr.id FROM profiles pr '
              || 'WHERE pr.halqa_id = my_halqa_id())';

    ELSIF r.t = 'profiles' THEN
      -- ⚠️ YOUR OWN ROW, ALWAYS, WHATEVER YOUR HALQA. An UNASSIGNED NAZIM has
      -- `halqa_id IS NULL`, so `halqa_id = my_halqa_id()` is NULL and
      -- therefore false — he could not read his own profile, the app could not
      -- resolve who he is, and he would be locked out of the waiting screen
      -- that exists precisely for him. The same is true of a brand-new
      -- registration before it picks a halqa.
      v_using := '(halqa_id = my_halqa_id() OR id = auth.uid())';

    ELSE
      v_using := 'halqa_id = my_halqa_id()';
    END IF;

    EXECUTE format('DROP POLICY IF EXISTS halqa_seal ON %I', r.t);
    EXECUTE format(
      'CREATE POLICY halqa_seal ON %I AS RESTRICTIVE FOR ALL TO authenticated '
      || 'USING (%s)', r.t, v_using);

    v_done := v_done + 1;
  END LOOP;

  RAISE NOTICE 'sealed % tables with a restrictive policy', v_done;
END;
$seal$;

-- ── Proof ───────────────────────────────────────────────────────────────────
--
-- ⚠️ THIS ONE ACTUALLY BUILDS A SECOND HALQA AND TRIES TO READ IT. Asserting
-- that policies contain the right text proves nothing about what they RETURN —
-- that is the shape of check this project has shipped and had to fix three
-- times. So: a throwaway halqa, a row inside it, and a real read. Everything
-- is rolled back.
--
-- ⚠️ AND IT `SET ROLE authenticated`, WHICH THE FIRST DRAFT DID NOT.
--
-- A `DO` block runs as the table OWNER, and an owner BYPASSES RLS entirely
-- unless the table is set to FORCE. So the first version of this check read
-- every row in the database regardless of any policy, and reported that the
-- seal had failed — while testing nothing about the seal at all. It happened
-- to fail loudly; had the numbers lined up the other way it would have
-- reported a working seal on a database with none.
--
-- `set_config('request.jwt.claims', ...)` sets WHO you are. It does not change
-- WHAT ROLE you are running as, and only the role decides whether RLS applies.
DO $verify$
DECLARE
  v_other   UUID;
  v_member  UUID;
  v_nazim   UUID;
  v_seen    INT;
  v_own     INT;
BEGIN
  SELECT id INTO v_member FROM profiles
   WHERE role <> 'nazim' AND is_active AND circle_id IS NOT NULL LIMIT 1;
  SELECT id INTO v_nazim  FROM profiles WHERE role = 'nazim' AND is_active LIMIT 1;

  INSERT INTO halqas (name) VALUES ('__verify_only__') RETURNING id INTO v_other;
  INSERT INTO circles (name, halqa_id) VALUES ('__verify_circle__', v_other);

  -- ── As a member of Paposh, under RLS ───────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);
  SET LOCAL ROLE authenticated;

  SELECT COUNT(*) INTO v_seen FROM circles WHERE halqa_id = v_other;
  SELECT COUNT(*) INTO v_own  FROM circles;
  RESET ROLE;

  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   a member cannot see the other halqa''s circle';
  ELSE
    RAISE NOTICE 'FAIL a member read % rows from another halqa', v_seen;
  END IF;
  IF v_own = 5 THEN
    RAISE NOTICE 'OK   and still sees exactly his own five';
  ELSE
    RAISE NOTICE 'FAIL the member sees % circles, expected his own 5', v_own;
  END IF;

  -- ── And the NAZIM, who is the one `is_nazim()` used to wave through ─────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_nazim)::text, true);
  SET LOCAL ROLE authenticated;

  SELECT COUNT(*) INTO v_seen FROM circles WHERE halqa_id = v_other;
  SELECT COUNT(*) INTO v_own  FROM circles;
  RESET ROLE;

  IF v_seen = 0 THEN
    RAISE NOTICE 'OK   the NAZIM cannot see the other halqa either';
  ELSE
    RAISE NOTICE 'FAIL the Nazim read % rows from another halqa', v_seen;
  END IF;
  IF v_own = 5 THEN
    RAISE NOTICE 'OK   and still runs his own five';
  ELSE
    RAISE NOTICE 'FAIL the Nazim sees % circles, expected 5', v_own;
  END IF;

  -- ── Everyone can still find themselves ─────────────────────────────────
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_member)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT COUNT(*) INTO v_own FROM profiles WHERE id = v_member;
  RESET ROLE;

  IF v_own = 1 THEN
    RAISE NOTICE 'OK   a person can always read their own profile';
  ELSE
    RAISE NOTICE 'FAIL a person cannot read their own profile row';
  END IF;

  PERFORM set_config('request.jwt.claims', NULL, true);

  DELETE FROM circles WHERE halqa_id = v_other;
  DELETE FROM halqas  WHERE id = v_other;
  RAISE NOTICE 'OK   verification halqa removed';
END;
$verify$;

COMMIT;
