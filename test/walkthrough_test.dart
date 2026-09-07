@Tags(['walkthrough'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/role_shell.dart';
import 'package:muqaddim/features/splash/splash_screen.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/widgets/app_bottom_nav.dart';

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
/// ── ⚠️ WHY THE PROFILES COME OUT OF A FILE ────────────────────────────────
///
/// `testWidgets` runs its body inside a `FakeAsync` zone, so a real socket
/// never completes — signing in here HANGS rather than failing. The real
/// sign-in therefore lives in `test/integration/access_points_test.dart`,
/// which proves each account works and writes what it found to
/// `test/support/real_profiles.json` for this file to render.
///
/// These are REAL rows, not fixtures, and it matters: which tabs a role has is
/// decided by `role`, `department` and the three in-charge flags, so a
/// hand-written profile would be writing the answer instead of checking it.
///
/// ── WHAT THIS PROVES, AND WHAT IT DOES NOT ────────────────────────────────
///
/// PROVES: every role lands on its own dashboard; every tab in its nav opens
/// without throwing; and exactly one nav bar is on screen after each switch —
/// a PUSHED branch route would stack a second shell, which is the failure the
/// whole restructure had to avoid and which renders almost correctly.
///
/// DOES NOT: there is no network here, so every screen's data sits in its
/// loading state. This checks navigation and chrome, NOT content. Content per
/// role is the integration suite's job, and feel needs a real device.
///
///     flutter test --tags walkthrough                  # assert
///     flutter test --tags walkthrough --update-goldens # and look
void main() {
  final profiles = _realProfiles();

  setUpAll(loadPreviewFonts);

  for (final role in _roles) {
    testWidgets('${role.label}: lands on its dashboard, every tab opens',
        (tester) async {
      final profile = profiles[role.key];
      if (profile == null) {
        markTestSkipped('no ${role.key} row in real_profiles.json — run '
            'test/integration/access_points_test.dart to capture it');
        return;
      }

      expect(dashboardFor(profile), role.root,
          reason: 'the captured ${role.key} account routes to '
              '${dashboardFor(profile)}, so this walk would be tapping '
              'through the wrong nav entirely.');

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

        final slug = tabs[i].label.toLowerCase().replaceAll(' ', '_');
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('preview/walk_${role.key}_${i}_$slug.png'));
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
    });
  }
}

/// Pumps a fixed number of frames rather than settling.
///
/// ⚠️ `pumpAndSettle` THROWS ON A NEVER-ENDING ANIMATION, and this app has
/// several that are meant to run forever — chiefly the shimmer placeholder
/// shown while a query is in flight, which with no network is every data
/// screen here. A bounded pump takes the frame it can get, which is what
/// looking at it needs.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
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
