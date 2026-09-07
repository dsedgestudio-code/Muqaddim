import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../firebase_options.dart';
import 'supabase_service.dart';

/// Push notifications, from the wire to the tray.
///
/// ── WHY THIS EXISTS ───────────────────────────────────────────────────────
/// Audited 2026-09-05: exactly one thing in this app reached a closed phone,
/// and it was the locally scheduled adhan. Every other "notification" — a
/// filed Rudad, the monthly reminder, a wall post, a budget decision — was a
/// row in `in_app_notifications` delivered over a Realtime WebSocket the
/// running process holds. Kill the app and the socket dies with it, so those
/// were badges you could only find by opening the app you were meant to be
/// told to open. This is the pipe that fixes that.
///
/// ── WHAT IS AND IS NOT PUSHED ─────────────────────────────────────────────
/// Everything that writes an `in_app_notifications` row, which is everything:
/// patch 127 puts the trigger on the TABLE rather than on each feature, so a
/// notification type added next year is pushed without touching this file.
///
/// ⚠️ THE ADHAN IS NOT, AND MUST NOT BE. A prayer alarm has to fire at an
/// exact local instant with no network. FCM delivery is best-effort — Android
/// collapses and delays in Doze, iOS throttles by priority budget — while
/// `AdhanAlarm` schedules a real OS alarm with `exactAllowWhileIdle`, which is
/// the strongest timing guarantee either platform gives and needs no
/// connection at all. Moving the adhan here would make it less reliable, not
/// more. Push is for "something happened elsewhere"; a clock is not elsewhere.
///
/// ── THE THREE STATES A MESSAGE CAN ARRIVE IN ──────────────────────────────
/// FOREGROUND — the OS shows nothing on Android, by design. [_showLocal] is
/// what puts it in the tray, reusing the same `flutter_local_notifications`
/// plugin the adhan already owns, on its own channel and its own id range.
/// BACKGROUND — the OS draws the notification itself from the `notification`
/// block. [firebaseMessagingBackgroundHandler] runs for the data payload.
/// TERMINATED — same as background. The handler must be a top-level function
/// annotated `@pragma('vm:entry-point')` or it is tree-shaken out of the
/// release build and background messages silently stop working.
class PushService {
  static final _messaging = FirebaseMessaging.instance;
  static final _local = FlutterLocalNotificationsPlugin();

  /// The last token handed to the server, so sign-out can un-register exactly
  /// what was registered rather than asking FCM again at a moment when the
  /// session may already be gone.
  static String? _registered;

  /// ⚠️ THE PLUGIN HAS NO WEB IMPLEMENTATION HERE AND THIS APP BUILDS FOR WEB.
  /// The same guard `AdhanAlarm.isSupported` documents: calling into a missing
  /// plugin throws `MissingPluginException` repeatedly as the app rebuilds,
  /// which is what filled the browser console on the login screen last time.
  static bool get isSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Its own channel and its own id range, well clear of the adhan's.
  ///
  /// ⚠️ `AdhanAlarm.cancelAll()` walks ids 900000–900099 one at a time
  /// specifically so it does not use `cancelAll()` and take everything else
  /// with it. These ids sit outside that window on purpose; moving either
  /// range into the other's would make turning the adhan off silently clear
  /// every unread push as well.
  static const _channelId = 'muqaddim_push';
  static const _idBase = 800000;
  static int _idSeq = 0;

