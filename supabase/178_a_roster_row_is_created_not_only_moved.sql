-- 178 — A ROSTER ROW IS CREATED, NOT ONLY MOVED.
--
-- ── THE OTHER HALF OF PATCH 108 ────────────────────────────────────────────
--
-- 108 found that moving somebody between circles moved their PROFILE and left
-- their ROSTER ROW behind, and fixed it with `sync_org_member_scope()`. That
-- trigger only ever UPDATEs. If the person has no roster row at all it matches
-- nothing, does nothing, and reports success.
--
-- `approve_join_request` is the only thing that creates one. On this database it
-- has run zero times — one join request has ever existed and it was never
-- approved — so:
--
--   · 17 active profiles carry a `circle_id`
--   · not one `org_members` row has `member_type = 'circle'`
--   · all 5 Circle In-Charges are missing from their own circle's roster
--
-- The Circle In-Charge's members screen reads `org_members_view`, so every
-- circle in the app shows an empty roster. `circle_summary()`, `rank_counts()`
-- and the circle Rudad all count the same rows and all read zero.
--
-- ⚠️ THIS IS NOT ONLY SEEDED DATA. `assign_role` sets `circle_id` when it
-- appoints a Circle In-Charge, so appointing somebody into a circle they were
-- not already in leaves them off its roster — in production, today.
--
-- ── SYMMETRIC, ON THE OWNER'S RULING ───────────────────────────────────────
--
-- Pockets get the same treatment. The one profile carrying a `pocket_id` — the
-- Pocket In-Charge — has no roster row either, and Pocket Al-Falah goes from 5
-- members to 6 as a result. That is the intended consequence, not a side
-- effect: the owner's ruling is that the two sides behave the same way.
--
-- Members are interchangeable between circles, which is the case the UPDATE
-- branch already served and still does. Clearing somebody's scope still does
-- NOT remove them from the roster — 108's reasoning holds, and attendance and
-- streak history hang off that row.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 THE TRIGGER LEARNS TO CREATE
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
    -- statement you are looking at, and this file's own history in this repo
    -- includes a guard that never fired because a PERFORM had reset it. The
    -- row count is unambiguous.
    GET DIAGNOSTICS v_rows = ROW_COUNT;

    IF v_rows = 0 THEN
      INSERT INTO org_members (profile_id, member_type, pocket_id,
                               full_name, phone)
      VALUES (NEW.id, 'pocket', NEW.pocket_id,
              COALESCE(NEW.full_name, 'Member'), NEW.phone);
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
      -- Same column set `approve_join_request` uses, so a row created here and
      -- a row created there are the same shape. `rank` keeps its 'member'
      -- default rather than being guessed from the profile's role.
      INSERT INTO org_members (profile_id, member_type, circle_id,
                               full_name, phone)
      VALUES (NEW.id, 'circle', NEW.circle_id,
              COALESCE(NEW.full_name, 'Member'), NEW.phone);
    END IF;
  END IF;

  -- Deliberately no ELSE, unchanged from 108. Clearing somebody's scope does
  -- NOT strip them from the roster: attendance and streak history hang off that
  -- row, and deleting it to reflect a null column would erase a year of
  -- somebody's record.
  RETURN NEW;
END;
$fn$;

-- The trigger itself is unchanged — AFTER UPDATE OF circle_id, pocket_id — and
-- is recreated only so this patch is self-contained if the function is ever
-- replayed against a database that lost it.
DROP TRIGGER IF EXISTS profiles_sync_org_member_scope ON profiles;
CREATE TRIGGER profiles_sync_org_member_scope
  AFTER UPDATE OF circle_id, pocket_id ON profiles
  FOR EACH ROW EXECUTE FUNCTION sync_org_member_scope();

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 AND THE ROWS THAT ARE ALREADY MISSING
--
-- The circle half is `99w`'s own backfill, replayed — it was written for this
-- exact shape ("the roster row may also be missing") and simply ran before
-- these seventeen were given their circles. Guarded by NOT EXISTS, so replaying
-- it is free.
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO org_members (profile_id, member_type, circle_id, full_name, phone)
SELECT p.id, 'circle', p.circle_id, COALESCE(p.full_name, 'Member'), p.phone
  FROM profiles p
 WHERE p.circle_id IS NOT NULL
   AND p.is_active
   AND NOT EXISTS (
     SELECT 1 FROM org_members o
      WHERE o.profile_id = p.id AND o.circle_id = p.circle_id);

