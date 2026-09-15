import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/adhan_alarm.dart';
import 'core/push_service.dart';
import 'core/connectivity_service.dart';
import 'core/profile_cache.dart';
import 'core/secure_session_storage.dart';
import 'core/supabase_config.dart';
import 'providers/settings_provider.dart';
import 'core/timeout_http_client.dart';
import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Supabase
  //
  // Firebase is initialised too, in step 3c below — but only for messaging.
  // Supabase remains the only backend: the database, auth, storage and
  // Realtime are all still Supabase, and Firebase is a delivery pipe for
  // notifications the database already writes.
  // `publishableKey` replaces the deprecated `anonKey`; supabase_flutter does
  // `publishableKey ?? anonKey`, so a legacy anon JWT works unchanged here.
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
    // AUDIT FIX [PASS 5]: package:http has no default timeout, so a stalled
    // connection left a spinner pending forever with no error to catch.
    httpClient: TimeoutHttpClient(),
    // AUDIT FIX [PASS 7]: the session defaulted to plaintext SharedPreferences;
    // the refresh token now lives in the Keystore/Keychain. Automatic migration
    // — existing installs keep their session. See secure_session_storage.dart.
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
    ),
  );

  // ⚠️ EVERY LAUNCH STARTS AT THE REGION. The owner's rule.
  //
  // A held seat lives in a COLUMN, not a session — REST is stateless, so the
  // claim has to survive between calls. That means a crash can leave it set
  // while the app is closed, and the head would reopen inside somebody else's
  // halqa without having chosen to. This is the line that makes that
  // impossible.
  //
  // Best-effort by design: no session, no network, or no seat all mean there
  // is nothing to clear, and a launch must never fail because of it.
  try {
    if (Supabase.instance.client.auth.currentUser != null) {
      await Supabase.instance.client.rpc('leave_seat');
    }
  } catch (_) {
    // Offline, or the RPC is not deployed yet. Either way the router reads the
    // profile from the server, so a seat that could not be cleared here is
    // cleared on the next launch that reaches it.
  }

  // 2. Hive
  // AUDIT FIX [PASS 3]: eight boxes were opened here and seven were never read
  // or written by any code in the app. Opening a box reads and validates its
  // file, so those were pure disk I/O blocking the first frame. Each future
  // build step opens the box it actually needs.
  //
  // `engagement` went the same way in `110`. It held the achievement seen-set,
  // and that set was BUILD_18 item 23: a device cannot answer "has this person
  // been congratulated" — it loses the answer on reinstall, on cleared app
  // data, and on the second phone. The answer moved to
  // `member_achievements.celebrated_at`, and the box had nothing left in it.
  await Hive.initFlutter();
  await Future.wait([
    // BUILD_14 brought this one back: the per-prayer reminder switches and the
    // once-a-day Eid greeting marker live here. Rule 12 — boxes open before
    // runApp, never lazily, so a screen can read one synchronously.
    Hive.openBox('settings'),    // prayer reminders + seasonal greeting marker
    // BUILD_15: offline write queue. Programs, attendance and expenses logged
    // without a network connection are saved here and replayed on reconnect.
    // Typed <String>: the queue stores JSON strings, and OfflineQueueService
    // reads it back as Box<String>. Opening it untyped here made that read
    // throw the first time anything queued.
    Hive.openBox<String>('pending'),
    // The last profile the server gave us, so a launch with no signal reaches
    // a dashboard instead of a login screen it cannot get past. See
    // `ProfileCache` for why it is keyed by user id.
    Hive.openBox(ProfileCache.boxName),
  ]);

  // 3. Connectivity — auto-sync the offline queue when the network returns.
  // Must run after Hive (the queue is in a Hive box) and before runApp (so
  // a reconnect during splash still triggers the sync).
  ConnectivityService.init();

  // 3b. The adhan alarm.
  //
  // ⚠️ BEFORE runApp, because a notification tapped while the app was closed is
  // delivered during the plugin's initialisation and there is nothing to
  // receive it otherwise.
  //
  // Only the plugin and the timezone database are prepared here. Nothing is
  // scheduled and no permission is requested — the alarms are re-armed once a
  // profile is known (they are per-account), and the permission prompt belongs
  // on the prayer screen where the person can see what it is for.
  await AdhanAlarm.init();

  // 3c. Push.
  //
  // ⚠️ ALSO BEFORE runApp, and for the same reason as the adhan: a
  // notification tapped while the app was closed is delivered during
  // initialisation, and the background handler has to be registered before
  // any message can arrive.
  //
  // No permission prompt and no token here — see PushService.init(). The
  // token is registered once a profile is known, because a token registered
  // against no account has nowhere to be sent.
  await PushService.init();

  // 4. Device preferences. Loaded before runApp so the theme provider can
  //    read the saved mode synchronously and the first frame is not a flash of
  //    the wrong palette. The session is NOT read here — the router resolves it
  //    itself through currentProfileProvider, which stays correct after a
  //    sign-in or sign-out.
  appPrefs = await SharedPreferences.getInstance();

  runApp(const ProviderScope(child: App()));
}

// The `supabase` client lives in core/supabase_service.dart, not here — see the
// note in that file about the import cycle this would otherwise create.
