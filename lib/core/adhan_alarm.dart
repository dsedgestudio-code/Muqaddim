/// The adhan, scheduled as a real OS alarm. See the class doc on [AdhanAlarm].
library;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer_location.dart';
import 'prayer_schedule.dart';

/// The sounds a person can choose between.
///
/// Bundled rather than picked off the device: every option is one the
/// organisation approved, they work with no storage permission, and a file the
/// user later deletes cannot turn their alarm silent.
///
/// ⚠️ ADDING ONE MEANS THREE THINGS, NOT ONE, AND NEITHER PLATFORM READS A
/// FLUTTER ASSET:
///
///   1. the enum entry here;
///   2. the mp3 in `android/app/src/main/res/raw/` — lower-case with
///      underscores only, because Android resource names reject anything else;
///   3. the same mp3 in `ios/Runner/`, **added to the Runner target's Copy
///      Bundle Resources phase** in `project.pbxproj`. Dropping the file in the
///      folder is not enough; if it is not in the build phase it never reaches
///      the bundle.
///
/// A missing resource on either side is a silent channel — on Android, no sound
/// at all; on iOS, the default notification ding instead of the adhan. Neither
/// raises an error.
enum AdhanSound {
  /// The default. `android/…/res/raw/adhan_full.mp3` + `ios/Runner/adhan_full.mp3`.
  full('adhan_full', 'Adhan (full)'),

  /// No sound; the notification still arrives and the phone still vibrates.
  silent('', 'Silent — vibrate only');

  /// The `res/raw` resource name, without extension. Empty means no sound.
  final String resource;
  final String label;

  const AdhanSound(this.resource, this.label);

  bool get isSilent => resource.isEmpty;

  /// One channel per sound — see the note in the library doc.
  String get channelId => isSilent ? 'adhan_silent' : 'adhan_$resource';

  static AdhanSound fromName(String? name) => values.firstWhere(
        (s) => s.name == name,
        orElse: () => AdhanSound.full,
      );
}

/// Schedules and cancels the adhan.
///
/// ⚠️ BEFORE THIS, THE APP COULD NOT RING AT ALL. The prayer screen has always
/// had a switch per prayer, and it wrote `adhan_<prayer>` into a Hive box that
/// **nothing ever read**. There was no scheduler and no audio player in the
/// project — the screen's own comment admitted as much. So the reminders were
/// turned on, nothing happened, and there was no error anywhere to explain why.
/// BUILD_18 item 40.
///
/// ── WHY A NOTIFICATION AND NOT A PLAYER ───────────────────────────────────
///
/// An in-app player only sounds while somebody is holding the phone with the
/// app open, which is the one moment they do not need reminding. A scheduled
/// notification fires with the screen off and the app killed, which is what an
/// alarm means.
///
/// ── THE SOUND IS A PLATFORM RESOURCE, NEVER A FLUTTER ASSET ───────────────
///
/// ⚠️ A NOTIFICATION SOUND CANNOT COME FROM `assets/`. Android plays a
/// channel's sound from `res/raw/`, and iOS reads it from the app bundle;
/// Flutter assets are neither. They are packed inside
/// `App.framework/flutter_assets/`, which no notification system looks in, so
/// pointing a channel at an asset path yields silence with no error at all.
///
/// The mp3 therefore lives in `android/app/src/main/res/raw/` and in
/// `ios/Runner/`, and **not** under `assets/`. A third copy was declared as a
/// Flutter asset until 2026-09-02 "for anything the app plays itself" — but
/// this project has no audio-player dependency, so nothing could ever load it,
/// and it shipped 4.3 MB of unreachable file in every install.
///
/// If in-app playback is ever wanted, note that [preview] below already does
/// the useful half of it WITHOUT a player: it fires the real notification on
/// the real channel, which proves the delivery path a media-stream preview
/// could not.
///
/// ── THE CHANNEL IS THE SOUND, AND IT IS IMMUTABLE ─────────────────────────
///
/// ⚠️ AN ANDROID CHANNEL'S SOUND CANNOT BE CHANGED AFTER IT IS CREATED. Calling
/// `createNotificationChannel` again with a different sound does nothing at all
/// — the OS keeps the original until the app is uninstalled. So each
/// [AdhanSound] carries its OWN channel id, and changing sound means scheduling
/// against a different channel rather than editing one. This is the single most
/// common way a customisable notification sound silently fails to change.
class AdhanAlarm {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// True where an OS alarm can actually be scheduled.
  ///
  /// ⚠️ THE PLUGIN HAS NO WEB IMPLEMENTATION, AND CALLING IT THERE THROWS
  /// `MissingPluginException` — repeatedly, because the app rebuilds. That is
  /// exactly what filled the browser console with errors on the login screen:
  /// a browser tab cannot schedule an alarm that survives the tab being closed,
  /// so there is nothing here to attempt.
  ///
  /// Every method below no-ops rather than throwing, so the prayer screen still
  /// renders on the web and only the alarm is absent — which is the truth.
  static bool get isSupported => !kIsWeb;

