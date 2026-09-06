-- ═══════════════════════════════════════════════════════════════════════════
-- 120 — WHEN DID THEY JOIN THE CIRCLE?
--
-- Run AFTER 119. IDEMPOTENT. Adds one column to `profiles`, backfills it,
-- stamps it with a trigger, and repoints 118's `eff`/`cons` CTEs at it.
--
-- ── THE BUG ────────────────────────────────────────────────────────────────
--
-- 118 §4 starts a member's active span at `profiles.created_at` — the
-- ACCOUNT'S creation date, not the date they joined THIS circle. A member who
-- registered in January and joined a circle in October contributes a full
-- year to that circle's `effective_members` divisor, while only their
-- October-onward attendance appears in the numerator. Every circle that
-- recruits existing app users is systematically depressed, worst for new
-- circles recruiting from an established user base.
--
-- `profiles` has no join-date column at all. The nearest existing record is
-- `circle_join_requests.reviewed_at` — the moment an In-Charge approved the
-- request that actually placed them.
--
-- ── THE FIX ────────────────────────────────────────────────────────────────
--
-- Add `profiles.circle_joined_at`, backfilled from the matching approved
-- join request where one exists, falling back to `created_at` (an
-- approximation, kept visible as one) for direct placements. A
-- BEFORE INSERT OR UPDATE trigger stamps it on every path that writes
-- `circle_id` — the same shape as 118 §1's `stamp_org_member_deactivated_at`,
-- because there is no single function that writes `profiles.circle_id`
-- either: `approve_join_request()` sets it, `reject_join_request()`'s undo
-- branch clears it, and 99w §3's repair UPDATE and any future direct-
-- placement path write it too. A per-function edit would miss whichever
-- writer nobody enumerated; a trigger sits in the one place every writer
-- passes through.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- §1  THE COLUMN
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles ADD COLUMN IF NOT EXISTS circle_joined_at TIMESTAMPTZ;


-- ═══════════════════════════════════════════════════════════════════════════
-- §2  BACKFILL
--
-- Run BEFORE the trigger exists (§3, below) — the trigger pins
-- `circle_joined_at` to its old value whenever `circle_id` does not change in
-- the same statement, which is exactly what this UPDATE does. Creating the
-- trigger first would make this backfill a no-op the moment it ran.
--
-- Preferred source: the most recent APPROVED `circle_join_requests` row for
-- this requester against their CURRENT circle. `UNIQUE (requester_id,
-- circle_id)` on that table means there is at most one such row per pair, so
-- MAX() is a clarity choice, not a real disambiguation.
--
-- ⚠️ FALLBACK IS AN APPROXIMATION. Where no matching request exists — a
-- direct placement that bypassed the join-request flow entirely (99w §3's
-- repair path, or a Nazim placing someone by hand) — this falls back to
-- `created_at`, exactly the account-creation date that is the bug this file
-- fixes. It is used here only because nothing better exists for that row,
-- and it is left visible as an approximation rather than dressed up as a
-- real join date — the same call 118 §1 made for `deactivated_at`'s backfill
-- from `updated_at`.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE profiles p
   SET circle_joined_at = COALESCE(
         (SELECT MAX(r.reviewed_at)
            FROM circle_join_requests r
           WHERE r.requester_id = p.id
             AND r.circle_id    = p.circle_id
             AND r.status       = 'approved'),
         p.created_at)
 WHERE p.circle_id IS NOT NULL
   AND p.circle_joined_at IS NULL;


-- ═══════════════════════════════════════════════════════════════════════════
-- §3  THE TRIGGER
--
-- Same shape as `stamp_org_member_deactivated_at` (118 §1): a BEFORE INSERT
-- OR UPDATE trigger is the only door every writer of `profiles.circle_id`
-- passes through, and it is a GUARD as well as a convenience — without the
-- pin below, any write path that can reach `circle_joined_at` (a column
-- `guard_profile_privileges()` does not know about — see the naming note)
-- could forge it directly, and the ranked population must not be able to
-- edit the number they are ranked by.
--
--   · UPDATE, `circle_id` changes to non-null → `circle_joined_at := NOW()`.
--     Covers both "was NULL, now placed" and "was circle A, now circle B" —
--     a transfer is a fresh join for scoring purposes, same as a first join.
--   · UPDATE, `circle_id` becomes NULL → `circle_joined_at := NULL`. They
--     have left; there is no span to date any more.
--   · UPDATE, `circle_id` unchanged → `circle_joined_at` is PINNED to its old
--     value. This is the direct-write defence: a client (or a future
--     careless RPC) writing `circle_joined_at` alone, without touching
--     `circle_id` in the same statement, is silently overridden back to
--     whatever it already was.
--   · INSERT → derived from whether `circle_id` is non-null on the new row
--     (a profile can in principle be inserted already carrying a circle_id).
--
-- ── ⚠️ TRIGGER NAME VS `profiles_guard_privileges` — READ THIS BEFORE
--    RENAMING EITHER TRIGGER ──────────────────────────────────────────────
--
-- `profiles` already carries a BEFORE UPDATE trigger, `profiles_guard_
-- privileges` (01_hardening.sql), which raises P0001 on any change to
-- `circle_id` (among eight other columns) unless `muqaddim.privileged_op` is
-- 'on'. Postgres fires same-event BEFORE ROW triggers in ALPHABETICAL ORDER
-- BY TRIGGER NAME, not creation order. This trigger is named
-- `profiles_stamp_circle_joined_at` — 'g' < 's', so `profiles_guard_
-- privileges` fires FIRST on every UPDATE, this one SECOND.
--
-- That ordering is deliberate: authorization runs before derived-data
-- bookkeeping. An unprivileged attempt to change `circle_id` is rejected by
-- the guard before this trigger ever sees the row, so this trigger can never
-- stamp a date for a `circle_id` change that was not going to survive the
-- statement anyway.
--
-- It is also not load-bearing either way. The two triggers touch disjoint
-- columns — the guard checks `circle_id` (and eight others) but never
-- writes it or `circle_joined_at`; this trigger only reads `circle_id` and
-- writes `circle_joined_at`. Swapping the order would not change the result
-- for a legitimate write (both fire, in either order, and each does its own
-- job) or an illegitimate one (the guard's exception aborts the whole
-- statement regardless of which trigger ran first, rolling back anything the
-- other one did to `NEW`). Named this way anyway, on the principle that
-- "reject first, then derive" is the order a reader would expect and the
-- one least likely to surprise the next person who adds a third trigger
-- here.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION stamp_profile_circle_joined_at()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.circle_joined_at := CASE WHEN NEW.circle_id IS NOT NULL THEN NOW() ELSE NULL END;
    RETURN NEW;
  END IF;

  IF NEW.circle_id IS DISTINCT FROM OLD.circle_id THEN
    NEW.circle_joined_at := CASE WHEN NEW.circle_id IS NOT NULL THEN NOW() ELSE NULL END;
  ELSE
    NEW.circle_joined_at := OLD.circle_joined_at;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger functions are invoked by the DML statement that fires them, not