INSERT INTO org_members (profile_id, member_type, pocket_id, full_name, phone)
SELECT p.id, 'pocket', p.pocket_id, COALESCE(p.full_name, 'Member'), p.phone
  FROM profiles p
 WHERE p.pocket_id IS NOT NULL
   AND p.is_active
   AND NOT EXISTS (
     SELECT 1 FROM org_members o
      WHERE o.profile_id = p.id AND o.pocket_id = p.pocket_id);

-- ═══════════════════════════════════════════════════════════════════════════
-- §3 VERIFICATION — read every status.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_gap    BIGINT;
  n_ic     BIGINT;
  n_dup    BIGINT;
  n_circle BIGINT;
  v_p      UUID;
  v_c      UUID;
  v_before BIGINT;
  v_after  BIGINT;
BEGIN
  SELECT count(*) INTO n_gap FROM profiles p
   WHERE p.is_active AND p.circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM org_members o
                      WHERE o.profile_id=p.id AND o.circle_id=p.circle_id);
  RAISE NOTICE '%  §2 circle profiles still missing a roster row: %',
    CASE WHEN n_gap=0 THEN 'OK  ' ELSE 'FAIL' END, n_gap;

  SELECT count(*) INTO n_ic FROM profiles p
   WHERE p.is_active AND p.is_circle_incharge AND p.circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM org_members o
                      WHERE o.profile_id=p.id AND o.circle_id=p.circle_id);
  RAISE NOTICE '%  §2 In-Charges missing from their own roster: %',
    CASE WHEN n_ic=0 THEN 'OK  ' ELSE 'FAIL' END, n_ic;

  -- ⚠️ NOBODY TWICE. A backfill that inserted a second row for somebody who
  -- already had one would also close the gap above, and would double every
  -- count that reads the roster.
  SELECT count(*) INTO n_dup FROM (
    SELECT profile_id FROM org_members
     WHERE profile_id IS NOT NULL
     GROUP BY profile_id HAVING count(*) > 1) x;
  RAISE NOTICE '%  §2 people holding more than one roster row: %',
    CASE WHEN n_dup=0 THEN 'OK  ' ELSE 'FAIL' END, n_dup;

  SELECT count(*) INTO n_circle FROM org_members WHERE member_type='circle';
  RAISE NOTICE 'INFO §2 circle roster rows now: %', n_circle;

  -- ── §3 AND THE TRIGGER ITSELF, EXERCISED ────────────────────────────────
  -- The backfill closes today's gap; only the trigger stops it reopening. This
  -- moves somebody to another circle and asserts the row followed, which is
  -- also the interchangeability the owner described.
  SELECT p.id, p.circle_id INTO v_p, v_c FROM profiles p
   WHERE p.is_active AND p.circle_id IS NOT NULL AND NOT p.is_circle_incharge
   LIMIT 1;
  SELECT c.id INTO v_c FROM circles c WHERE c.id <> v_c AND c.is_active LIMIT 1;

  IF v_p IS NOT NULL AND v_c IS NOT NULL THEN
    PERFORM set_config('muqaddim.privileged_op', 'on', true);
    UPDATE profiles SET circle_id = v_c WHERE id = v_p;

    SELECT count(*) INTO v_after FROM org_members
     WHERE profile_id = v_p AND circle_id = v_c AND member_type='circle';
    RAISE NOTICE '%  §3 moving somebody moves their roster row: %',
      CASE WHEN v_after=1 THEN 'OK  ' ELSE 'FAIL' END, v_after;

    -- And a profile with no row at all gets one made.
    DELETE FROM org_members WHERE profile_id = v_p;
    SELECT count(*) INTO v_before FROM org_members WHERE profile_id = v_p;
    UPDATE profiles SET circle_id = (SELECT id FROM circles
                                      WHERE id <> v_c AND is_active LIMIT 1)
     WHERE id = v_p;
    SELECT count(*) INTO v_after FROM org_members WHERE profile_id = v_p;
    RAISE NOTICE '%  §3 a missing roster row is created: % -> %',
      CASE WHEN v_before=0 AND v_after=1 THEN 'OK  ' ELSE 'FAIL' END,
      v_before, v_after;

    RAISE EXCEPTION 'rollback the trigger exercise';
  END IF;
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM <> 'rollback the trigger exercise' THEN
    RAISE NOTICE 'FAIL §3 %', SQLERRM;
  END IF;
END
$v$;

COMMIT;
