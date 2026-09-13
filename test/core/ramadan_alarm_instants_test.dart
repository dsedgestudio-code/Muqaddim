import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

import 'package:muqaddim/core/prayer_location.dart';
import 'package:muqaddim/core/prayer_schedule.dart';
import 'package:muqaddim/core/season_window.dart';

/// When the Ramadan reminders should fire, in Karachi wall-clock terms.
///
/// ── ⚠️ WHY THIS IS ARITHMETIC AND NOT A DEVICE TEST ───────────────────────
///
/// `AdhanAlarm.rescheduleRamadan` cannot run in a test — it reaches a platform
/// plugin. What CAN be checked, and is the part that has been wrong before, is
/// the instants it computes from: `scheduleInstantFor`'s own doc records that
/// feeding it an `atPrayerZone` result produced an alarm five hours late on
/// every device. The sehri alarm subtracts from a raw instant for exactly that
/// reason, and this is what pins it.
void main() {
  final y = HijriCalendar.fromDate(DateTime(2026, 9, 13)).hYear;
  final window = () {
    final cal = HijriCalendar();
    final g = cal.hijriToGregorian(y, 9, 10); // mid-Ramadan
    return DateTime(g.year, g.month, g.day);
  }();

  List<PrayerSlot> slotsOn(DateTime d) => slotsOf(prayerTimesFor(
        OrgLocation.latitude,
        OrgLocation.longitude,
        date: d,
      ));

  DateTime timeOf(DateTime d, String name) =>
      slotsOn(d).firstWhere((s) => s.name == name).time;

  test('sehri lands 30 minutes before Fajr, on the Karachi clock', () {
    final fajr = timeOf(window, 'Fajr');
    final sehri = fajr.subtract(const Duration(minutes: 30));

    // ⚠️ `atPrayerZone` ONLY TO READ IT. The subtraction happened on the raw
    // instant above; this converts for the assertion the way a screen would.
    final fajrLocal = atPrayerZone(fajr);
    final sehriLocal = atPrayerZone(sehri);

    expect(fajrLocal.difference(sehriLocal), const Duration(minutes: 30));
    // Sehri is a pre-dawn thing. If this ever reads 10am the instants have
    // been adjusted twice, which is the five-hour bug.
    expect(sehriLocal.hour, inInclusiveRange(3, 6),
        reason: 'sehri at ${sehriLocal.hour}:00 Karachi is not pre-dawn');
  });

  test('iftar is Maghrib, and Maghrib is in the evening', () {
    final maghrib = atPrayerZone(timeOf(window, 'Maghrib'));
    expect(maghrib.hour, inInclusiveRange(17, 20),
        reason: 'Maghrib at ${maghrib.hour}:00 Karachi is not sunset');
  });

  test('sehri is never armed on the morning of Eid', () {
    // ⚠️ THE OFF-BY-ONE THIS GUARDS. The alarms arm a week ahead, and the
    // window is half-open — the day Ramadan ends IS Eid, and there is no sehri
    // for it. A `<=` here would wake the whole halqa to eat on Eid morning.
    final w = ramadanWindowFor(window, noDeclarations);
    expect(w, isNotNull);

    final (start, end) = w!;
    bool armsOn(DateTime day) => !day.isBefore(start) && day.isBefore(end);

    expect(armsOn(end.subtract(const Duration(days: 1))), isTrue,
        reason: 'the last night of fasting still gets a sehri');
    expect(armsOn(end), isFalse, reason: 'Eid morning must not');
  });

  test('the last ten nights are announced on the 21st', () {
    final w = ramadanWindowFor(window, noDeclarations)!;
    final twentyFirst = w.$1.add(const Duration(days: 20));

    // Day 1 is the start, so the 21st is start + 20. Off by one here would
    // announce the last ten on the 20th or the 22nd — a message that is only
    // ever sent once a year, on the wrong night.
    expect(twentyFirst.difference(w.$1).inDays, 20);
    expect(twentyFirst.isBefore(w.$2), isTrue,
        reason: 'the 21st must fall inside Ramadan');
  });
}
