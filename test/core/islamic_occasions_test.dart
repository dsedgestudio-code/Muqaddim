import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

import 'package:muqaddim/core/islamic_calendar.dart';

/// What is coming, and when.
///
/// The Islamic date screen ended at the last day of the month and then showed
/// a third of a screen of nothing. This is what fills it — and it is the half
/// of that screen with actual rules in it, so it lives in `core` and is tested
/// without a widget, like everything else in that file.
void main() {
  final cal = HijriCalendar();

  /// The Gregorian day a Hijri date falls on, as the package computes it —
  /// the same source the production code uses, so this asserts the SHAPE of
  /// the answer rather than re-deriving the Umm al-Qura table by hand and
  /// hard-coding dates that would rot.
  DateTime on(int y, int m, int d) {
    final g = cal.hijriToGregorian(y, m, d);
    return DateTime(g.year, g.month, g.day);
  }

  test('only observances no school disputes are listed', () {
    final names = islamicOccasions.map((o) => o.name).toList();
    expect(names, hasLength(6));
    expect(names, contains('Eid ul-Fitr'));
    expect(names, contains('Eid ul-Adha'));
    expect(names, contains('Day of Arafah'));

    // ⚠️ ABSENT ON PURPOSE, PENDING THE ORGANISATION'S OWN POSITION. If one of
    // these is ever added it must be a decision somebody made, not a line that
    // drifted in — which is what this assertion is for.
    expect(names, isNot(contains('Mawlid')));
    expect(names, isNot(contains('Shab-e-Barat')));
    expect(names, isNot(contains('Laylat al-Qadr')));
  });

  test('the soonest comes first', () {
    final list = upcomingOccasions(DateTime(2026, 9, 13));
    expect(list, hasLength(4));
    for (var i = 1; i < list.length; i++) {
      expect(list[i].gregorian.isAfter(list[i - 1].gregorian), isTrue);
    }
    expect(list.every((u) => u.daysAway >= 0), isTrue);
  });

  test('an observance happening today is in the list, at zero days', () {
    // Ashura of whatever Hijri year 13 September 2026 falls in.
    final y = HijriCalendar.fromDate(DateTime(2026, 9, 13)).hYear;
    final ashura = on(y, 1, 10);

    final list = upcomingOccasions(ashura, limit: 6);
    expect(list.first.occasion.name, 'Ashura');
    expect(list.first.daysAway, 0,
        reason: 'today\'s observance must not vanish at some hour of the day');
  });

  test('the day after an observance, it is behind you', () {
    final y = HijriCalendar.fromDate(DateTime(2026, 9, 13)).hYear;
    final ashura = on(y, 1, 10);

    final list = upcomingOccasions(ashura.add(const Duration(days: 1)), limit: 6);

    // ⚠️ NOT `isNot(contains('Ashura'))` — THE FIRST DRAFT ASSERTED THAT AND
    // THE TEST WAS WRONG, NOT THE CODE. Six entries reach into the next Hijri
    // year, where Ashura appears again and should. What must be true is that
    // yesterday's Ashura is gone: it is no longer next, and the only one left
    // is a year out.
    expect(list.first.occasion.name, isNot('Ashura'));
    for (final u in list.where((u) => u.occasion.name == 'Ashura')) {
      expect(u.daysAway, greaterThan(300));
    }
  });

  test('the list never runs short at the end of the Hijri year', () {
    // ⚠️ THE BUG THIS EXISTS FOR. Generating only the CURRENT Hijri year
    // empties this section as the year runs out — by Dhu al-Hijjah there is
    // nothing left in it, which is precisely when somebody is looking for
    // what comes next. Standing on the last observance of the year must still
    // return a full list, out of the year after.
    final y = HijriCalendar.fromDate(DateTime(2026, 9, 13)).hYear;
    final lastOfYear = on(y, 12, 10); // Eid ul-Adha

    final list = upcomingOccasions(lastOfYear, limit: 4);
    expect(list, hasLength(4));
    expect(list.first.occasion.name, 'Eid ul-Adha');
    expect(list[1].occasion.name, 'Islamic New Year',
        reason: 'the next one is in the following Hijri year');
  });

  group('what the grid marks', () {
    final y = HijriCalendar.fromDate(DateTime(2026, 9, 13)).hYear;

    test('a month with an observance names it on the right day', () {
      final marks = hijriDayMarks(y, 1); // Muharram
      expect(marks[1], 'Islamic New Year');
      expect(marks[10], 'Ashura');
      expect(marks[11], isNull);
    });

    test('a month with none is empty, not half-filled', () {
      expect(hijriDayMarks(y, 4), isEmpty); // Rabi' al-Thani
    });

    test('Ramadan marks the whole last ten, and picks no single night', () {
      final marks = hijriDayMarks(y, 9);
      final days = HijriCalendar().getDaysInMonth(y, 9);

      expect(marks[1], 'Ramadan begins');
      expect(marks[20], isNull, reason: 'the last ten begin on the 21st');

      for (var d = 21; d <= days; d++) {
        expect(marks[d], 'Last ten nights', reason: 'day $d');
      }

      // ⚠️ THE WHOLE POINT. Laylat al-Qadr is sought among the odd nights of
      // the last ten; naming the 27th alone would assert something the
      // sources do not, and the owner's instruction was to mark the ten.
      expect(marks.values, isNot(contains('Laylat al-Qadr')));
      expect(marks[27], 'Last ten nights');
    });

    test('the last ten follow a 29-day Ramadan rather than assuming 30', () {
      // Scan a few years for a 29-day Ramadan; the tables contain both
      // lengths, and a hard-coded 30 would leave a phantom mark on day 30 of
      // a month that has no day 30.
      for (var yy = y; yy < y + 12; yy++) {
        final days = HijriCalendar().getDaysInMonth(yy, 9);
        if (days != 29) continue;

        final marks = hijriDayMarks(yy, 9);
        expect(marks[29], 'Last ten nights');
        expect(marks[30], isNull,
            reason: 'Ramadan $yy has 29 days — there is no 30th to mark');
        return;
      }
      fail('no 29-day Ramadan in twelve years — check the assumption');
    });
  });
}

