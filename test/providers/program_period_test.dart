import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/programs_provider.dart';

/// The programme browser asks for a period and trusts the window it gets.
///
/// Both ways to get this wrong are silent — no error, just a month with
/// somebody else's programmes in it, or its own last day missing. The offline
/// suite cannot reach Supabase, but it can check the arithmetic that decides
/// what Supabase is asked for, which is where the bug would be.
void main() {
  group('periodWindow', () {
    test('a month starts on the 1st and stops before the next 1st', () {
      final (from, to) = periodWindow(2026, 3);
      expect(from, DateTime(2026, 3, 1));
      expect(to, DateTime(2026, 4, 1));
    });

    test('December rolls into the next January, not into month 13', () {
      final (from, to) = periodWindow(2026, 12);
      expect(from, DateTime(2026, 12, 1));
      expect(to, DateTime(2027, 1, 1));
    });

    test('the window is half-open, so the last day of the month is kept', () {
      final (_, to) = periodWindow(2026, 12);
      // The query is `held_on < to`. A programme on the 31st must fall inside
      // the window; a window ending on the 31st itself would drop it.
      expect(DateTime(2026, 12, 31).isBefore(to), isTrue);
    });

    test('February 29th falls inside a leap year February', () {
      final (from, to) = periodWindow(2028, 2);
      final leapDay = DateTime(2028, 2, 29);
      expect(leapDay.isAfter(from) && leapDay.isBefore(to), isTrue);
    });

    test('a null month is the whole year', () {
      final (from, to) = periodWindow(2026, null);
      expect(from, DateTime(2026, 1, 1));
      expect(to, DateTime(2027, 1, 1));
    });

    test('a year window holds every month of that year and no other', () {
      final (from, to) = periodWindow(2026, null);
      for (var m = 1; m <= 12; m++) {
        final first = DateTime(2026, m, 1);
        expect(!first.isBefore(from) && first.isBefore(to), isTrue,
            reason: 'month $m should be inside the year window');
      }
      expect(DateTime(2025, 12, 31).isBefore(from), isTrue);
      expect(DateTime(2027, 1, 1).isBefore(to), isFalse);
    });
  });
}
