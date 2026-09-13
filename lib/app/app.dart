import 'package:flutter/material.dart';
import '../core/push_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';

import '../core/islamic_calendar.dart';
import '../features/shared/season_greeting.dart';
import '../providers/adhan_settings_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../core/notification_route.dart';
import '../core/supabase_service.dart';
import '../features/shared/office_orientation.dart';
import '../providers/office_overview_provider.dart';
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

class _AppState extends ConsumerState<App> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // ⚠️ AFTER THE FIRST FRAME, NOT DURING IT. Reading a provider's notifier
    // inside `initState` runs while the widget tree is still building, and
    // `refresh()` writes state.
    //
    // A week of alarms is armed at a time, so this is not merely a nicety: the
    // adhan would work for seven days and then stop, with nothing to notice.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(adhanSettingsProvider.notifier).refresh();
        ref.read(ramadanAlarmSettingsProvider.notifier).refresh();
      }
      // Re-registered on every launch, not only on sign-in: a token can be
      // reissued by a restore, a cleared storage or an OS upgrade, and the
      // device would otherwise go quiet with nothing to say why.
      PushService.registerForCurrentUser();

      // ⚠️ WIRED HERE BECAUSE THIS IS WHERE BOTH HALVES EXIST. A tapped
      // notification needs the ROUTER to navigate and the PROFILE to know
      // where "your Rudad" or "your wall" is — `PushService` is static and has
      // neither, and giving it either would put role and route knowledge in a
      // file that has no way to keep up with `router.dart`.
      //
      // Attaching also drains a tap that arrived before this ran, which is the
      // cold-start case: the notification that LAUNCHED the app is delivered
      // inside `main()`, long before there is a router.
      PushService.attachTapHandler(_openNotification);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back to the app re-asks who you are.
  ///
  /// ── ⚠️ THE BUG THIS EXISTS FOR, STATED PLAINLY ────────────────────────────
  /// The Nazim appoints somebody Circle In-Charge. That person opens the app
  /// and is shown as a plain member — for fifteen to twenty minutes, in
  /// production, reported by the owner.
  ///
  /// It is NOT a provider-disposal race. Disposal and re-subscription cost one
  /// frame; this lasted twenty minutes. `currentProfileProvider` is fetched
  /// once and then held, `profiles` is not in the realtime publication, and no
  /// `invalidate` anywhere fires when SOMEBODY ELSE changes your row — so the
  /// stale role survives until `authStateProvider` happens to emit, and the
  /// thing that eventually makes it emit is Supabase's own token refresh.
  /// Twenty minutes is that interval, not a race.
  ///
  /// So the app asks again at the one moment it reliably can: when the person
  /// picks the phone back up, which is exactly when they were told to go and
  /// look.
  ///
  /// ⚠️ THE EXPIRED-SESSION CHECK COMES FIRST, and it is not tidiness. Asking
  /// with a dead token is how a row gets written with `auth.uid()` NULL — and
  /// `halqa_id` on forty-one tables defaults to `my_halqa_id()`, which is NULL
  /// for a session-less caller, producing rows the restrictive seal then hides
  /// from everybody forever. Patch 179 exists because eighteen roster rows went
  /// that way.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;

    final session = supabase.auth.currentSession;
    if (session == null) return; // Signed out; the router already knows.

    if (session.isExpired) {
      // ⚠️ REFRESH, NOT SIGN OUT. The refresh token long outlives the access
      // token, so an expired access token is the NORMAL state after a few
      // hours in the background — signing out here would log the whole
      // organisation out every morning. Only a refresh that actually fails
      // means the session is gone, and `signOut` then emits `signedOut`,
      // which walks the chain in `auth_provider.dart` down to `/login`.
      supabase.auth.refreshSession().then(
        (_) => _refetchProfile(),
        onError: (_) => supabase.auth.signOut(),
      );
      return;
    }

    _refetchProfile();
  }

  void _refetchProfile() {
    if (!mounted) return;
    ref.invalidate(currentProfileProvider);
  }

  /// Where a tapped notification lands.
  ///
  /// ⚠️ NAVIGATES ONLY WHERE THERE IS SOMEWHERE TO GO. An unknown type, or one
  /// whose screen this role does not have, opens the app and stops — which is
  /// what tapping did for every type before this existed. Guessing a route
  /// would be worse than doing nothing: `isRouteAllowed` bounces a role out of
  /// another's subtree, so a wrong guess is a notification that dumps you on
  /// your dashboard as if it were broken.
  void _openNotification(Map<String, dynamic> data) {
    if (!mounted) return;
    final profile = ref.read(currentProfileProvider).valueOrNull;
    if (profile == null) return;

    final target = notificationRoute(data, profile);
    if (target == null) return;
    ref.read(routerProvider).go(target);
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    // Watched, not passed in: the More screens flip this and the whole app has
    // to repaint. `main()` seeds it via `appPrefs` before `runApp`, so the
    // first frame is already the right palette.
    final themeMode = ref.watch(themeModeSettingProvider);

    // ⚠️ THE SEASON IS PASSED INTO BOTH THEMES, NOT SWAPPED FOR ONE OF THEM.
    // Ramadan has a day palette and a night palette, and most of Ramadan is
    // read after dark — taraweeh, sehri, the last ten nights. Forcing the
    // cream look would override a setting somebody chose for their eyes, in
    // the month they use the app latest at night.
    final season = ref.watch(activeSeasonProvider);

    // ⚠️ AND THE SEASON CHANGES WHETHER THERE ARE ANY. The Nazim's
    // declaration arrives over realtime, so a phone sitting on a dashboard on
    // the night of sighting learns it is Ramadan without being touched — and
    // the sehri alarm for the morning has to be armed at that moment, not at
    // the next launch. Re-arming when the season LEAVES matters just as much:
    // otherwise a week of sehri alarms outlives Ramadan and wakes somebody at
    // 4am on Eid.
    ref.listen(currentSeasonProvider, (previous, next) {
      if (previous == next) return;
      ref.read(ramadanAlarmSettingsProvider.notifier).refresh();
    });

    // Signing in or out changes WHOSE alarms these are — the preferences are
    // per account since BUILD_18 item 31, because device-wide keys gave one
    // person's choices to everybody on a shared phone. `listen` rather than
    // `watch`: this reacts to a change, it does not render anything.
    ref.listen(currentProfileProvider, (previous, next) {
      if (previous?.valueOrNull?.id == next.valueOrNull?.id) return;
      ref.read(adhanSettingsProvider.notifier).refresh();
      ref.read(ramadanAlarmSettingsProvider.notifier).refresh();
      // The push token is per ACCOUNT, not per device — FCM hands the app one
      // token per install, so a second person signing in on the same phone
      // must take it over or they would keep receiving the first person's
      // notifications. `register_device` (127 §3) is an upsert that MOVES it.
      PushService.registerForCurrentUser();
    });

    return MaterialApp.router(
      title: 'Muqaddim',
      theme: buildAppTheme(season: season),
      darkTheme: buildDarkTheme(season: season),
      themeMode: themeMode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      // ⚠️ WRAPS THE NAVIGATOR, WHICH IS WHY IT PUSHES BY ROUTE. Everything
      // under `builder` sits ABOVE the router's Navigator, so there is no
      // navigator context here to push a page into — the trigger goes through
      // `routerProvider` instead. It lives here rather than on a dashboard
      // because there are seven dashboards and the orientation belongs to all
      // of them.
      // ⚠️ THE GREETING IS OUTSIDE THE ORIENTATION, SO IT PUSHES SECOND AND
      // LANDS ON TOP. Somebody promoted on the first morning of Ramadan gets
      // both; Ramadan Mubarak is the one that should be in front of them, and
      // their orientation is waiting underneath when they dismiss it.
      builder: (_, child) => _SeasonGreetingTrigger(
        child: _OfficeOrientationTrigger(
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Shows Ramadan Mubarak or Eid Mubarak, once a year each.
///
/// ── WHY IT LIVES HERE AND NOT ON A DASHBOARD ──────────────────────────────
/// There are seven dashboards and Ramadan belongs to all of them. Same
/// reasoning as the orientation below, and the same mechanism: this wraps the
/// Navigator, so it has no navigator context of its own and goes through
/// `routerProvider`.
///
/// ── ⚠️ WHY IT WAITS FOR THE PROFILE ───────────────────────────────────────
/// The claim is keyed per account — every phone in this organisation is
/// shared — so claiming before anybody has signed in would spend the greeting
/// under a null uid and the real person would never see it.
class _SeasonGreetingTrigger extends ConsumerStatefulWidget {
  final Widget child;

  const _SeasonGreetingTrigger({required this.child});

  @override
  ConsumerState<_SeasonGreetingTrigger> createState() =>
      _SeasonGreetingTriggerState();
}

class _SeasonGreetingTriggerState
    extends ConsumerState<_SeasonGreetingTrigger> {
  /// In-session guard. The gate already guarantees once per season across
  /// launches; this is the narrower one, because `build` runs on every rebuild
  /// and the season provider can deliver the same value many times.
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;

    if (profile != null && !_handled) {
      final season = ref.watch(currentSeasonProvider);
      final year = HijriCalendar.now().hYear;

      if (season != IslamicSeason.none &&
          SeasonGreetingGate.claim(season, year, uid: profile.id)) {
        _handled = true;
        // Post-frame: navigating during a build is an error in itself, and the
        // season can change during one — the Nazim's declaration arrives over
        // realtime and lands mid-frame like any other provider update.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref
                .read(routerProvider)
                .push('${Routes.seasonGreeting}/${season.name}');
          }
        });
      }
    }

    return widget.child;
  }
}

