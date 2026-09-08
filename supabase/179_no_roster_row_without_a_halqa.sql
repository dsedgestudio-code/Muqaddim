-- 179 — REPAIR: 18 ROSTER ROWS THAT NOBODY COULD SEE.
--
-- ── WHAT HAPPENED, AND IT WAS SELF-INFLICTED ───────────────────────────────
--
-- Patch 178's backfill inserted 18 `org_members` rows without naming
-- `halqa_id`. The column defaults to `my_halqa_id()`, which reads `auth.uid()`
-- — and the backfill was applied over a direct pooler connection with no
-- session, so the default evaluated to NULL for every row.
--
-- `org_members` carries the RESTRICTIVE `halqa_seal`, whose USING clause is
-- `halqa_id = my_halqa_id()`. NULL is not equal to anything, so all 18 rows
-- were refused to every human being including the Nazim. The circle rosters
-- 178 set out to repair stayed empty from the app's side, and 18 unreachable
-- rows sat behind them.
--
-- The audit written an hour earlier reports exactly this class, and caught it
-- on the very next run. That is the only reason it was found in minutes.
--
-- ── THE LESSON, WHICH IS OLDER THAN THIS PATCH ─────────────────────────────
--
-- ⚠️ A DEFAULT THAT READS `auth.uid()` IS NOT A DEFAULT WHEN A MIGRATION RUNS.
-- Migrations run as the owner with no JWT. Any backfill into a sealed table
-- must set `halqa_id` EXPLICITLY, from the row's own parent, and never lean on
-- the column default the app relies on.
--
-- §3 makes the column NOT NULL so the next one fails loudly instead of
-- disappearing.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 GIVE THE 18 ROWS THEIR HALQA BACK
--
-- From the linked profile first, then the circle, then the pocket. All three
-- agree here; the fallbacks exist because a roster row for somebody with no
-- account has no profile to ask.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE org_members o
   SET halqa_id = p.halqa_id
  FROM profiles p
 WHERE o.halqa_id IS NULL
   AND o.profile_id = p.id
   AND p.halqa_id IS NOT NULL;

UPDATE org_members o
   SET halqa_id = c.halqa_id
  FROM circles c
 WHERE o.halqa_id IS NULL
   AND o.circle_id = c.id
   AND c.halqa_id IS NOT NULL;

UPDATE org_members o
   SET halqa_id = pk.halqa_id
  FROM pockets pk
 WHERE o.halqa_id IS NULL
   AND o.pocket_id = pk.id
   AND pk.halqa_id IS NOT NULL;

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 AND THE TRIGGER STOPS RELYING ON THE DEFAULT
--
-- `sync_org_member_scope` fires from an app write, where `my_halqa_id()` does
-- resolve — so it was not the cause. It names the column anyway: the profile
-- being moved already carries the halqa, so there is no reason to ask a
-- function that can answer NULL.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.sync_org_member_scope()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $fn$
DECLARE
  v_rows INT;
BEGIN
  IF NEW.pocket_id IS DISTINCT FROM OLD.pocket_id
     AND NEW.pocket_id IS NOT NULL THEN

    UPDATE org_members
       SET pocket_id   = NEW.pocket_id,
           circle_id   = NULL,
           member_type = 'pocket'
     WHERE profile_id = NEW.id;

    -- ⚠️ `GET DIAGNOSTICS`, NOT `IF NOT FOUND`. FOUND is set by more than the
    -- statement in front of you, and this repo has already shipped a guard
    -- that never fired because a PERFORM had reset it.
    GET DIAGNOSTICS v_rows = ROW_COUNT;

    IF v_rows = 0 THEN
      INSERT INTO org_members (profile_id, member_type, pocket_id,
                               full_name, phone, halqa_id)
      VALUES (NEW.id, 'pocket', NEW.pocket_id,
              COALESCE(NEW.full_name, 'Member'), NEW.phone, NEW.halqa_id);
    END IF;

  ELSIF NEW.circle_id IS DISTINCT FROM OLD.circle_id
        AND NEW.circle_id IS NOT NULL THEN

    UPDATE org_members
       SET circle_id   = NEW.circle_id,
           pocket_id   = NULL,
           member_type = 'circle'
     WHERE profile_id = NEW.id;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    IF v_rows = 0 THEN
      INSERT INTO org_members (profile_id, member_type, circle_id,
                               full_name, phone, halqa_id)
      VALUES (NEW.id, 'circle', NEW.circle_id,
              COALESCE(NEW.full_name, 'Member'), NEW.phone, NEW.halqa_id);
    END IF;
  END IF;

  -- Deliberately no ELSE, unchanged from 108: clearing somebody's scope does
  -- not strip them from the roster, because attendance and streak history hang
  -- off that row.
  RETURN NEW;
END;
$fn$;

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 AND IT CANNOT HAPPEN AGAIN ON THIS TABLE
--
-- A sealed row with no halqa is never correct: it is invisible to everybody and
-- silently absent from every count. NOT NULL turns that from a row nobody finds
-- into an error somebody reads.
--
-- ⚠️ THE APP IS UNAFFECTED. Every client insert and every SECURITY DEFINER
-- function runs with a session, so `my_halqa_id()` resolves and the default
-- still fills the column. Only a session-less migration — the exact thing that
-- caused this — now fails.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE org_members ALTER COLUMN halqa_id SET NOT NULL;

-- ═══════════════════════════════════════════════════════════════════════════
-- §4 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_null  BIGINT;
  n_seen  BIGINT;
  v_nazim UUID;
BEGIN
  SELECT count(*) INTO n_null FROM org_members WHERE halqa_id IS NULL;
  RAISE NOTICE '%  §4 roster rows with no halqa: %',
    CASE WHEN n_null=0 THEN 'OK  ' ELSE 'FAIL' END, n_null;

  -- ⚠️ READ AS THE NAZIM, UNDER RLS. Counting as the owner proves the rows
  -- exist, which was never in doubt — the question is whether a human can see
  -- them, and that is the whole of what went wrong.
  SELECT id INTO v_nazim FROM profiles
   WHERE role='nazim' AND is_active LIMIT 1;

  IF v_nazim IS NOT NULL THEN
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_nazim)::text, true);
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO n_seen FROM org_members WHERE member_type='circle';
    RESET ROLE;

    RAISE NOTICE '%  §4 circle roster rows the Nazim can actually see: %',
      CASE WHEN n_seen > 0 THEN 'OK  ' ELSE 'FAIL' END, n_seen;
  END IF;
END
$v$;

COMMIT;
