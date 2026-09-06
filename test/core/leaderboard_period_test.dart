import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/leaderboard_period.dart';

/// This file's job is one number, six times: does the Dart agree with
/// `leaderboard_period_index(DATE)` in `supabase/118_leaderboard_engine.sql`?
/// The six cases are copied from that SQL's own §3 verification block —
/// 1 Jan, 10 Jan, 11 Jan, 31 Dec normal year, 29 Feb leap year, 31 Dec leap
/// year — because those are exactly the boundaries an off-by-one hides
/// behind: the first day of a period, the last day of a period, and the
/// short final period (5 days normal, 6 leap).
void main() {
  group('leaderboardPeriodIndex — mirrors the SQL §3 verification exactly', () {
    test('1 Jan is index 0', () {
      expect(leaderboardPeriodIndex(DateTime.utc(2026, 1, 1)), 0);
    });

    test('10 Jan is still index 0', () {
      expect(leaderboardPeriodIndex(DateTime.utc(2026, 1, 10)), 0);
    });

    test('11 Jan is index 1', () {
      expect(leaderboardPeriodIndex(DateTime.utc(2026, 1, 11)), 1);
    });

    test('31 Dec 2026 (normal year) is index 36', () {
      expect(leaderboardPeriodIndex(DateTime.utc(2026, 12, 31)), 36);
    });

    test('29 Feb 2024 (leap year) is index 5', () {
      expect(leaderboardPeriodIndex(DateTime.utc(2024, 2, 29)), 5);
    });

    test('31 Dec 2024 (leap year) is index 36', () {
      expect(leaderboardPeriodIndex(DateTime.utc(2024, 12, 31)), 36);
    });

    // A device's local clock must not change the answer — see the file's own
    // note on why the SQL session is pinned to UTC. This instant is
    // 11 Jan 2026 04:30 in Pakistan (UTC+5) but still 10 Jan 2026 23:30 in
    // UTC, so it must read as period 0, not period 1 — a phone in Karachi
    // and the UTC-pinned server must agree on which period "now" is in.
    test('a late-night PKT instant still resolves by its UTC calendar day',
        () {
      final pktEarlyMorning = DateTime.utc(2026, 1, 10, 23, 30); // 04:30 PKT
      expect(leaderboardPeriodIndex(pktEarlyMorning), 0);
    });

    // Same instant, expressed as the local `DateTime` a device actually hands
    // the app — `.toUtc()` inside the function is what makes this agree with
    // the UTC-only case just above regardless of the machine's own timezone.
    test('a non-UTC DateTime for the same instant gives the same answer', () {
      final asLocal = DateTime.utc(2026, 1, 10, 23, 30).toLocal();
      expect(leaderboardPeriodIndex(asLocal), 0);
    });
  });

  group('leaderboardPeriodStart / leaderboardPeriodIndex round-trip', () {
    test('index 0 round-trips', () {
      expect(
        leaderboardPeriodIndex(leaderboardPeriodStart(2026, 0)),
        0,
      );
    });

    test('index 1 round-trips', () {
      expect(
        leaderboardPeriodIndex(leaderboardPeriodStart(2026, 1)),
        1,
      );
    });

    test('index 36 round-trips in a normal year', () {
      expect(
        leaderboardPeriodIndex(leaderboardPeriodStart(2026, 36)),
        36,
      );
    });

    test('index 36 round-trips in a leap year', () {
      expect(
        leaderboardPeriodIndex(leaderboardPeriodStart(2024, 36)),
        36,
      );
    });
  });

  group('daysUntilNextLeaderboardReveal', () {
    test('reveal is today at the start of a period', () {
      // The 1st and 11th etc. are period starts; "days until next" measures
      // to the START OF THE NEXT period, not this one, so 1 Jan is 10 days
      // out from the 11th.
      expect(daysUntilNextLeaderboardReveal(DateTime.utc(2026, 1, 1)), 10);
    });

    test('one day before the next reveal', () {
      expect(daysUntilNextLeaderboardReveal(DateTime.utc(2026, 1, 10)), 1);
    });

    test('wraps across the year boundary — period 36 to next year’s 0', () {
      // 31 Dec 2026 is the last day of period 36 (a normal year, 5-day final
      // period); the next reveal is 1 Jan 2027, one day out.
      expect(daysUntilNextLeaderboardReveal(DateTime.utc(2026, 12, 31)), 1);
    });

    test('wraps across a leap year boundary too', () {
      // 2024 is a leap year, so period 36 runs 6 days (26–31 Dec); 31 Dec is
      // still its last day and the next reveal is still one day out.
      expect(daysUntilNextLeaderboardReveal(DateTime.utc(2024, 12, 31)), 1);
    });
  });
}
