import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/features/splash/splash_screen.dart';

/// The redirect must HOLD POSITION while the profile is loading.
///
/// ⚠️ THE DEFECT THIS GUARDS IS ORDERING, NOT PRESENCE. A loading `AsyncValue`
/// has `valueOrNull == null`, which the next branch reads as "signed out" and
/// sends to /login. The `isLoading` check is only correct ABOVE that branch —
/// move it below and the line is still there, still looks right, and every
/// profile refresh throws a signed-in person out to the login screen for as
/// long as the fetch takes.
///
/// That matters more since `app.dart` re-fetches the profile on resume: a
/// refresh now happens every time somebody picks their phone up.
class _NeverResolves extends CurrentProfile {
  @override
  Future<Profile?> build() => Completer<Profile?>().future;
}

class _SignedOut extends CurrentProfile {
  @override
  Future<Profile?> build() async => null;
}

class _SplashDone extends SplashComplete {
  @override
  bool build() => true;
}

ProviderContainer _container(CurrentProfile Function() profile) {
  final c = ProviderContainer(overrides: [
    currentProfileProvider.overrideWith(profile),
    // The splash gate holds every route at /splash until it has played, which
    // would mask what this test is asking about.
    splashCompleteProvider.overrideWith(_SplashDone.new),
    // ⚠️ SPELLED OUT, BECAUSE IT IS THIS FILE'S PREMISE. The redirect asks
    // separately whether a session exists, so that no signal stops meaning
    // signed out — see `offline_session_test.dart`. Both cases here are about
    // somebody who genuinely is not signed in, and saying so keeps this test
    // asking its own question. Unoverridden it would reach for Supabase, which
    // is not initialised in a unit test.
    hasSessionProvider.overrideWithValue(false),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  testWidgets('a loading profile does not bounce anybody to /login',
      (tester) async {
    final c = _container(_NeverResolves.new);
    final router = c.read(routerProvider);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();

    expect(router.routerDelegate.currentConfiguration.uri.path, isNot(Routes.login),
        reason: 'a profile that has not resolved yet was read as signed out');
  });

  testWidgets('a resolved null profile still goes to /login', (tester) async {
    // ⚠️ THE OTHER HALF, AND IT IS WHAT MAKES THE TEST ABOVE MEAN ANYTHING.
    // A redirect that never sent anybody to /login would pass the first test
    // and be catastrophically wrong. Signing out must still land there — the
    // guarantee `authStateProvider` being keepAlive is documented to preserve.
    final c = _container(_SignedOut.new);
    final router = c.read(routerProvider);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    expect(router.routerDelegate.currentConfiguration.uri.path, Routes.login);
  });
}
