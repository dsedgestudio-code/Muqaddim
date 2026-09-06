/// The leaderboard's period arithmetic, computed on-device.
///
/// Spec §3 (docs/superpowers/specs/2026-09-03-leaderboards-design.md) says the
/// "next ranking in X days" countdown must work offline, the same way this app
/// computes prayer times on-device rather than asking a server — see
/// `lib/core/prayer_schedule.dart`. So this file must produce EXACTLY the same
/// answer as `leaderboard_period_index(DATE)` / `leaderboard_period_start(INT,
/// INT)` in `supabase/118_leaderboard_engine.sql` §3 for every day of the
/// year, or the countdown drifts out of step with the server's own reveal.
///
/// Everything here takes the date as an argument rather than reading
/// `DateTime.now()` itself — same discipline as `prayer_schedule.dart` — so
/// the arithmetic is testable and a caller (a preview golden, a widget test)
/// can pin the clock.
library;

/// ⚠️ THE SQL SESSION IS PINNED TO UTC, AND THIS MUST MATCH IT.
///
/// `118_leaderboard_engine.sql` runs with `SET TimeZone = 'UTC'` — the file's
/// own comment says a member created near midnight resolved to a different
/// day under `UTC` than under `Asia/Karachi`, and that was reproduced live.
/// `leaderboard_period_index` takes a bare `DATE`, which carries no zone of
/// its own, but every caller that produces "today" as a `DATE` — including
/// `CURRENT_DATE` inside `leaderboard_current_season()` — resolves it against
/// that pinned UTC session.
///
/// A phone reading its OWN local "today" would disagree with the server for
/// part of the day whenever the device's zone is not UTC — which, for an
/// organisation based in Pakistan (UTC+5), is every single day: at 11pm UTC
/// (4am PKT the next day) the phone's calendar has already turned over while
/// the server's has not. So every function below normalises its input with
/// `.toUtc()` before reading year/month/day off it, deliberately NOT the
/// device's local time and NOT `pktOffset` from `prayer_schedule.dart` (that
/// offset exists to print a prayer time correctly for a human reading a
/// clock, not to agree with a database session — using it here would
/// reintroduce exactly the mismatch this file exists to avoid).
DateTime _asUtcDate(DateTime day) {
  final d = day.toUtc();
  return DateTime.utc(d.year, d.month, d.day);
}

/// Mirrors `leaderboard_period_index(DATE)`:
/// `(EXTRACT(DOY FROM p_day)::int - 1) / 10`, integer division. Valid output
/// is 0..36 for any real calendar date.
int leaderboardPeriodIndex(DateTime day) {
  final d = _asUtcDate(day);
  final dayOfYear = d.difference(DateTime.utc(d.year, 1, 1)).inDays + 1;
  return (dayOfYear - 1) ~/ 10;
}

/// Mirrors `leaderboard_period_start(INT, INT)`: the first UTC day of period
/// [index] within [year].
///
/// ⚠️ ASSERTS ON AN OUT-OF-RANGE INDEX RATHER THAN RETURNING A PLAUSIBLE DATE
/// — the SQL function raises for the same reason (see its comment): a caller
/// asking for index 37 has a bug, and silently returning a date in the
/// following year would let that bug round-trip back through
/// [leaderboardPeriodIndex] as 0, not 37, hiding the mistake instead of
/// surfacing it. Valid indices are 0..36, exactly as the SQL enforces.
DateTime leaderboardPeriodStart(int year, int index) {
  assert(index >= 0 && index <= 36,
      'leaderboardPeriodStart: period index $index is out of range (valid 0..36)');
  return DateTime.utc(year, 1, 1).add(Duration(days: index * 10));
}

/// Days remaining until the next reveal, counting from [now]. 0 means the
/// reveal is today.
///
/// Handles the year-end wrap without a special case in the caller: period 36
/// is the season's last (5 days in a normal year, 6 in a leap one — see the
/// SQL's own §3 verification), and the period after it is period 0 of the
/// following year, which starts 1 January exactly as
/// `leaderboardPeriodStart(year + 1, 0)` computes.
int daysUntilNextLeaderboardReveal(DateTime now) {
  final today = _asUtcDate(now);
  final index = leaderboardPeriodIndex(today);
  final nextIndex = index + 1;
  final nextStart = nextIndex > 36
      ? leaderboardPeriodStart(today.year + 1, 0)
      : leaderboardPeriodStart(today.year, nextIndex);
  return nextStart.difference(today).inDays;
}