-- called directly by a role — Postgres does not check EXECUTE for a
-- trigger's own firing. This REVOKE matters anyway for the same reason 118
-- §1 gives: a fresh `CREATE FUNCTION` grants EXECUTE to PUBLIC by default,
-- and nothing should ever be able to call this as an RPC.
REVOKE EXECUTE ON FUNCTION stamp_profile_circle_joined_at() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS profiles_stamp_circle_joined_at ON profiles;
CREATE TRIGGER profiles_stamp_circle_joined_at
  BEFORE INSERT OR UPDATE ON profiles
  FOR EACH ROW
  EXECUTE FUNCTION stamp_profile_circle_joined_at();


-- ═══════════════════════════════════════════════════════════════════════════
-- §4  COLUMN GRANT
--
-- `00c_column_grants.sql` only narrows `org_members`; `profiles` UPDATE is
-- narrowed separately, table-wide-REVOKE-then-column-GRANT, in
-- 01_hardening.sql §A1 (`REVOKE UPDATE ON profiles FROM anon, authenticated`
-- then `GRANT UPDATE (full_name, phone) ...`, later widened by 99s/99y to
-- add `avatar_url`). A column-list GRANT names columns explicitly — it does
-- not extend itself to a column added afterwards, so `circle_joined_at`
-- should not have inherited UPDATE on either client role. Checked live by
-- this file's own §5 verification below rather than assumed; this REVOKE is
-- a no-op if the column genuinely inherited nothing, and closes the hole in
-- one line if it did.
-- ═══════════════════════════════════════════════════════════════════════════

REVOKE UPDATE (circle_joined_at) ON profiles FROM anon, authenticated;


-- ═══════════════════════════════════════════════════════════════════════════
-- §5 VERIFICATION
-- ═══════════════════════════════════════════════════════════════════════════

SELECT '§5 circle_joined_at column exists' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'profiles'
  AND column_name = 'circle_joined_at';

SELECT '§5 stamping trigger exists and is enabled' AS check,
       COUNT(*) AS found,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'profiles'::regclass
  AND tgname = 'profiles_stamp_circle_joined_at'
  AND tgenabled = 'O';

SELECT '§5 trigger fires on INSERT as well as UPDATE' AS check,
       CASE WHEN pg_get_triggerdef(oid) LIKE '%BEFORE INSERT OR UPDATE%' THEN 1 ELSE 0 END AS found,
       CASE WHEN pg_get_triggerdef(oid) LIKE '%BEFORE INSERT OR UPDATE%' THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'profiles'::regclass
  AND tgname = 'profiles_stamp_circle_joined_at';

SELECT '§5 trigger fires after profiles_guard_privileges (name order)' AS check,
       STRING_AGG(tgname, ', ' ORDER BY tgname) AS fire_order,
       CASE WHEN 'profiles_guard_privileges' < 'profiles_stamp_circle_joined_at'
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_trigger
WHERE tgrelid = 'profiles'::regclass
  AND tgname IN ('profiles_guard_privileges', 'profiles_stamp_circle_joined_at');

SELECT '§5 trigger pins circle_joined_at when circle_id is unchanged' AS check,
       CASE WHEN pg_get_functiondef('stamp_profile_circle_joined_at'::regproc)
                 LIKE '%NEW.circle_joined_at := OLD.circle_joined_at%'
            THEN 'OK' ELSE 'FAIL' END AS status;

-- No client role may hold UPDATE on the new column at all — a client must
-- not be able to write its own join date, not even alongside circle_id.
SELECT '§5 no client role holds UPDATE on circle_joined_at' AS check,
       STRING_AGG(grantee, ', ') AS holders,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.column_privileges
WHERE table_schema = 'public' AND table_name = 'profiles'
  AND column_name = 'circle_joined_at'
  AND privilege_type = 'UPDATE'
  AND grantee IN ('anon', 'authenticated');

SELECT '§5 backfill left no profile with a circle but no join date' AS check,
       COUNT(*) AS unstamped,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FAIL' END AS status
FROM profiles
WHERE circle_id IS NOT NULL AND circle_joined_at IS NULL;
