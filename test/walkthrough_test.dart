@Tags(['walkthrough'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/io_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/supabase_config.dart';
import 'package:muqaddim/features/ilaqa/ilaqa_dashboard.dart';
import 'package:muqaddim/features/shared/role_shell.dart';
import 'package:muqaddim/features/splash/splash_screen.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/widgets/app_bottom_nav.dart';
import 'package:muqaddim/widgets/more_tile.dart';

import 'integration/harness.dart';
import 'support/preview_fonts.dart';

/// Enters the app as each dummy role and taps through its whole bottom nav.
///
/// ── WHY THIS EXISTS ───────────────────────────────────────────────────────
///
/// The suite had two halves that never met. `design_preview_test` renders real
/// frames but mounts ONE screen with hand-made data. The integration suite
/// signs in as every role for real but never builds a widget. So the thing an
/// owner actually does — get in, tap the tabs, look at it — was the one thing
/// nothing did, and that is precisely where the tab restructure lives: a
/// `StatefulShellRoute` fails at CONSTRUCTION and misbehaves at NAVIGATION,
/// and neither shows up in a type check or in a screen pumped on its own.
///
/// ── ⚠️ THE TWO ZONES, AND WHY THE PROFILES COME OUT OF A FILE ─────────────
///
/// `testWidgets` runs its body inside a `FakeAsync` zone where a real socket's
/// future never completes — so an ordinary `await signIn()` here HANGS rather
/// than failing. `tester.runAsync` steps out to the real event loop, and the
/// walk alternates between the two: pump to mount and start the queries, step
/// out so the responses can land, pump again to render them. That is what puts
/// the organisation's real figures in these frames.
///
/// The one thing that cannot be done that way is the profile the ROUTER reads,
/// because the redirect runs during the very first pump. So it comes from
/// `test/support/real_profiles.json`, captured by
/// `test/integration/access_points_test.dart`, which signs each account in for
/// real and proves it holds the role it was made for.
///
/// Those are REAL rows, not fixtures, and it matters: which tabs a role has is
/// decided by `role`, `department` and the three in-charge flags, so a
/// hand-written profile would be writing the answer instead of checking it.
///
/// ── WHAT THIS PROVES, AND WHAT IT DOES NOT ────────────────────────────────
///
/// PROVES, on every run: every role lands on its own dashboard, every tab in
/// its nav opens without throwing, and exactly one nav bar is on screen after
/// each switch — two would mean a branch route was PUSHED rather than switched
/// to, stacking a second shell, which renders almost correctly and is the
/// failure the tab restructure had to avoid.
///
/// DOES NOT: it says nothing about feel. 60fps, gesture handling and real
/// scroll physics need a device, and no widget test substitutes for one.
///
///     flutter test --tags walkthrough                  # assert
///     flutter test --tags walkthrough --update-goldens # and write the frames
void main() {
  final profiles = _realProfiles();
  final env = TestEnv.load();

  setUpAll(() async {
    await loadPreviewFonts();
    if (env == null) return;

    // ⚠️ THE TWO THINGS THE TEST BINDING TAKES AWAY, PUT BACK.
    //
    // 1. It installs an `HttpOverrides` whose client answers 400 to
    //    everything, so without this every screen renders "That did not load"
    //    and the walk photographs 31 error states.
    // 2. There is no platform side in a test, so the shared_preferences
    //    channel Supabase keeps its session in has no implementation. An
    //    in-memory answer is enough — the session only has to outlive the run.
    HttpOverrides.global = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/shared_preferences'),
      // `getAll` wants the stored map; every writer — set, remove, clear —
      // wants a bool it can null-check. Returning null to `remove` throws
      // inside the plugin, which surfaces on sign-out rather than here.
      (call) async => call.method == 'getAll' ? <String, Object>{} : true,
    );

    // 3. `supabase_flutter` listens for deep links so an emailed magic link
    //    can hand its session to the app. `app_links` is a plugin too, and an
    //    unhandled EventChannel throws while ACTIVATING the stream — during
    //    initialize, before any of this walk has begun. An empty stream is the
    //    honest answer: nothing here arrives by deep link.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, __) {}),
    );

    // Hive.init, not initFlutter: the latter needs path_provider, a plugin.
    Hive.init(Directory.systemTemp.createTempSync('muqaddim_walk').path);
    await Hive.openBox('settings');
    await Hive.openBox<String>('pending');
  });

  // ⚠️ A WHOLE SUPABASE PER TEST, AND IT HAS TO BE.
  //
  // `testWidgets` fails any test that ends with a Timer outstanding, and a
  // live client always has some: dart:io arms a 15-second idle timer on every
  // keep-alive socket, and Realtime pings its WebSocket on a 25-second one.
  // The only way to be rid of them is to force the client shut inside the test
  // body — and a force-closed client cannot serve the NEXT role's sign-in. So
  // each role gets its own client, and its own Supabase around it.
  setUp(() async {
    if (env == null) return;
    _inner = HttpClient();
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
      httpClient: IOClient(_inner),
    );
  });

  tearDown(() async {
    if (env == null) return;
    // After the timer check, which is the point: disposing opens sockets of
    // its own, and they would be the next thing to fail the test they follow.
    await Supabase.instance.dispose();
  });


  for (final role in _roles) {
    testWidgets('${role.label}: lands on its dashboard, every tab opens',
        (tester) async {
      final profile = profiles[role.key];
      if (profile == null) {
        markTestSkipped('no ${role.key} row in real_profiles.json — run '
            'test/integration/access_points_test.dart to capture it');
        return;
      }

      // ⚠️ A PHONE, NOT THE DEFAULT TEST WINDOW. `flutter test` renders into
      // 800x600 logical pixels — a LANDSCAPE surface wider than it is tall,
      // which no user of this app will ever see. Every judgement about whether
      // something is clipped, cramped or hidden behind the nav capsule is
      // meaningless at that size. 390x844 is a stock modern phone.
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      expect(dashboardFor(profile), role.root,
          reason: 'the captured ${role.key} account routes to '
              '${dashboardFor(profile)}, so this walk would be tapping '
              'through the wrong nav entirely.');

      // ⚠️ SIGNED IN FOR REAL, INSIDE `runAsync`.
      //
      // Everything in a `testWidgets` body runs in a FakeAsync zone where a
      // real socket's future never completes — awaiting a sign-in there hangs
      // forever rather than failing, which is exactly what it did. `runAsync`
      // steps out to the real event loop for the duration of its callback,
      // which is the only way real I/O and a widget tree coexist in one test.
      //
      // Without an account the walk still runs; it just renders the loading
      // and error states rather than the organisation's real screens.
      final account = env?.account(role.key);
      if (account != null) {
        await tester.runAsync(() async {
          final auth = Supabase.instance.client.auth;
          try {
            await auth.signInWithPassword(
                email: account.email, password: account.password);
          } on AuthException catch (e) {
            // ⚠️ A DEAD ACCOUNT MUST NOT FAIL THIS SUITE, because the session
            // is not what it is testing. The profile the router reads comes
            // from `real_profiles.json` and `currentProfileProvider` is
            // overridden with it, so every assertion below — each role lands
            // on its own dashboard, each tab opens, exactly one nav bar — runs
            // identically with no session at all. Signing in only fills the
            // frames with the organisation's real figures.
            //
            // The header has always promised this ("without an account the
            // walk still runs"), and the promise was false for one reason: an
            // account NAMED in `.env.local` but deleted from the database
            // throws here instead of being absent. All seven test accounts
            // went that way when the database was rebuilt, and took the whole
            // suite — including its routing coverage — down with them.
            //
            // ⚠️ `AuthException` ONLY. A network failure or a wrong URL is a
            // real problem with the run and should still stop it.
            // ignore: avoid_print
            print('walkthrough: no session for ${role.key} (${e.message}); '
                'rendering loading/error states instead of real figures.');
          }
        });
      }

      final container = ProviderContainer(overrides: [
        currentProfileProvider.overrideWith(_Signed.new),
      ]);
      _Signed.who = profile;
      var disposed = false;
      addTearDown(() {
        if (!disposed) container.dispose();
      });

      // ⚠️ RESOLVED BEFORE THE ROUTER IS BUILT, AND IT HAS TO BE.
      //
      // The splash branch of the redirect reads the profile with
      // `.valueOrNull` and sends a null to `/login`. On the very first frame
      // the provider is still AsyncLoading even though its body is a one-line
      // `async` — so without this await, all seven roles land on the login
      // screen and the walk cannot find a single tab.
      await container.read(currentProfileProvider.future);

      // ⚠️ THE SPLASH GATE HOLDS EVERY ROUTE UNTIL THIS FLIPS. The redirect
      // sends any other location back to the splash while the flag is false,
      // so without this the walk photographs the splash seven times.
      container.read(splashCompleteProvider.notifier).done();

      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          routerConfig: container.read(routerProvider),
        ),
      ));
      await _settle(tester);

      // Report WHERE it landed, not merely that a tab was missing. A Finder's
      // "No element" says nothing about which screen is actually on top.
      expect(find.byType(AppBottomNav), findsOneWidget,
          reason: 'no bottom nav after landing. Text on screen: '
              '${_texts(tester)}');

      final tabs = AppBottomNav.itemsFor(profile);
      for (var i = 0; i < tabs.length; i++) {
        // ⚠️ BY ICON, AND SCOPED TO THE NAV. An UNSELECTED tab is a 44pt icon
        // with no label at all — only the selected one gets text, because the
        // label is what used to overflow the capsule. So `find.text(label)`
        // matches exactly the tab you are already on and nothing else, which
        // is a walk that never moves. Scoped to the nav because the same icon
        // is often on a dashboard card pointing at the same place.
        await tester.tap(find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.byIcon(tabs[i].icon),
        ));
        await _settle(tester);

        expect(find.byType(AppBottomNav), findsOneWidget,
            reason: 'after tapping "${tabs[i].label}" there are '
                '${tester.widgetList(find.byType(AppBottomNav)).length} nav '
                'bars on screen. Two means a branch route was PUSHED rather '
                'than switched to, stacking a second shell on the root.');
        expect(find.byType(RoleTabShell), findsOneWidget);

        // ⚠️ WRITTEN, NEVER COMPARED. These frames show LIVE organisation
        // data over the public internet: the figures move, a Rudad gets
        // filed, and a query that answered in 300ms answers in 900ms and is
        // photographed one shimmer later. Comparing them pixel-for-pixel
        // produces a suite that goes red overnight on nobody's change — the
        // exact failure `design_preview_test` pins its clock to avoid, and
        // one that no amount of pinning fixes here, because the variable is
        // the organisation itself.
        //
        // So the frames are an output, not an assertion. What IS asserted
        // runs above and holds on every run: the role landed on its own
        // dashboard, the tab opened, and there is exactly one nav bar.
        if (autoUpdateGoldenFiles) {
          final slug = tabs[i].label.toLowerCase().replaceAll(' ', '_');
          await expectLater(find.byType(MaterialApp),
              matchesGoldenFile('preview/walk_${role.key}_${i}_$slug.png'));
        }
      }

      // ── The board every role is entitled to ────────────────────────────
      //
      // Owner: the leaderboard "should be accessible by all" — a Finance Rufqa
      // should be able to open More, find it, and see what the Nazim sees.
      // Only two navs carry a Leaderboard TAB, so for everybody else this is
      // the whole path, and it is worth walking rather than asserting from the
      // source that a tile exists.
      if (!tabs.any((t) => t.label == 'Leaderboard')) {
        await tester.tap(find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.byIcon(tabs.last.icon),
        ));
        await _settle(tester);

        final tile = find.widgetWithText(MoreTile, 'Leaderboard');
        await tester.scrollUntilVisible(tile, 200,
            scrollable: find.byType(Scrollable).first);
        await tester.pump();
        expect(tile, findsOneWidget,
            reason: "no Leaderboard tile on the ${role.label}'s More screen, "
                'so this role has no way to reach the board at all.');

        await tester.tap(tile);
        // Twice: the board fires three queries of its own plus the period
        // snapshot behind the top banner, and one settle's worth of real time
        // photographed a shimmer under a banner still saying "Nothing ranked
        // yet" — which reads as an empty board rather than a loading one.
        await _settle(tester);
        await _settle(tester);

        // The same three boards the Nazim's tab opens — not a members-only
        // cut-down. There is no role gating inside `LeaderboardScreen`, and
        // this is what holds that true.
        for (final board in ['Members', 'Circles', 'Pockets']) {
          expect(find.text(board), findsWidgets,
              reason: 'the ${role.label} opened the leaderboard and the '
                  '"$board" board is missing. Every role gets the whole '
                  'board or the tile is a lie.');
        }

        if (autoUpdateGoldenFiles) {
          await expectLater(find.byType(MaterialApp),
              matchesGoldenFile('preview/walk_${role.key}_9_leaderboard.png'));
        }
      }

      // ⚠️ TORN DOWN INSIDE THE BODY, NOT IN A tearDown. `testWidgets` fails a
      // test that ends with a Timer still outstanding, and it checks BEFORE
      // tearDowns run. `cacheFor` arms a three-minute timer on 27 providers —
      // by design, that is the provider cache — so every role here would end
      // holding a fistful of them. Unmounting first lets Riverpod run the
      // `onDispose` that cancels each one.
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      disposed = true;
      await _shutdownNetwork(tester);
    });
  }

  // ── The tier above the halqa ───────────────────────────────────────────
  //
  // ⚠️ ITS OWN TEST, NOT A ROW IN `_roles`. The region head has no bottom nav
  // and no `RoleTabShell`: `Routes.ilaqa` is a single screen by design, so
  // every assertion the loop above makes — one nav bar, a tab per icon, a
  // Leaderboard tile on More — is meaningless here. Sharing the loop would
  // mean loosening it for everybody else, which is how a walk stops walking.
  testWidgets('Nazim-e-Ilaqa: lands on the region board', (tester) async {
    final profile = profiles['ilaqa'];
    if (profile == null) {
      markTestSkipped('no ilaqa row in real_profiles.json — run '
          'test/integration/access_points_test.dart to capture it');
      return;
    }

    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    expect(dashboardFor(profile), Routes.ilaqa,
        reason: 'the captured ilaqa account routes to '
            '${dashboardFor(profile)} rather than the region board.');

    final account = env?.account('ilaqa');
    if (account != null) {
      await tester.runAsync(() async {
        try {
          await Supabase.instance.client.auth.signInWithPassword(
              email: account.email, password: account.password);
        } on AuthException catch (e) {
          // ignore: avoid_print
          print('walkthrough: no session for ilaqa (${e.message}); '
              'rendering loading/error states instead of real figures.');
        }
      });
    }

    final container = ProviderContainer(overrides: [
      currentProfileProvider.overrideWith(_Signed.new),
    ]);
    _Signed.who = profile;
    var disposed = false;
    addTearDown(() {
      if (!disposed) container.dispose();
    });
    await container.read(currentProfileProvider.future);
    container.read(splashCompleteProvider.notifier).done();

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        routerConfig: container.read(routerProvider),
      ),
    ));
    await _settle(tester);

    expect(find.byType(IlaqaDashboard), findsOneWidget,
        reason: 'the region head did not land on his dashboard. Text on '
            'screen: ${_texts(tester)}');

    // ⚠️ HE HAS A NAV NOW. `/ilaqa` was one plain route until the region tier
    // was given the Nazim's frame; a missing nav here means the shell route
    // failed at CONSTRUCTION, which renders as a bare screen rather than an
    // error.
    expect(find.byType(AppBottomNav), findsOneWidget,
        reason: 'no bottom nav on the region dashboard — the shell did not '
            'build. Text on screen: ${_texts(tester)}');

    final tabs = AppBottomNav.itemsFor(profile);
    expect(tabs.map((t) => t.label), contains('Halqas'),
        reason: 'the region head was given the wrong nav: '
            '${tabs.map((t) => t.label).toList()}');

    // Walk to the board, which is a tab now rather than the whole application.
    await tester.tap(find.descendant(
      of: find.byType(AppBottomNav),
      matching: find.byIcon(tabs[1].icon),
    ));
    await _settle(tester);

    // ⚠️ THE ONE ASSERTION THAT IS ABOUT THE TIER RATHER THAN THE ROUTE.
    // `ilaqa_halqa_board()` runs behind the widened `can_see_halqa`, so this
    // row on screen is the seal admitting the ilaqa tier over a real socket.
    // Without it the walk would pass just as happily on an empty board.
    expect(find.text('Paposh'), findsWidgets,
        reason: 'signed in as the region head and his own halqa is not on the '
            'board. Text on screen: ${_texts(tester)}');

    if (autoUpdateGoldenFiles) {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('preview/walk_ilaqa_1_halqas.png'));
    }

    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    disposed = true;
    await _shutdownNetwork(tester);
  });
}

