import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

/// The Ramadan windows written into patch 194 still match the calendar the app
/// computes from.
///
/// ── ⚠️ WHY THE DATES EXIST IN TWO PLACES AT ALL ───────────────────────────
///
/// Postgres has no Hijri calendar, and the Rudad reminder is a `pg_cron` job
/// that has to know whether it is Ramadan before it pushes "your report has not
/// been filed" at an In-Charge in the last ten nights. Reimplementing the Umm
/// al-Qura algorithm in PL/pgSQL would be a second implementation, free to
/// drift from the first and impossible to notice drifting.
///
/// So the windows are SEEDED — generated once from this same `hijri` package —
/// and this test re-derives every row and fails if the two ever disagree. That
/// is the only thing that makes writing the dates down twice safe.
///
/// If this fails, the SQL is wrong, not the package: regenerate §1 of
/// `194_the_rudad_reminder_knows_what_month_it_is.sql`.
void main() {
  test('every seeded Ramadan window matches the Umm al-Qura tables', () {
    final sql = File('supabase/194_the_rudad_reminder_knows_what_month_it_is.sql')
        .readAsStringSync();

    final rows = RegExp(
      r"\((\d{4}), DATE '(\d{4}-\d{2}-\d{2})', DATE '(\d{4}-\d{2}-\d{2})'\)",
    ).allMatches(sql).toList();

    expect(rows, hasLength(21), reason: 'the seed should carry 21 years');

    final cal = HijriCalendar();
    for (final m in rows) {
      final year = int.parse(m.group(1)!);
      final seededStart = DateTime.parse(m.group(2)!);
      final seededEnd = DateTime.parse(m.group(3)!);

      // ⚠️ NORMALISED TO MIDNIGHT AFTER EVERY `add`. `Duration` is absolute
      // elapsed time, so a local `DateTime` crossing a daylight-saving
      // boundary lands at 01:00 rather than 00:00 — which is how this test
      // first failed, on Ramadan 1446, on a machine in Pacific time. The
      // seeded DATES were right; the comparison was wrong. The same hazard in
      // `season_window.dart` was real and is now fixed there too.
      DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

      final g = cal.hijriToGregorian(year, 9, 1);
      // The same one-day sighting lag the client applies — `_sightingLag` in
      // `lib/core/season_window.dart`. Pakistan keeps the day after the tables.
      final expectedStart =
          day(DateTime(g.year, g.month, g.day).add(const Duration(days: 1)));
      final expectedEnd =
          day(expectedStart.add(Duration(days: cal.getDaysInMonth(year, 9))));

      expect(seededStart, expectedStart, reason: 'Ramadan $year starts');
      expect(seededEnd, expectedEnd, reason: 'Ramadan $year ends');
    }
  });

  test('the seed covers the years anybody using this app will see', () {
    final sql = File('supabase/194_the_rudad_reminder_knows_what_month_it_is.sql')
        .readAsStringSync();
    final years = RegExp(r"\((\d{4}), DATE '")
        .allMatches(sql)
        .map((m) => int.parse(m.group(1)!))
        .toList();

    // ⚠️ THE REMINDER FALLS BACK TO "NOT RAMADAN" OUTSIDE THE SEEDED RANGE,
    // which means it quietly resumes pushing during Ramadan once the table
    // runs out. Nineteen years past today is a long runway, and this assertion
    // is what will say so before it becomes a surprise.
    final thisYear = HijriCalendar.now().hYear;
    expect(years.first, lessThanOrEqualTo(thisYear));
    expect(years.last, greaterThanOrEqualTo(thisYear + 15),
        reason: 'top up the seed in 194 before it runs out');
  });
}
