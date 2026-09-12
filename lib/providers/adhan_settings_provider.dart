import 'package:hive/hive.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/adhan_alarm.dart';
import '../core/supabase_service.dart';

part 'adhan_settings_provider.g.dart';

/// Which prayers this person wants the adhan for, and which sound.
///
/// ⚠️ EVERY KEY IS SCOPED TO THE ACCOUNT, AND THAT IS BUILD_18 ITEM 31.
///
/// The prayer screen stored these as `adhan_Fajr`, `adhan_Dhuhr` … in the
/// device-wide `settings` box with **no user id anywhere in the key**. So on a
/// shared phone — which is every device during testing, and a pocket's one
/// handset in the field — one person's choices were everybody's. Turn on Fajr,
/// hand the phone over, and the next person has Fajr on and never chose it.
/// That is the report "the prayer alarm carries from one person to ALL".
///
/// It is the same shape as the achievement bug and gets the same treatment: the
/// uid goes in the key. Signing out does not clear the box, so anything else
/// would leak between accounts.
///
/// ⚠️ AND THE ALARM IS RE-ARMED ON EVERY CHANGE. The switch is only half the
/// feature; without the reschedule below it writes a preference that nothing
/// acts on, which is exactly the state this screen was in before.
@Riverpod(keepAlive: true)
class AdhanSettings extends _$AdhanSettings {
  static const _prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  Box get _box => Hive.box('settings');

  /// `adhan.<uid>.<prayer>`. Null uid means nobody is signed in, and the
  /// getters below return the off state rather than reading somebody else's.
  String? _key(String suffix) {
    final uid = currentUserId;
    return uid == null ? null : 'adhan.$uid.$suffix';
  }

  @override
  AdhanPrefs build() => _read();

  AdhanPrefs _read() {
    final soundKey = _key('sound');
    return AdhanPrefs(
      enabled: {
        for (final p in _prayers)
          p: switch (_key(p)) {
            final k? => _box.get(k, defaultValue: false) as bool,
            _ => false,
          },
      },
      sound: AdhanSound.fromName(
          soundKey == null ? null : _box.get(soundKey) as String?),
    );
  }

  /// Turn one prayer's adhan on or off, then re-arm the week.
  Future<void> setPrayer(String prayer, bool on) async {
    final k = _key(prayer);
    if (k == null) return;
    await _box.put(k, on);
    state = _read();
    await _apply();
  }

  /// Choose the sound, then re-arm — the pending alarms carry the OLD channel
  /// and would keep the old sound until they fired.
  Future<void> setSound(AdhanSound sound) async {
    final k = _key('sound');
    if (k == null) return;
    await _box.put(k, sound.name);
    state = _read();
    await _apply();
  }

  /// Re-arm from whatever is stored. Called on launch, so a week of alarms is
  /// always a week ahead rather than running out in seven days.
  Future<void> refresh() async {
    state = _read();
    await _apply();
  }

  /// What the last arming actually managed. Null until one has run.
  ///
  /// ⚠️ THE SCREEN NEEDS THIS BECAUSE THE ADHAN FAILED SILENTLY ON A REAL
  /// PHONE. Switches on, preview ringing, and no adhan ever — with nothing
  /// anywhere able to say so, because the failures went to a `debugPrint` a
  /// release build does not print.
  AdhanArming? lastArming;

  /// ⚠️ NOT WHILE NOBODY IS SIGNED IN. Preferences are keyed per user
  /// (`adhan.<uid>.<prayer>`), so with no uid [_read] returns every prayer OFF
  /// — which is indistinguishable from somebody having turned them all off.
  /// Arming on that would cancel a real week of alarms because the session had
  /// not come back yet. Not knowing what is on is not the same as knowing
  /// nothing is.
  ///
  /// `app.dart` calls `refresh()` again when the profile arrives, so the
  /// alarms are armed a moment later with the right person's settings.
  Future<void> _apply() async {
    if (currentUserId == null) return;
    lastArming =
        await AdhanAlarm.reschedule(enabled: state.enabled, sound: state.sound);
    // Rebuild whoever is watching, so a failure reaches the screen rather than
    // sitting in a field nobody reads.
    state = _read();
  }
}

/// One person's adhan preferences.
class AdhanPrefs {
  /// Keyed by prayer display name — `Fajr`, `Dhuhr`, `Asr`, `Maghrib`, `Isha`.
  final Map<String, bool> enabled;
  final AdhanSound sound;

  const AdhanPrefs({required this.enabled, required this.sound});

  bool isOn(String prayer) => enabled[prayer] ?? false;
  bool get anyOn => enabled.values.any((on) => on);
  int get count => enabled.values.where((on) => on).length;
}