/// Pumps, lets the real queries actually finish, then pumps again.
///
/// ── ⚠️ WHY THIS ALTERNATES, AND WHY IT IS NOT `pumpAndSettle` ─────────────
///
/// Two separate problems, one shape.
///
/// The first: a screen's providers fire their queries during `pump`, but a
/// `pump` runs in FAKE time — the HTTP futures they created cannot complete
/// inside it, no matter how many frames are pumped. `runAsync` hands control
/// to the REAL event loop, which is where those responses land. So the walk
/// has to alternate: pump to mount and let the fetches start, step out to let
/// them return, pump again to render what came back.
///
/// The second: `pumpAndSettle` throws when the frame never stops changing,
/// and several animations here are meant to run forever — chiefly the shimmer
/// shown while a query is in flight. A bounded pump takes the frame it can
/// get, which is what looking at it needs.
Future<void> _settle(WidgetTester tester) async {
  for (var round = 0; round < 6; round++) {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // Real wall-clock time, for the real responses. Generous on purpose: this
    // is a live database over the public internet, and a frame photographed
    // half a second early is a shimmer rather than the screen. Several rounds
    // rather than one long wait, because a dashboard's queries CHAIN — the
    // summary arrives, the widget it feeds mounts, and that one asks for more.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 900)));
  }
  await tester.pump(const Duration(milliseconds: 50));
}

