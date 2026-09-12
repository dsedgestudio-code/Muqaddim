import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/adhan_alarm.dart';
import 'package:muqaddim/core/prayer_location.dart';
import 'package:muqaddim/core/prayer_schedule.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// What instants would actually be handed to `zonedSchedule`.
///
/// ⚠️ THE ADHAN DOES NOT RING AND NOTHING SAYS WHY. Every scheduling failure
/// in `AdhanAlarm.reschedule` goes to a `debugPrint`, which is invisible in a
/// release build — so five prayers can fail to arm and the screen looks
/// exactly as it does when they are armed. Before adding any reporting, this
/// asks whether the times being scheduled are even right: a wrong instant
/// would arm alarms for the middle of the night, or for a moment already past,
/// and the second of those is silently skipped by `if (!at.isAfter(now))`.
void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(fallbackTimeZone));
  });

  test('the scheduled instants land on Karachi prayer times', () {
    final now = tz.TZDateTime.now(tz.local);
    final times = prayerTimesFor(OrgLocation.latitude, OrgLocation.longitude,
        date: now);

    // ignore: avoid_print
    print('local zone: ${tz.local.name}   now: $now');

    for (final slot in slotsOf(times)) {
      final at = scheduleInstantFor(slot);
      // ignore: avoid_print
      print('${slot.name.padRight(8)} raw=${slot.time}  '
          'scheduled=$at  (${at.hour.toString().padLeft(2, '0')}:'
          '${at.minute.toString().padLeft(2, '0')} Karachi)');

      // ⚠️ THE REAL ASSERTION. Fajr is before sunrise and Isha is at night;
      // if the zone conversion were wrong by the five-hour PKT offset, these
      // would land in the middle of the afternoon and no reading of the code
      // would have told us.
      expect(at.location.name, tz.local.name);
    }

    final fajr = slotsOf(times).first;
    final fajrAt = scheduleInstantFor(fajr);
    expect(fajrAt.hour, inInclusiveRange(3, 7),
        reason: 'Fajr scheduled at ${fajrAt.hour}h Karachi — the instant '
            'handed to zonedSchedule is wrong, not the permission');

    final isha = slotsOf(times).last;
    final ishaAt = scheduleInstantFor(isha);
    expect(ishaAt.hour, inInclusiveRange(18, 23),
        reason: 'Isha scheduled at ${ishaAt.hour}h Karachi');
  });
}
