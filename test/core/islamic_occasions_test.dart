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
}
