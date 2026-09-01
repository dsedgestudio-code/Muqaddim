/// Where prayer times are calculated for.
///
/// ponytail: fixed to the organisation's base city; BUILD_14 replaces this with
/// the device's own location once a permission flow exists. Prayer times are
/// computed on-device by `adhan` either way, so this stays offline (rule 14) —
/// the only cost of the shortcut is that a member travelling far from Karachi
/// sees times for Karachi.
///
/// `PrayerTimesWidget` already documents Karachi as the base and defaults to
/// `CalculationMethod.karachi`; these are the coordinates that go with it.
/// Within Pakistan the error is small; across a time zone it is not, which is
/// exactly when BUILD_14's real location matters.
const double defaultLatitude = 24.8607;
const double defaultLongitude = 67.0011;

/// The tz database name for those coordinates.
///
/// The adhan alarm schedules against this rather than the device's own zone,
/// so a phone carried out of Pakistan still rings at the time the screen is
/// showing. `pktOffset` in `prayer_schedule.dart` is the same fact as a fixed
/// offset; this is the form `package:timezone` needs.
const String prayerTimeZone = 'Asia/Karachi';
