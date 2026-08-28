import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/prayer_schedule.dart';

/// Guards the fix for prayer times being rendered against the device's clock
/// instead of the clock at the coordinates.
///
/// The bug was invisible on a phone set to PKT and wrong everywhere else, so
/// the only way to catch a regression is to assert on values that do not
/// depend on where this test happens to run.
void main() {
  // Karachi. The organisation's base, and what `prayerTimesFor` defaults to.
  const lat = 24.8607;
  const lng = 67.0011;

  test('prayer times land at plausible Karachi hours, whatever the host TZ', () {
    final times = prayerTimesFor(lat, lng, date: DateTime(2026, 8, 27));
    final byName = {
      for (final s in slotsOf(times)) s.name: atPrayerZone(s.time),
    };

    // Wide windows on purpose: this is asserting "the clock is right", not
    // re-deriving the astronomy. A timezone error moves these by hours.
    void within(String name, int fromHour, int toHour) {
      final h = byName[name]!.hour;
      expect(h, inInclusiveRange(fromHour, toHour),
          reason: '$name at ${byName[name]} is not a plausible $name');
    }

    within('Fajr', 3, 6);
    within('Dhuhr', 11, 14);
    within('Asr', 15, 18);
    within('Maghrib', 17, 20);
    within('Isha', 19, 22);
  });

  test('the five prayers stay in order once converted', () {
    final slots = slotsOf(prayerTimesFor(lat, lng, date: DateTime(2026, 1, 15)));
    final converted = [for (final s in slots) atPrayerZone(s.time)];

    for (var i = 1; i < converted.length; i++) {
      expect(converted[i].isAfter(converted[i - 1]), isTrue,
          reason: '${slots[i].name} must come after ${slots[i - 1].name}');
    }
  });

  test('conversion shifts the clock, never the instant', () {
    final slot = slotsOf(prayerTimesFor(lat, lng)).first;
    // Same moment in time, read on a different clock — so the difference from
    // UTC is exactly the offset and nothing has been silently re-computed.
    expect(atPrayerZone(slot.time).difference(slot.time.toUtc()), pktOffset);
  });
}
