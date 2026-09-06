import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:muqaddim/core/adhan_alarm.dart';
import 'package:muqaddim/core/prayer_schedule.dart';

/// Guards the fix for every prayer alarm firing five hours late.
///
/// [scheduleInstantFor] fed the display helper [atPrayerZone] to
/// `tz.TZDateTime.from`, which reads the source's absolute instant — so the
/// scheduled alarm was the true prayer moment plus five hours, on every
/// device, always. If this test goes red, someone reintroduced
/// `atPrayerZone` (or an equivalent shift) into the scheduling path: the
/// alarm and the printed time must diverge, not agree.
void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
  });

  const lat = 24.8607;
  const lng = 67.0011;

  test('scheduleInstantFor fires at the raw prayer instant, not raw + 5h', () {
    final slot = slotsOf(prayerTimesFor(lat, lng, date: DateTime(2026, 8, 27))).first;

    final scheduled = scheduleInstantFor(slot);

    expect(scheduled.millisecondsSinceEpoch, slot.time.millisecondsSinceEpoch,
        reason: 'the alarm must fire at the real prayer instant');
    expect(
      scheduled.millisecondsSinceEpoch,
      isNot(slot.time.add(pktOffset).millisecondsSinceEpoch),
      reason: 'the alarm must not be shifted by the display offset',
    );
  });

  test('atPrayerZone still shifts the clock for display, unlike scheduling', () {
    final slot = slotsOf(prayerTimesFor(lat, lng, date: DateTime(2026, 8, 27))).first;

    final displayed = atPrayerZone(slot.time);
    final scheduled = scheduleInstantFor(slot);

    // The two helpers serve different roles: display reinterprets the clock,
    // scheduling must not. They disagree by exactly the PKT offset.
    expect(displayed.difference(slot.time.toUtc()), pktOffset);
    expect(scheduled.millisecondsSinceEpoch, slot.time.millisecondsSinceEpoch);
  });
}
