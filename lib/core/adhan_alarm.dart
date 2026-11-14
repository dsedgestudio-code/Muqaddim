/// The adhan, scheduled as a real OS alarm. See the class doc on [AdhanAlarm].
library;

import 'dart:typed_data' show Int32List;

import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer_location.dart';
import 'prayer_schedule.dart';

/// The instant an alarm for [slot] must fire, on the local (Karachi) clock.
///
/// ⚠️ MUST NOT GO THROUGH [atPrayerZone]. That helper adds the PKT offset so a
/// prayer time PRINTS correctly on a device in any timezone — it does not
/// change the underlying instant, so feeding its result to
/// [tz.TZDateTime.from] (which reads the source's absolute instant) produces
/// an alarm five hours late, every prayer, every device. [slot.time] is
/// already the correct instant; scheduling reads it raw.
tz.TZDateTime scheduleInstantFor(PrayerSlot slot) =>
    tz.TZDateTime.from(slot.time, tz.local);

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

  /// True where the adhan can actually be CALLED — currently Android only.
  ///
  /// ⚠️ WEB: THE PLUGIN HAS NO IMPLEMENTATION AND CALLING IT THROWS
  /// `MissingPluginException` — repeatedly, because the app rebuilds. That is
  /// exactly what filled the browser console with errors on the login screen:
  /// a browser tab cannot schedule an alarm that survives the tab being closed,
  /// so there is nothing here to attempt.
  ///
  /// ⚠️ iOS IS ON NOW, AND WHAT CHANGED WAS THE FILE, NOT THE CODE.
  ///
  /// This was Android-only for one reason: iOS caps a custom
  /// `UNNotificationSound` at 30 seconds and silently substitutes the DEFAULT
  /// system sound above that, and `ios/Runner/adhan_full.mp3` was the full
  /// 180-second recording. A switch labelled "Call the adhan" that plays a
  /// system *ding* is a switch that lies, so the honest answer was to say "not
  /// on iPhone yet" rather than ship the chime.
  ///
  /// The iOS bundle now carries the SAME 10-second cut Android does, so the cap
  /// no longer bites and the guard has nothing left to protect.
  /// `test/core/adhan_platform_test.dart` measures the shipped file rather than
  /// trusting this comment — drop the 180-second recording back in and it goes
  /// red, which is the only thing that keeps the two in step.
  ///
  /// ⚠️ AN IPHONE GETS ONE CALL; ANDROID GETS A REPEATING ONE. Android loops
  /// the sound with `FLAG_INSISTENT` until the notification is dismissed (see
  /// `_detailsFor`). iOS has no equivalent — a notification sound plays ONCE —
  /// so an iPhone hears ten seconds of adhan and Android keeps calling. That is
  /// a real difference in what the feature does on each platform, not a detail,
  /// and it is recorded here so it stays a decision rather than a surprise.
  ///
  /// `defaultTargetPlatform`, not `Platform.isAndroid`: `dart:io` is not
  /// importable in a web build and this file is reached from the login screen.
  ///
  /// Every method below no-ops rather than throwing, so the prayer screen still
  /// renders everywhere and only the alarm is absent — which is the truth.
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Why the adhan is unavailable here, or null when it is available.
  ///
  /// ⚠️ THE REASON LIVES WITH THE THING THAT DECIDES IT. The prayer screen used
  /// to hard-code "a browser cannot ring an alarm" for every unsupported case,
  /// which was true while web was the only one and became nonsense on an
  /// iPhone the moment iOS was excluded too. The class that knows the answer
  /// supplies the sentence with it.
  ///
  /// Web is the only unsupported platform again — but the sentence stays
  /// keyed to the CAUSE rather than assuming that, because the last time this
  /// assumed one cause it told iPhone owners they were using a browser.
  static String? get unavailableBecause {
    if (isSupported) return null;
    if (kIsWeb) {
      return 'A browser cannot ring an alarm once the tab is closed. '
          'These switches work on the phone app.';
    }
    return 'The adhan is not available on this device. The prayer times above '
        'are still correct.';
  }

  /// Prepare the plugin and the timezone database.
  ///
  /// Safe to call more than once. Called from `main()` before `runApp`, because
  /// a notification tapped while the app was closed is delivered during
  /// initialisation and there is nothing to receive it otherwise.
  static Future<void> init() async {
    if (_ready || !isSupported) return;

    tzdata.initializeTimeZones();
    // The prayer times themselves are computed for the organisation's
    // coordinates, so the alarm belongs on that clock rather than the
    // device's. A phone carried abroad should still ring at the time the
    // screen is showing.
    _applyZone();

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

    // ⚠️ ANDROID NOTIFICATION CHANNELS MUST BE EXPLICITLY CREATED.
    // On modern Android (Oreo / 8.0+ through 14/15), scheduling a notification
    // to a channel ID that has never been registered with the NotificationManager
    // causes the OS to silently discard the notification or mute the sound.
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      for (final sound in AdhanSound.values) {
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            sound.channelId,
            'Adhan — ${sound.label}',
            description: 'The call to prayer, at each prayer time.',
            importance: Importance.max,
            playSound: !sound.isSilent,
            sound: sound.isSilent
                ? null
                : RawResourceAndroidNotificationSound(sound.resource),
            enableVibration: true,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );
      }
    }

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
  /// Point `tz.local` at the organisation's zone.
  ///
  /// ⚠️ CALLED AGAIN ON EVERY RESCHEDULE, NOT ONLY FROM `init()`. `init()`
  /// runs in `main()` BEFORE `org_settings` has loaded, so it necessarily
  /// uses the fallback zone; if the organisation is somewhere else, every
  /// alarm armed before this is re-applied would fire on the wrong clock.
  ///
  /// ⚠️ AND IT TOLERATES A BAD NAME. `timezone` is typed by hand on the
  /// settings screen and `getLocation` throws on anything the tz database
  /// does not know. A typo must cost the alarm its accuracy, not the app its
  /// launch — `main()` awaits `init()` before `runApp`.
  static void _applyZone() {
    try {
      tz.setLocalLocation(tz.getLocation(OrgLocation.timeZone));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation(fallbackTimeZone));
    }
  }

  /// Arm the week, and say what actually happened.
  ///
  /// ── ⚠️ IT USED TO RETURN NOTHING, AND THAT WAS THE BUG ──────────────────
  /// Reported from production: switches on, "hear it now" rings, and no adhan
  /// ever sounds. Nothing in the app could say why, because every failure went
  /// to a `debugPrint` — stripped from a release build — so five prayers could
  /// fail to arm and the screen looked exactly as it does when they are armed.
  ///
  /// The instants were checked first and are correct: Fajr 05:01, Maghrib
  /// 18:38, Isha 19:55 on the Karachi clock, proven by
  /// `test/core/adhan_schedule_instants_test.dart`. So the arithmetic was
  /// never it, and the honest answer to "why did it fail" was that the app
  /// threw the answer away. This returns it instead.
  static Future<AdhanArming> reschedule({
    required Map<String, bool> enabled,
    required AdhanSound sound,
    int days = 7,
  }) async {
    if (!isSupported) return const AdhanArming(armed: 0, wanted: 0);
    await init();
    // The org may have moved since `init()` ran in `main()`.
    _applyZone();

    // ⚠️ THE BAIL COMES BEFORE THE CANCEL NOW. It used to cancel the whole
    // week and THEN discover there was nothing to arm — so any call that
    // arrived with every switch reading false wiped the alarms and replaced
    // them with nothing. `AdhanSettings` keys its preferences per user, and
    // returns all-false when nobody is signed in, which made "launch the app
    // before the session has come back" a way to silently disarm somebody's
    // week. Turning everything off still cancels; not knowing what is on no
    // longer does.
    if (!enabled.values.any((on) => on)) {
      await cancelAll();
      return const AdhanArming(armed: 0, wanted: 0);
    }

    await cancelAll();

    // ⚠️ EXACT ALARMS ARE A PERMISSION, AND IT CAN BE REVOKED AT ANY TIME.
    // On Android 12 it must be granted in system settings, and
    // `exactAllowWhileIdle` THROWS without it — which is the most likely
    // reading of the report. Asking first, and falling back to an inexact
    // alarm rather than throwing, means the adhan rings a few minutes late
    // instead of never. Late beats silent.
    var exact = true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        exact = await android.canScheduleExactNotifications() ?? true;
        if (!exact) {
          await android.requestExactAlarmsPermission();
          exact = await android.canScheduleExactNotifications() ?? false;
        }
      }
    } catch (_) {
      // Older Android, or a plugin that cannot answer. Assume it can and let
      // the scheduling call be the judge — it is caught either way.
    }

    final details = _detailsFor(sound);
    final now = tz.TZDateTime.now(tz.local);
    var id = _idBase;
    var armed = 0;
    var wanted = 0;
    String? failure;

    for (var d = 0; d < days; d++) {
      final date = now.add(Duration(days: d));
      final times =
          prayerTimesFor(OrgLocation.latitude, OrgLocation.longitude,
              date: date);

      for (final slot in slotsOf(times)) {
        if (enabled[slot.name] != true) continue;

        final at = scheduleInstantFor(slot);
        // Today's earlier prayers are in the past by definition.
        if (!at.isAfter(now)) continue;

        wanted++;
        try {
          await _plugin.zonedSchedule(
            id++,
            slot.name,
            'It is time for ${slot.name}.',
            at,
            details,
            androidScheduleMode: exact
                ? AndroidScheduleMode.exactAllowWhileIdle
                // Without the permission this is the difference between an
                // adhan a few minutes late and no adhan at all.
                : AndroidScheduleMode.inexactAllowWhileIdle,
            // Absolute wall-clock time in the zone set above, not a wall-clock
            // time reinterpreted in the device's zone.
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
          armed++;
        } catch (e) {
          // ⚠️ KEPT, NOT SWALLOWED. One prayer failing must still not abandon
          // the rest of the week — but the reason now leaves this method, so
          // the screen can say something other than nothing.
          failure ??= e.toString();
          debugPrint('adhan: could not schedule ${slot.name} at $at — $e');
        }
      }
    }

    return AdhanArming(
      armed: armed,
      wanted: wanted,
      exact: exact,
      failure: failure,
    );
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
      // ⚠️ NOT INSISTENT, UNLIKE THE REAL ALARM. A preview that repeats
      // until dismissed is a demonstration the person has to fight their way
      // out of — and the one thing they were testing was whether it works,
      // not whether they can silence it. The real thing loops; this plays
      // once and stops.
      _detailsFor(sound, insistent: false),
    );
  }

  /// The notification shape, for both the scheduled alarm and the preview.
  ///
  /// [insistent] loops the sound until the notification is dismissed. True
  /// for the real alarm, false for the preview — see `preview`.
  static NotificationDetails _detailsFor(
    AdhanSound sound, {
    bool insistent = true,
  }) =>
      NotificationDetails(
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
          // ⚠️ FLAG_INSISTENT (4) — THE SOUND REPEATS UNTIL THE NOTIFICATION IS
          // DISMISSED. The adhan file is ten seconds, and ten seconds of sound
          // is a chime, not a call to prayer — somebody in another room misses
          // it entirely. Android has no "loop this notification sound N times"
          // option; insistent is the only one, and it is what alarm clocks use.
          //
          // ⚠️ IT REPEATS FOREVER, WHICH IS THE POINT AND ALSO THE RISK. The
          // ringing stops when the notification is dismissed or tapped, so it
          // will keep going until somebody touches the phone. That is what an
          // alarm means; it is NOT what a reminder means, which is why this is
          // on the adhan and must not be copied onto ordinary notifications.
          //
          // ⚠️ NEVER ON THE SILENT VARIANT. There is nothing to repeat, and
          // the flag would loop the VIBRATION instead — a phone that buzzes
          // without stopping and never says why.
          additionalFlags: (sound.isSilent || !insistent)
              ? null
              : Int32List.fromList(<int>[4]),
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

  // ⚠️ A RANGE OF ITS OWN, ABOVE THE ADHAN'S. The two are armed and cancelled
  // independently — somebody can want a sehri alarm and no adhan, or the
  // reverse — and sharing ids would mean re-arming one silently wiped the
  // other. 100 ids covers a week of three reminders with room to spare.
  static const _ramadanIdBase = 901000;
  static const _ramadanIdRange = 100;

  /// The Ramadan reminders, armed a week at a time like the adhan.
  ///
  /// ── ⚠️ NOT THE ADHAN, AND DELIBERATELY QUIETER ────────────────────────
  ///
  /// These use the SILENT channel: a notification and a vibration, no
  /// three-minute call to prayer. Sehri wakes somebody to EAT, which is not a
  /// prayer; and at Maghrib everybody within earshot of a mosque already
  /// knows — the adhan for Maghrib is the thing that tells them, and playing a
  /// second one from a phone a few seconds out of step is worse than useless.
  ///
  /// ── WHAT IS ARMED ─────────────────────────────────────────────────────
  ///
  ///   · sehri, [sehriLead] before Fajr — the owner's ask: wake up to eat.
  ///   · iftar, at Maghrib.
  ///   · the last ten nights, once, on the night of the 21st.
  ///
  /// Returns the same [AdhanArming] the adhan does, for the same reason: a
  /// screen cannot report what a method does not return.
  static Future<AdhanArming> rescheduleRamadan({
    required bool sehri,
    required bool iftar,
    required bool lastTen,
    required DateTime? ramadanStart,
    required DateTime? ramadanEnd,
    Duration sehriLead = const Duration(minutes: 30),
    int days = 7,
  }) async {
    if (!isSupported) {
      return const AdhanArming(armed: 0, wanted: 0, failure: 'not supported');
    }
    await init();

    // Bail BEFORE cancelling, exactly as the adhan does — see the note there.
    // Arming nothing must never be a way to silently wipe what is armed.
    if (!sehri && !iftar && !lastTen) {
      await cancelRamadan();
      return const AdhanArming(armed: 0, wanted: 0);
    }
    if (ramadanStart == null || ramadanEnd == null) {
      await cancelRamadan();
      return const AdhanArming(armed: 0, wanted: 0);
    }

    await cancelRamadan();

    var exact = true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        exact = await android.canScheduleExactNotifications() ?? true;
      }
    } catch (_) {
      // Older Android, or a plugin that cannot answer. Let the scheduling call
      // be the judge; it is caught either way.
    }

    // Silent, so these never carry the adhan audio.
    final details = _detailsFor(AdhanSound.silent);
    final now = tz.TZDateTime.now(tz.local);
    var id = _ramadanIdBase;
    var armed = 0;
    var wanted = 0;
    String? failure;

    Future<void> arm(tz.TZDateTime at, String title, String body) async {
      if (!at.isAfter(now)) return;
      wanted++;
      try {
        await _plugin.zonedSchedule(
          id++,
          title,
          body,
          at,
          details,
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
        armed++;
      } catch (e) {
        failure ??= e.toString();
        debugPrint('ramadan: could not schedule "$title" at $at — $e');
      }
    }

    for (var d = 0; d < days; d++) {
      final date = now.add(Duration(days: d));
      final day = DateTime(date.year, date.month, date.day);

      // Only inside the month. The window is half-open: the day Ramadan ends
      // is Eid, and there is no sehri for it.
      if (day.isBefore(ramadanStart) || !day.isBefore(ramadanEnd)) continue;

      final times = prayerTimesFor(
          OrgLocation.latitude, OrgLocation.longitude, date: date);
      final slots = slotsOf(times);
      DateTime timeOf(String name) =>
          slots.firstWhere((s) => s.name == name).time;

      if (sehri) {
        // ⚠️ THE LEAD IS SUBTRACTED FROM THE RAW INSTANT, NOT FROM A PRINTED
        // TIME. `atPrayerZone` is for showing a time; the instants were never
        // wrong. Subtracting from an adjusted one would wake somebody five
        // hours out.
        final at = tz.TZDateTime.from(timeOf('Fajr'), tz.local)
            .subtract(sehriLead);
        await arm(at, 'Sehri',
            'Sehri ends soon. Fajr is in ${sehriLead.inMinutes} minutes.');
      }

      if (iftar) {
        await arm(tz.TZDateTime.from(timeOf('Maghrib'), tz.local), 'Iftar',
            'Maghrib. Time to break your fast.');
      }
    }

    // ⚠️ ONCE, NOT NIGHTLY. One message a year, on the evening the last ten
    // begin — which is the only moment it means anything. Ten nightly
    // reminders would make it a thing to dismiss.
    if (lastTen) {
      final twentyFirst = ramadanStart.add(const Duration(days: 20));
      final at = tz.TZDateTime(tz.local, twentyFirst.year, twentyFirst.month,
          twentyFirst.day, 20, 0);
      await arm(at, 'The last ten nights',
          'They begin tonight. Laylat al-Qadr is sought among the odd ones.');
    }

    return AdhanArming(
      armed: armed, wanted: wanted, exact: exact, failure: failure);
  }

  /// Remove only the Ramadan reminders, leaving the adhan alone.
  static Future<void> cancelRamadan() async {
    if (!isSupported) return;
    await init();
    for (var i = _ramadanIdBase;
        i < _ramadanIdBase + _ramadanIdRange;
        i++) {
      await _plugin.cancel(i);
    }
  }
}

