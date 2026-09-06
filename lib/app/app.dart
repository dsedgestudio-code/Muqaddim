import 'package:flutter/material.dart';
import '../core/push_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/adhan_settings_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import 'router.dart';
import 'theme.dart';

/// The root.
///
/// ⚠️ STATEFUL FOR ONE REASON: THE ADHAN HAS TO BE RE-ARMED, AND `build` IS THE
/// WRONG PLACE TO DO ANYTHING.
///
/// The first version of this called
/// `ref.read(adhanSettingsProvider.notifier).refresh()` straight from `build`.
/// That is a side effect in a build method, and it did exactly what one does:
/// `refresh()` sets state → the widget rebuilds → it calls `refresh()` again.
/// On the web it also reached a plugin with no browser implementation, so every
/// turn of that loop threw as well. The result was a console filling with
/// errors on the login screen, before anybody had signed in.
///
/// `ref.listen` fires only when the value CHANGES, and `initState` runs once —
/// which together are what "on launch, and whenever the account changes"
/// actually means.
class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  @override
  void initState() {
    super.initState();

    // ⚠️ AFTER THE FIRST FRAME, NOT DURING IT. Reading a provider's notifier
    // inside `initState` runs while the widget tree is still building, and
    // `refresh()` writes state.
    //
    // A week of alarms is armed at a time, so this is not merely a nicety: the
    // adhan would work for seven days and then stop, with nothing to notice.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(adhanSettingsProvider.notifier).refresh();
      // Re-registered on every launch, not only on sign-in: a token can be
      // reissued by a restore, a cleared storage or an OS upgrade, and the
      // device would otherwise go quiet with nothing to say why.
      PushService.registerForCurrentUser();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    // Watched, not passed in: the More screens flip this and the whole app has
    // to repaint. `main()` seeds it via `appPrefs` before `runApp`, so the
    // first frame is already the right palette.
    final themeMode = ref.watch(themeModeSettingProvider);

    // Signing in or out changes WHOSE alarms these are — the preferences are
    // per account since BUILD_18 item 31, because device-wide keys gave one
    // person's choices to everybody on a shared phone. `listen` rather than
    // `watch`: this reacts to a change, it does not render anything.
    ref.listen(currentProfileProvider, (previous, next) {
      if (previous?.valueOrNull?.id == next.valueOrNull?.id) return;
      ref.read(adhanSettingsProvider.notifier).refresh();
      // The push token is per ACCOUNT, not per device — FCM hands the app one
      // token per install, so a second person signing in on the same phone
      // must take it over or they would keep receiving the first person's
      // notifications. `register_device` (127 §3) is an upsert that MOVES it.
      PushService.registerForCurrentUser();
    });

    return MaterialApp.router(
      title: 'Muqaddim',
      theme: buildAppTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: themeMode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