/// Shows the new office-holder their orientation, once.
///
/// ── WHY IT WAITS FOR THE PROFILE ──────────────────────────────────────────
/// `myOfficeOverviewProvider` calls an RPC that reads `auth.uid()`. Watched
/// unconditionally it would fire on the launch screen with no session, cache a
/// null, and then never re-ask — so the orientation would be missed by exactly
/// the person who just signed in. Hanging the watch off the profile means the
/// provider is created when there is somebody to ask about, and disposed and
/// re-created when the account changes.
class _OfficeOrientationTrigger extends ConsumerStatefulWidget {
  final Widget child;

  const _OfficeOrientationTrigger({required this.child});

  @override
  ConsumerState<_OfficeOrientationTrigger> createState() =>
      _OfficeOrientationTriggerState();
}

class _OfficeOrientationTriggerState
    extends ConsumerState<_OfficeOrientationTrigger> {
  /// In-session guard. `OfficeOrientationGate` already guarantees once per
  /// office across launches; this is the narrower guarantee, because `build`
  /// runs on every rebuild and a provider can deliver the same data twice.
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(currentProfileProvider).valueOrNull != null;

    if (signedIn && !_handled) {
      final office = ref.watch(myOfficeOverviewProvider).valueOrNull;
      if (office != null && OfficeOrientationGate.claim(office)) {
        _handled = true;
        // ⚠️ POST-FRAME. Navigating during a build is an error in itself, and
        // the office arrives during one.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ref.read(routerProvider).push(Routes.officeOrientation);
        });
      }
    }

    return widget.child;
  }
}