/// What one call to [AdhanAlarm.reschedule] actually managed to do.
///
/// ── ⚠️ THE WHOLE POINT IS THAT SOMEBODY CAN BE TOLD ───────────────────────
/// The adhan failed on a real phone with every switch on, and nothing in the
/// app could say why: each failure went to a `debugPrint` that a release build
/// does not print. A screen cannot report what a method does not return, so it
/// returns this.
///
/// [armed] below [wanted] means the phone refused some of them. [exact] false
/// means the alarms are armed but inexact — the adhan will ring within a
/// window rather than on the second, because the exact-alarm permission is not
/// granted. Both are worth saying out loud; neither used to leave this file.
class AdhanArming {
  /// Alarms the phone accepted.
  final int armed;

  /// Alarms we tried to set. Zero means nothing was switched on.
  final int wanted;

  /// False when the alarms are inexact — permitted, but not to the second.
  final bool exact;

  /// The first refusal, verbatim, for a screen that wants to show one.
  final String? failure;

  const AdhanArming({
    required this.armed,
    required this.wanted,
    this.exact = true,
    this.failure,
  });

  /// Somebody asked for the adhan and the phone armed nothing at all.
  ///
  /// ⚠️ NOT THE SAME AS `armed == 0`. Nothing armed because nothing was asked
  /// for is the ordinary state of a person who has not turned any on, and
  /// telling them the adhan is broken would be a lie.
  bool get failedCompletely => wanted > 0 && armed == 0;

  /// Asked for more than it got, but not none.
  bool get partial => wanted > 0 && armed > 0 && armed < wanted;
}
