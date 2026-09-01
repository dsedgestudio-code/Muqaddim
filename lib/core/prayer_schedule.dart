/// Today's prayers as a list, and which one is next.
///
/// Pulled out of the screen so the awkward part — what "next" means at 11pm,
/// when every prayer today has already passed — is testable without pumping a
/// widget. Everything takes the time as an argument; nothing reads
/// `DateTime.now()` on its own.
///
/// Fully offline (rule 14): `adhan` computes from coordinates and a date with
/// no network call.
library;

import 'package:adhan/adhan.dart';

/// One prayer, named and timed.
typedef PrayerSlot = ({Prayer prayer, String name, DateTime time});


/// Pakistan Standard Time. Fixed at UTC+5 — PKT has observed no DST since
/// 2009, so a fixed offset is correct rather than merely convenient.
const Duration pktOffset = Duration(hours: 5);

/// Re-express an `adhan` result as wall-clock time AT THE COORDINATES.
///
/// ⚠️ THE APP SHOWED THE WRONG PRAYER TIMES ON ANY DEVICE NOT SET TO PKT.
/// `adhan` returns each prayer as a correct INSTANT, but tagged as local time
/// for whatever zone the device is in. The coordinates are Karachi's, so on a
/// phone set to, say, UTC-7 the header read "Fajr 4:52 PM" — the right moment,
/// rendered against the wrong clock. On a phone in Pakistan it was right,
/// which is exactly why it survived this long.
///
/// Every screen that PRINTS a prayer time must pass it through this. Comparing
/// times (which is next, which is now) still uses the raw instants, because
/// those were never wrong.
DateTime atPrayerZone(DateTime instant, {Duration offset = pktOffset}) =>
    instant.toUtc().add(offset);

/// The five daily prayers, in order.
///
/// Sunrise is deliberately absent. `adhan` reports it and it is useful for
/// knowing when Fajr ends, but it is not a prayer and listing it among the
/// five invites someone to pray it.
const _named = <(Prayer, String)>[
  (Prayer.fajr, 'Fajr'),
  (Prayer.dhuhr, 'Dhuhr'),
  (Prayer.asr, 'Asr'),
  (Prayer.maghrib, 'Maghrib'),
  (Prayer.isha, 'Isha'),
];

/// Karachi method, Hanafi madhab — the organisation's base.
///
/// The method sets the Fajr and Isha twilight angles and the madhab sets when
/// Asr begins, so both are deliberate choices rather than library defaults.
/// Getting them wrong shifts real prayer times by tens of minutes.
PrayerTimes prayerTimesFor(
  double latitude,
  double longitude, {
  DateTime? date,
  CalculationMethod method = CalculationMethod.karachi,
  Madhab madhab = Madhab.hanafi,
}) {
  final params = method.getParameters()..madhab = madhab;
  final coords = Coordinates(latitude, longitude);
  final on = date ?? DateTime.now();

  return PrayerTimes(
    coords,
    DateComponents(on.year, on.month, on.day),
    params,
  );
}

/// The five prayers of [times], in order.
///
/// ⚠️ MEMOISED ON THE `PrayerTimes` INSTANCE. This rebuilt the list on every
/// call, and the callers are in the one path that ticks: the dashboard
/// countdown rebuilds once a second, `nextPrayerAfter` calls this twice and
/// `currentPrayer` once more — fifteen list allocations a second, on the
/// cheapest phone the app targets, for a value that cannot change while the
/// day does not.
///
/// An `Expando` rather than a field because `PrayerTimes` comes from `adhan`
/// and cannot be extended; keyed on identity, so a new day's `PrayerTimes`
/// computes fresh and the old entry is collected with it.
final _slotCache = Expando<List<PrayerSlot>>('prayerSlots');

List<PrayerSlot> slotsOf(PrayerTimes times) => _slotCache[times] ??= [
      for (final (prayer, name) in _named)
        (prayer: prayer, name: name, time: times.timeForPrayer(prayer)!),
    ];

/// The next prayer after [now], and how long until it.
///
/// ⚠️ AFTER ISHA THE NEXT PRAYER IS TOMORROW'S FAJR. `adhan`'s own
/// `nextPrayer()` returns `Prayer.none` for the rest of the night, which would
/// leave the countdown blank from Isha until midnight — the hours when someone
/// most wants to know when Fajr is. This rolls over to the next day instead.
///
/// [tomorrow] is the same location's times for the following day; the caller
/// computes it because this stays free of any clock or coordinate of its own.
({PrayerSlot slot, Duration until, bool isTomorrow}) nextPrayerAfter(
  PrayerTimes today,
  PrayerTimes tomorrow,
  DateTime now,
) {
  for (final slot in slotsOf(today)) {
    if (slot.time.isAfter(now)) {
      return (slot: slot, until: slot.time.difference(now), isTomorrow: false);
    }
  }

  final fajr = slotsOf(tomorrow).first;
  return (slot: fajr, until: fajr.time.difference(now), isTomorrow: true);
}

/// The prayer whose window is currently open — the one that has begun and
/// whose successor has not.
///
/// Null before Fajr, when the previous day's Isha is technically still current
/// but highlighting it on today's list would be misleading.
PrayerSlot? currentPrayer(PrayerTimes today, DateTime now) {
  PrayerSlot? current;
  for (final slot in slotsOf(today)) {
    if (slot.time.isAfter(now)) break;
    current = slot;
  }
  return current;
}

/// `01:23:45`, always two digits, for the countdown.
///
/// Clamped at zero: a countdown that has just elapsed must not render as
/// `-0:00:01` in the instant before the next tick recomputes it.
String formatCountdown(Duration d) {
  final t = d.isNegative ? Duration.zero : d;
  final h = t.inHours;
  final m = t.inMinutes.remainder(60);
  final s = t.inSeconds.remainder(60);
  return '${h.toString().padLeft(2, '0')}:'
      '${m.toString().padLeft(2, '0')}:'
      '${s.toString().padLeft(2, '0')}';
}