/// The rows `access_points_test` captured, keyed by role.
Map<String, Profile> _realProfiles() {
  final f = File('test/support/real_profiles.json');
  if (!f.existsSync()) return const {};
  final raw = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      e.key: Profile.fromJson(Map<String, dynamic>.from(e.value as Map)),
  };
}

typedef _Role = ({String key, String label, String root});

const _roles = <_Role>[
  (key: 'nazim', label: 'Nazim', root: Routes.nazim),
  (key: 'circle', label: 'Circle In-Charge', root: Routes.circle),
  (key: 'bazm', label: 'Bazm In-Charge', root: Routes.bazm),
  (key: 'pocket', label: 'Pocket In-Charge', root: Routes.pocket),
  (key: 'finance', label: 'Finance Rufqa', root: Routes.finance),
  (key: 'library', label: 'Library Rufqa', root: Routes.library),
  (key: 'member', label: 'Member', root: Routes.member),
];

/// Stands in for the real profile fetch.
///
/// ⚠️ A CLASS, NOT A CLOSURE. `currentProfileProvider` is code-generated, so
/// `overrideWith` wants a builder for the notifier itself rather than a value.
/// The profile travels on a static because the override is constructed by
/// Riverpod, which passes it nothing.
class _Signed extends CurrentProfile {
  static Profile? who;

