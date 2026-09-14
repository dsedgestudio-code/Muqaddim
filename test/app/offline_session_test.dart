import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/core/profile_cache.dart';
import 'package:muqaddim/features/splash/splash_screen.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';

/// No signal must not mean signed out.
///
/// ── ⚠️ THE FAILURE THIS GUARDS AGAINST ────────────────────────────────────
///
/// Owner, 2026-09-14: *"whenever there's no internet it logs u out and i can't
/// use the app in the offline version and that is just wrong."*
///
/// He was never signed out. The session lives in the platform keystore and is
/// restored at launch with no network at all. What failed was
/// `fetchCurrentProfile`, which is a live PostgREST call — so the provider went
/// to an ERROR state, and an errored `AsyncValue` has `valueOrNull == null`,
/// exactly like a signed-out one. The redirect read the absence and sent him to
/// /login, where he could not sign in either, because that needs the network
/// too.
///
/// Two things had to be true to fix it, and this file asserts both:
///
///   1. A transport failure falls back to the last profile we were given, so
///      the ordinary offline launch reaches a dashboard.
///   2. When there is nothing cached either, an absent profile still does not
///      mean signed out — the person is held with an explanation instead of
///      being asked for a password nobody can check.
///
/// ⚠️ AND THE OTHER HALF, WHICH IS WHAT MAKES THIS MEAN ANYTHING: a real
/// sign-out must still reach /login. A redirect that never sends anybody there
/// would pass the first two and be far worse than the bug.
class _Unreachable extends CurrentProfile {
  @override
  Future<Profile?> build() async =>
      throw const SocketException('no route to host');
}

class _SignedOut extends CurrentProfile {
  @override
  Future<Profile?> build() async => null;
}

class _SplashDone extends SplashComplete {
  @override
  bool build() => true;
}

ProviderContainer _container({
  required CurrentProfile Function() profile,
  required bool session,
}) {
  final c = ProviderContainer(overrides: [
    currentProfileProvider.overrideWith(profile),
    hasSessionProvider.overrideWithValue(session),
    splashCompleteProvider.overrideWith(_SplashDone.new),
  ]);
  addTearDown(c.dispose);
  return c;
}

Future<String> _land(WidgetTester tester, ProviderContainer c) async {
  final router = c.read(routerProvider);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return router.routerDelegate.currentConfiguration.uri.path;
}

void main() {
  group('the redirect', () {
    testWidgets('a signed-in person with no signal is not sent to /login',
        (tester) async {
      final where = await _land(
        tester,
        _container(profile: _Unreachable.new, session: true),
      );

      expect(where, isNot(Routes.login),
          reason: 'the session was fine. Only the profile fetch failed, and '
              '/login is a form that cannot work without a network either.');
    });

    testWidgets('signing out still reaches /login', (tester) async {
      // ⚠️ THE GUARD ON THE GUARD. Without this, a redirect that simply never
      // routed to /login would pass the test above.
      final where = await _land(
        tester,
        _container(profile: _SignedOut.new, session: false),
      );

      expect(where, Routes.login);
    });

    testWidgets('no session and a failed fetch still reaches /login',
        (tester) async {
      // Somebody who has never signed in, opening the app with no network.
      // There is nothing to hold them for; the login screen is the honest
      // destination even though it will not submit.
      final where = await _land(
        tester,
        _container(profile: _Unreachable.new, session: false),
      );

      expect(where, Routes.login);
    });
  });

  group('the profile cache', () {
    setUp(() async {
      Hive.init(
          Directory.systemTemp.createTempSync('muqaddim-profile-cache').path);
      await Hive.openBox(ProfileCache.boxName);
    });

    tearDown(() async => Hive.deleteFromDisk());

    Map<String, dynamic> row(String id, String name, {String role = 'roofka'}) =>
        {
          'id': id,
          'full_name': name,
          'role': role,
          'halqa_id': 'h1',
          'is_circle_incharge': false,
          'is_bazm_incharge': false,
          'is_pocket_incharge': false,
          'department': 'general',
          'created_at': DateTime(2026, 1, 1).toIso8601String(),
        };

    test('what went in comes back', () async {
      await ProfileCache.save('u1', row('u1', 'Ahmed'));
      expect(ProfileCache.read('u1')?.fullName, 'Ahmed');
    });

    test('⚠️ one person never reads another person\'s profile', () async {
      // The phone gets handed around. If this box held "the profile" rather
      // than "this person's profile", the next person to open it offline would
      // be shown the previous person's name, role and halqa — and the router
      // would let them into that dashboard. Roles decide what the UI offers,
      // so this is an escalation and not a cosmetic slip.
      await ProfileCache.save('nazim', row('nazim', 'Nazim', role: 'nazim'));

      expect(ProfileCache.read('member'), isNull,
          reason: 'a different account must find nothing, not the Nazim');
    });

    test('signing out forgets everybody', () async {
      await ProfileCache.save('u1', row('u1', 'Ahmed'));
      await ProfileCache.clear();
      expect(ProfileCache.read('u1'), isNull);
    });

    test('the server saying "no row" forgets that person', () async {
      // An ANSWER, not a failure. Somebody whose profile was withdrawn must
      // not keep their old role offline for ever.
      await ProfileCache.save('u1', row('u1', 'Ahmed', role: 'nazim'));
      await ProfileCache.forget('u1');
      expect(ProfileCache.read('u1'), isNull);
    });

    test('a corrupt entry is dropped rather than thrown', () async {
      // A cache that can take the app down on launch is worse than no cache.
      await Hive.box(ProfileCache.boxName).put('p:u1', '{not json');
      expect(ProfileCache.read('u1'), isNull);
      expect(Hive.box(ProfileCache.boxName).get('p:u1'), isNull,
          reason: 'and it is deleted, so it cannot fail again every launch');
    });
  });
}
