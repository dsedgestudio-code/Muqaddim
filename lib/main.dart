import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/connectivity_service.dart';
import 'core/secure_session_storage.dart';
import 'core/supabase_config.dart';
import 'providers/settings_provider.dart';
import 'core/timeout_http_client.dart';
import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Supabase
  // (BUILD_00 also called Firebase.initializeApp() here. Firebase was dropped —
  //  push notifications use Supabase Realtime, which needs no separate init.)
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

  // 2. Hive
  // AUDIT FIX [PASS 3]: eight boxes were opened here and seven were never read
  // or written by any code in the app — `engagement` is the only one used
  // (role_shell.dart). Opening a box reads and validates its file, so seven of
  // these were pure disk I/O blocking the first frame. Each future build step
  // opens the box it actually needs.
  await Hive.initFlutter();
  await Future.wait([
    Hive.openBox('engagement'),  // streak + achievement cache (role_shell)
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
  ]);

  // 3. Connectivity — auto-sync the offline queue when the network returns.
  // Must run after Hive (the queue is in a Hive box) and before runApp (so
  // a reconnect during splash still triggers the sync).
  ConnectivityService.init();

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