  /// Prepare the plugin and the timezone database.
  ///
  /// Safe to call more than once. Called from `main()` before `runApp`, because
  /// a notification tapped while the app was closed is delivered during
  /// initialisation and there is nothing to receive it otherwise.
  static Future<void> init() async {
    if (_ready || !isSupported) return;

    tzdata.initializeTimeZones();
    // The prayer times themselves are computed for fixed coordinates, so the
    // alarm belongs on that clock rather than the device's. A phone travelling
    // out of Pakistan should still ring at Karachi's Fajr, because that is the
    // time the screen is showing.
    tz.setLocalLocation(tz.getLocation(prayerTimeZone));

    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          // Asked for on the prayer screen when a switch is first turned on,
          // not here — a permission prompt at launch, before the person has
          // seen what it is for, is the one most often refused.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );

    _ready = true;
  }

  /// Ask for permission to post notifications.
  ///
  /// Returns false when the person declines, which the caller must treat as a
  /// real answer: scheduling succeeds regardless and simply never shows
  /// anything, so a switch left on after a refusal is a switch that lies.
  static Future<bool> requestPermission() async {
    if (!isSupported) return false;
    await init();

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission() ?? false;
      if (!granted) return false;
      // Android 12+ downgrades an inexact alarm by up to an hour. For a prayer
      // time that is not a late reminder, it is a wrong one.
      await android.requestExactAlarmsPermission();
      return true;
    }

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    return true;
  }

  /// Re-arm every enabled prayer for the next [days] days.
  ///
  /// ⚠️ CANCEL-THEN-SCHEDULE, ALWAYS. Rescheduling over a pending alarm with
  /// the same id replaces it, but an alarm whose prayer has since been switched
  /// OFF has no new schedule to replace it and would keep firing forever. So
  /// everything this class owns is cleared first.
  ///
  /// [enabled] is keyed by the prayer's display name — `Fajr`, `Dhuhr` … —
  /// which is what the prayer screen stores.
  ///
  /// Seven days rather than one: the app may not be opened tomorrow, and each
  /// launch re-arms the window. Beyond that the arithmetic drifts from whatever
  /// the calculation method says, and Android caps how many alarms one app may
  /// hold.
  static Future<void> reschedule({
    required Map<String, bool> enabled,
    required AdhanSound sound,
    int days = 7,
  }) async {
    if (!isSupported) return;
    await init();
    await cancelAll();

    if (!enabled.values.any((on) => on)) return;

    final details = _detailsFor(sound);
    final now = tz.TZDateTime.now(tz.local);
    var id = _idBase;

    for (var d = 0; d < days; d++) {
      final date = DateTime.now().add(Duration(days: d));
      final times = prayerTimesFor(defaultLatitude, defaultLongitude,
          date: date);

      for (final slot in slotsOf(times)) {
        if (enabled[slot.name] != true) continue;

        final at = tz.TZDateTime.from(atPrayerZone(slot.time), tz.local);
        // Today's earlier prayers are in the past by definition.
        if (!at.isAfter(now)) continue;

        try {
          await _plugin.zonedSchedule(
            id++,
            slot.name,
            'It is time for ${slot.name}.',
            at,
            details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            // Absolute wall-clock time in the zone set above, not a wall-clock
            // time reinterpreted in the device's zone.
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } catch (e) {
          // Exact-alarm permission can be revoked from settings at any time,
          // and the throw names the alarm rather than the permission. One
          // prayer failing must not abandon the rest of the week.
          debugPrint('adhan: could not schedule ${slot.name} at $at — $e');
        }
      }
    }
  }

  /// Remove every alarm this class owns.
  ///
  /// Ids are cancelled individually rather than with `cancelAll()`, which would
  /// also take the Rudad and wall notifications that arrive over Realtime.
  static Future<void> cancelAll() async {
    if (!isSupported) return;
    await init();
    for (var i = _idBase; i < _idBase + _idRange; i++) {
      await _plugin.cancel(i);
    }
  }

  /// Play one now, to prove the sound works.
  ///
  /// The switch is the only feedback a person gets that any of this is wired
  /// up, and the next prayer may be hours away — so "test" is not a
  /// convenience, it is the difference between trusting the feature and
  /// discovering at Fajr that it was silent.
  static Future<void> preview(AdhanSound sound) async {
    if (!isSupported) return;
    await init();
    await _plugin.show(
      _idBase - 1,
      'Adhan',
      'This is how the reminder will sound.',
      _detailsFor(sound),
    );
  }

  static NotificationDetails _detailsFor(AdhanSound sound) => NotificationDetails(
        android: AndroidNotificationDetails(
          sound.channelId,
          'Adhan — ${sound.label}',
          channelDescription: 'The call to prayer, at each prayer time.',
          importance: Importance.max,
          priority: Priority.high,
          // `alarm` rather than `notification`: it plays at alarm volume and
          // through Do Not Disturb's alarm exemption, which is what somebody
          // asking to be woken for Fajr means.
          audioAttributesUsage: AudioAttributesUsage.alarm,
          playSound: !sound.isSilent,
          sound: sound.isSilent
              ? null
              : RawResourceAndroidNotificationSound(sound.resource),
          enableVibration: true,
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: false,
        ),
        iOS: DarwinNotificationDetails(
          presentSound: !sound.isSilent,
          // iOS reads the sound from the app bundle, and a name without its
          // extension is silently ignored.
          sound: sound.isSilent ? null : '${sound.resource}.mp3',
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      );

  /// The id range this class owns.
  ///
  /// Kept well clear of anything else that may post a notification, so
  /// [cancelAll] can clear the adhan without touching the rest.
  static const _idBase = 900000;
  static const _idRange = 100;
}