  /// Prepare Firebase and the local channel. Called from `main()` before
  /// `runApp`, like the adhan, because a notification tapped while the app was
  /// closed is delivered during initialisation.
  ///
  /// No permission is requested and no token is fetched here — that happens in
  /// [registerForCurrentUser], once a profile is known. A permission prompt at
  /// launch, before the person has seen what it is for, is the one most often
  /// refused, and a token registered against no account has nowhere to go.
  static Future<void> init() async {
    if (!isSupported) return;

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // The adhan's own `init()` already initialised this plugin; calling it
    // twice is safe and this file must not depend on the order they run in.
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      // A FOREGROUND notification is drawn by us, so its tap comes back here
      // rather than through `onMessageOpenedApp`. Without this the one case
      // where the person is already looking at the app is the one case tapping
      // does nothing.
      //
      // ⚠️ SAFE TO OWN THIS CALLBACK. `AdhanAlarm.init()` initialises the same
      // plugin and sets no response handler, and `main()` runs it BEFORE this,
      // so the last initialize — this one — is the one that sticks.
      onDidReceiveNotificationResponse: (r) {
        final payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          _handleTap(Map<String, dynamic>.from(
              jsonDecode(payload) as Map<String, dynamic>));
        } catch (_) {
          // A payload we did not write — the adhan's, most likely. Opening the
          // app is the right outcome for it, and that has already happened.
        }
      },
    );

    FirebaseMessaging.onMessage.listen(_showLocal);

    // Tapped while the app was merely backgrounded.
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _handleTap(m.data));

    // ⚠️ AND THE COLD START, WHICH IS THE ONE THAT NEEDS THE QUEUE.
    //
    // If the app was KILLED, the tap that launched it is delivered here —
    // during `main()`, before `runApp`, so before there is a router to
    // navigate with. `_handleTap` parks it until `attachTapHandler` arrives.
    final initial = await _messaging.getInitialMessage();
    if (initial != null) _handleTap(initial.data);
  }

  /// Where a tapped notification should take the reader.
  ///
  /// Supplied by the app once the router exists — see `app.dart`. Kept as a
  /// callback rather than a router import so this file knows nothing about
  /// routes or roles, both of which it would otherwise have to keep in step
  /// with `router.dart` from the wrong side of the app.
  static void Function(Map<String, dynamic> data)? _onTap;

  /// A tap that arrived before anything could act on it.
  ///
  /// ⚠️ THE COLD-START CASE, AND THE REASON THIS IS NOT JUST A LISTENER.
  /// `getInitialMessage()` resolves inside `main()`, and the router is built
  /// during `runApp`. A notification that launched the app from cold would
  /// therefore be handed to nobody and silently dropped — the deep link would
  /// work when the app was backgrounded and not when it was closed, which is
  /// the harder case to notice and the more common one in practice.
  static Map<String, dynamic>? _pending;

  /// Register the handler, and drain anything that arrived before it.
  static void attachTapHandler(void Function(Map<String, dynamic>) handler) {
    _onTap = handler;
    final queued = _pending;
    if (queued == null) return;
    _pending = null;
    handler(queued);
  }

  static void _handleTap(Map<String, dynamic> data) {
    final handler = _onTap;
    if (handler == null) {
      _pending = data;
      return;
    }
    handler(data);
  }

  /// Ask for permission, get the token, and tell the server whose it is.
  ///
  /// Safe to call on every sign-in and every launch: `register_device`
  /// (127 §3) upserts on the token, and re-registering refreshes
  /// `last_seen_at` rather than accumulating rows.
  static Future<void> registerForCurrentUser() async {
    if (!isSupported) return;
    if (supabase.auth.currentUser == null) return;

    final settings = await _messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      // A real answer, not a failure. Nothing is registered, so nothing is
      // sent — which is what the person asked for.
      return;
    }

    // ⚠️ iOS RETURNS NULL UNTIL APNs HAS HANDED OVER A TOKEN, AND THAT IS THE
    // NORMAL PATH, NOT AN ERROR. `getToken()` on iOS needs the APNs token
    // first; if the APNs key has not been uploaded to the Firebase console
    // this stays null forever and no exception is ever thrown. That is exactly
    // what the iOS build does today — the key is not uploaded yet — so this
    // returning null is the expected, documented state and must not be
    // reported as a fault.
    final token = await _messaging.getToken();
    if (token == null) return;

    await _send(token);

    // A token can be reissued at any time — a restore from backup, a cleared
    // app storage, an OS upgrade. Without this the device goes quiet and
    // nothing anywhere says why.
    _messaging.onTokenRefresh.listen(_send);
  }

  static Future<void> _send(String token) async {
    try {
      await supabase.rpc('register_device', params: {
        'p_token': token,
        'p_platform': Platform.isIOS ? 'ios' : 'android',
      });
      _registered = token;
    } catch (e) {
      // Never fatal. A failed registration costs pushes on this device until
      // the next launch; throwing here would take down whatever screen
      // happened to trigger it.
      debugPrint('push: could not register device — $e');
    }
  }

  /// Stop this device ringing for an account that just signed out.
  ///
  /// ⚠️ CALLED BEFORE `auth.signOut()`, NOT AFTER. `unregister_device` is a
  /// definer function but the request still needs a session to reach
  /// PostgREST; after sign-out it is an anonymous call and the row stays,
  /// leaving the phone ringing for someone who has left it.
  static Future<void> unregister() async {
    if (!isSupported) return;
    final token = _registered ?? await _messaging.getToken();
    if (token == null) return;
    try {
      await supabase.rpc('unregister_device', params: {'p_token': token});
      _registered = null;
    } catch (e) {
      debugPrint('push: could not unregister device — $e');
    }
  }

  /// Draw a foreground message, which the OS will not draw itself.
  static Future<void> _showLocal(RemoteMessage message) async {
    final n = message.notification;
    if (n == null) return;

    await _local.show(
      _idBase + (_idSeq++ % 100),
      n.title,
      n.body,
      // Carried through so a tap on a FOREGROUND notification lands in the
      // same place a tap on a backgrounded one does. Without it the message's
      // `type` is lost the moment we draw the notification ourselves.
      payload: jsonEncode(message.data),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Muqaddim',
          channelDescription:
              'Reports, reminders, wall posts and standings.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }
}

/// Runs in its own isolate when a message arrives with the app backgrounded or
/// killed.
///
/// ⚠️ TOP-LEVEL AND `@pragma('vm:entry-point')`, BOTH REQUIRED. It is invoked
/// by name from native code, so the tree-shaker cannot see it is used: without
/// the pragma it is stripped from the release build and background messages
/// stop working in release only — which is the worst place for it to break,
/// because debug builds keep working and nothing in the code looks wrong.
///
/// ⚠️ THIS ISOLATE SHARES NOTHING WITH THE APP. No providers, no Supabase
/// client, no Hive boxes — anything it wants it must initialise itself. It
/// deliberately does almost nothing: the OS already draws the notification
/// from the message's own `notification` block, and the badge the app shows
/// comes from `in_app_notifications`, which is where the message came from in
/// the first place. There is nothing left for this to do but exist, and it has
/// to exist or the platform channel has nowhere to deliver.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Intentionally empty. See the doc comment: the work is already done by the
  // OS and by the row the notification describes. Do not add Supabase calls
  // here without initialising Supabase in this isolate first — it is not the
  // same client the app holds.
}
