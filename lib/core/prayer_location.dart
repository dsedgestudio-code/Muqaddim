/// Where prayer times are calculated for.
///
/// ── ⚠️ THESE WERE `const` AND THE ORGANISATION COULD NOT MOVE ─────────────
/// Latitude, longitude and the tz name were compiled in. Prayer times, the
/// qibla compass and the adhan alarm are all computed from them, so for any
/// unit outside Karachi every prayer time in the app was wrong and no amount
/// of using the app could fix it — it needed a developer and a release.
///
/// They now default to the same Karachi values and are overwritten from
/// `org_settings` once it loads (patch 141). The Nazim sets them on
/// `/nazim/settings`.
///
/// ⚠️ MUTABLE STATIC RATHER THAN A PROVIDER READ AT EACH CALL SITE, and that
/// is deliberate. `AdhanAlarm` is not a widget: it schedules notifications
/// from a background-capable service with no `WidgetRef` and no container to
/// read. One holder that the settings load writes and everything else reads is
/// the only shape that serves both the screen and the scheduler without
/// plumbing a container into `dart:io` territory.
///
/// ponytail: single mutable holder, no listeners. Applied once when settings
/// load and again whenever they change; if a second writer ever appears, make
/// it a notifier.
library;

/// What the app ships with, and what it falls back to if `org_settings` is
/// unreachable or unseeded.
///
/// ⚠️ THESE MUST STAY EQUAL TO PATCH 141's SEED. If the two ever disagree, the
/// app silently computes different prayer times depending on whether the
/// settings fetch succeeded — a difference nobody would connect to a network
/// blip. 141 §3 checks the seed against these exact numbers.
const double fallbackLatitude = 24.8607;
const double fallbackLongitude = 67.0011;
const String fallbackTimeZone = 'Asia/Karachi';

/// The organisation's location, as the app currently understands it.
abstract final class OrgLocation {
  static double latitude = fallbackLatitude;
  static double longitude = fallbackLongitude;

  /// The tz database name for those coordinates.
  ///
  /// The adhan alarm schedules against this rather than the device's own zone,
  /// so a phone carried out of the country still rings at the time the screen
  /// is showing.
  static String timeZone = fallbackTimeZone;

  /// True once a real settings load has overwritten the fallbacks. Lets the
  /// alarm tell "nobody has configured this" apart from "configured to the
  /// same place we ship with".
  static bool get isConfigured => _configured;
  static bool _configured = false;

  /// Take whatever `org_settings` supplied, ignoring anything unusable.
  ///
  /// ⚠️ EVERY FIELD FALLS BACK INDEPENDENTLY AND NOTHING THROWS. These values
  /// are typed by hand into a text field by one person, and a stray character
  /// in `latitude` must not take the qibla compass, the prayer screen and the
  /// alarm down with it — a bad value means "keep the last good one", never a
  /// crash on a screen the reader cannot fix.
  static void applyFrom(Map<String, String> settings) {
    final lat = double.tryParse(settings['latitude'] ?? '');
    final lng = double.tryParse(settings['longitude'] ?? '');
    final tz = settings['timezone'];

    // Range-checked, because `double.tryParse` is happy with '900' and a
    // latitude of 900 makes `adhan` return times for nowhere.
    if (lat != null && lat.abs() <= 90) latitude = lat;
    if (lng != null && lng.abs() <= 180) longitude = lng;
    // A tz name is only validated where it is used — `tz.getLocation` throws on
    // an unknown one, and `AdhanAlarm` catches that rather than this file
    // carrying a copy of the tz database to check against.
    if (tz != null && tz.trim().isNotEmpty) timeZone = tz.trim();

    _configured = true;
  }
}