  @override
  Future<Profile?> build() async => who;
}

/// The first dozen strings on screen — enough to name the screen in a failure.
List<String?> _texts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data)
    .where((s) => s != null && s.isNotEmpty)
    .take(12)
    .toList();

/// This role's HTTP client, kept so it can be forced shut inside the body.
late HttpClient _inner;

/// Closes every socket the walk opened, and lets the cancellations land.
///
/// ⚠️ CALLED AT THE END OF THE TEST BODY, NOT FROM A `tearDown`. `testWidgets`
/// checks for outstanding Timers as soon as the body returns and BEFORE any
/// tearDown runs, so cleanup that lives in a tearDown is cleanup that happens
/// after the failure it was meant to prevent.
///
/// Two sources, both of them normal and correct in a real app:
///   · dart:io's connection pool arms a 15s idle timer per keep-alive socket
///   · Realtime pings its WebSocket on a 25s timer
Future<void> _shutdownNetwork(WidgetTester tester) async {
  try {
    await Supabase.instance.client.removeAllChannels();
    Supabase.instance.client.realtime.disconnect();
  } catch (_) {
    // Nothing was subscribed, or it is already gone. Not worth failing over.
  }
  // Force: a graceful close WAITS on the very idle timers this is removing.
  _inner.close(force: true);

  // Then run the fake clock past every timer either of them armed. Cancelling
  // a WebSocket ping arms a close timeout of its own, so draining is more
  // reliable than chasing each one — and fake time costs nothing to skip.
  await tester.pump(const Duration(seconds: 60));
}
