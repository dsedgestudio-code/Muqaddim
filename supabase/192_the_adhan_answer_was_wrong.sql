-- 192 — THE ADHAN ANSWER WAS WRONG, AND IT IS STILL ON HIS SCREEN.
--
-- ── ⚠️ THIS PATCH EXISTS BECAUSE 191 GUESSED ──────────────────────────────
--
-- 191 §6 told Farooq the adhan was a switch, not a fault: "the reminders are
-- OFF for every prayer until you switch them on … if they are already on and
-- it still does not ring, tell us and we will dig properly, because then it is
-- a real fault."
--
-- He had already told us. The owner relayed it in the same words: "I joined
-- with my default time on for the Azan thing, and it wasn't working."
--
-- So we dug, and there were three faults, none of them a switch:
--
--   1. Every failure went to a `debugPrint`, which a release build does not
--      print. The scheduler could fail completely and the screen would show
--      the switches on and say nothing. That is why it looked like nothing
--      was wrong — nothing was ABLE to say anything was wrong.
--
--   2. `reschedule` cancelled the existing week of alarms BEFORE the check
--      that decides whether it can schedule a new one. Any bail-out after
--      that point left the person with fewer alarms than they started with.
--
--   3. `exactAllowWhileIdle` THROWS on Android without the
--      SCHEDULE_EXACT_ALARM permission, which recent Android does not grant
--      by default, and there was no fallback. The throw took the whole
--      arming with it. It now asks for the permission and drops to
--      `inexactAllowWhileIdle` when refused, which fires within a few
--      minutes rather than not at all.
--
-- All three are fixed in `ed3ba1a`.
--
-- ── ⚠️ AND THIS ANSWER DOES NOT OVER-CLAIM EITHER ─────────────────────────
--
-- The fix is verified on the instants (Fajr 05:01, Maghrib 18:38, Isha 19:55
-- for Karachi) and in tests. It has NOT been run on a real Android phone with
-- the screen off, which is the only place an OS alarm is genuinely proven.
-- Saying "fixed" flatly is how 191 got here. The reply says what was wrong,
-- says it is fixed, and asks him to say so if it still does not ring — which
-- is the sentence 191 should have led with instead of a theory.
--
-- Status stays `seen`, not `resolved`: this one report carries TWO asks, and
-- the second — locking a prayer until its time has come — is being built now
-- and is not in anyone's hands yet. Marking it resolved would close the
-- prayer-lock half by accident.
--
-- English, because Farooq writes in English. Same rule 191 used.

BEGIN;

-- ═══════════════════════════════════════════════════════════════════════════
-- §1 The report itself.
--
-- Matched on '%adhan%', which is how 191 found it — one report, and the
-- assertion in §2 is what keeps that true.
-- ═══════════════════════════════════════════════════════════════════════════

UPDATE problem_reports SET
  status     = 'seen',
  updated_at = NOW(),
  nazim_note =
    'Correcting our last answer — it was wrong, and you were right. We told '
    'you the adhan was only a switch. You had already said yours were on, and '
    'they were. Three real faults, all now fixed. First, every failure in the '
    'alarm scheduler was written somewhere a release build does not print, so '
    'it could fail completely while the screen still showed your switches on '
    'and said nothing — which is exactly what you saw. Second, it cancelled '
    'the week of alarms it had already set BEFORE checking whether it could '
    'set new ones, so a failure left you with fewer alarms than before. '
    'Third, newer Android refuses exact alarms unless the app asks for '
    'permission, and the app did not ask and had nothing to fall back on, so '
    'the whole thing gave up silently. It now asks, and falls back to an '
    'alarm that fires within a few minutes if permission is refused. The '
    'screen also tells you now when an alarm could not be set, instead of '
    'looking fine. This is in the next update — if it still does not ring '
    'after that, tell us again, because we have not yet been able to test it '
    'on a phone overnight with the screen off. On locking a prayer until its '
    'time has come: that is being built now, exactly as you described it.'
WHERE message ILIKE '%adhan%';

-- ═══════════════════════════════════════════════════════════════════════════
-- §2 VERIFICATION
--
-- ⚠️ AN UPDATE WITH NO WHERE-CLAUSE ASSERTION IS A GUESS. 191 matched this
--    same pattern and nothing checked that it hit one row rather than three
--    or none. `GET DIAGNOSTICS` is the cheapest way to find out, and a
--    mismatch aborts rather than committing a reply onto the wrong report.
-- ═══════════════════════════════════════════════════════════════════════════
DO $v$
DECLARE
  n_hit BIGINT; n_stale BIGINT; n_open BIGINT; n_noted BIGINT; n_total BIGINT;
BEGIN
  SELECT count(*) INTO n_hit FROM problem_reports WHERE message ILIKE '%adhan%';
  IF n_hit <> 1 THEN
    RAISE EXCEPTION 'FAIL  expected exactly 1 adhan report, found %', n_hit;
  END IF;
  RAISE NOTICE 'OK    one adhan report, and it is the one that was answered';

  -- The sentence 191 left behind. If any of it survives, the UPDATE above
  -- did not land on the row it was written for.
  SELECT count(*) INTO n_stale FROM problem_reports
   WHERE nazim_note ILIKE '%reminders are OFF for every prayer%';
  RAISE NOTICE '%  the old "it is only a switch" answer is gone: % left',
    CASE WHEN n_stale = 0 THEN 'OK  ' ELSE 'FAIL' END, n_stale;

  -- And the new one names the fault rather than a setting.
  SELECT count(*) INTO n_stale FROM problem_reports
   WHERE nazim_note ILIKE '%Three real faults%';
  RAISE NOTICE '%  the correction is in place: %',
    CASE WHEN n_stale = 1 THEN 'OK  ' ELSE 'FAIL' END, n_stale;

  -- Nothing else moved.
  SELECT count(*) INTO n_total FROM problem_reports;
  SELECT count(*) INTO n_open  FROM problem_reports WHERE status = 'open';
  SELECT count(*) INTO n_noted FROM problem_reports
   WHERE nazim_note IS NOT NULL AND length(btrim(nazim_note)) > 0;
  RAISE NOTICE '%  still none unread: % of % answered, % open',
    CASE WHEN n_open = 0 AND n_noted = n_total THEN 'OK  ' ELSE 'FAIL' END,
    n_noted, n_total, n_open;
END
$v$;

COMMIT;
