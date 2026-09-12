import 'dart:async';

import '../../models/office_overview.dart';
import '../../providers/settings_provider.dart' show appPrefs;

/// Whether this device has already shown the orientation for the office the
/// signed-in person holds.
///
/// ── KEYED ON THE OFFICE, NOT ON A DATE OR A PERSON ────────────────────────
/// The key is [OfficeOverview.signature] — `office:scope`. Somebody moved from
/// one circle to another is a different office and is oriented again; somebody
/// opening the app twice in a day is not.
///
/// ⚠️ NOT THE SAME RULE AS `LeaderboardRevealGate`, AND THE DIFFERENCE IS THE
/// OWNER'S. That gate records a fresh install without celebrating it, because
/// a crowning nobody competed in reads as a splash screen. This one fires on
/// the first read: every person already holding an office when this ships has
/// never seen their orientation, and the owner's ruling is that they get it
/// once. A gate that stayed silent on first read would make the whole feature
/// invisible until the next appointment — which for most seats is a year away.
///
/// One device, one store. A second phone shows it again; that is a courtesy
/// screen, not a receipt, so paying for cross-device state would buy nothing.
class OfficeOrientationGate {
  static const _key = 'office_orientation_signature';

  /// Test seam. Production leaves this null and reads the app's own
  /// `SharedPreferences`; a test hands in a map instead of standing up the
  /// plugin, and can read back what was written.
  static Map<String, String>? debugStore;

  static String? _read() =>
      debugStore != null ? debugStore![_key] : appPrefs?.getString(_key);

  static void _write(String v) {
    if (debugStore != null) {
      debugStore![_key] = v;
      return;
    }
    // Fire and forget: the write is a courtesy to the next launch, and a
    // failed write costs one repeated orientation, not correctness.
    unawaited(appPrefs?.setString(_key, v) ?? Future<bool>.value(false));
  }

  /// True exactly once per office, on the first call while holding it.
  ///
  /// ⚠️ NOT A PURE PREDICATE — IT MARKS AS IT ANSWERS, the same reasoning as
  /// `LeaderboardRevealGate.claim`. A separate `markSeen` would have to be
  /// called by whoever shows the screen, and any caller that returned early
  /// would leave the office unmarked and re-fire the orientation on every
  /// open. Marking here means the worst failure is a missed orientation rather
  /// than a screen somebody cannot get past.
  ///
  /// Null [overview] is somebody who holds no office. Nothing is written: they
  /// may be given one tomorrow, and stamping their store now would swallow the
  /// orientation that appointment is supposed to fire.
  static bool claim(OfficeOverview? overview) {
    if (overview == null) return false;
    final signature = overview.signature;
    if (_read() == signature) return false;
    _write(signature);
    return true;
  }
}
