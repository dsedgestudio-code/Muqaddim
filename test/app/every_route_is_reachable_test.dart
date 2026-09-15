import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/models/profile.dart';

/// Every top-level route must be reachable by somebody.
///
/// ── ⚠️ THE SAME BUG, THREE TIMES ─────────────────────────────────────────
///
/// `isRouteAllowed` admits a profile to its own `dashboardFor` root and to
/// `_sharedPrefixes`, and to nothing else. A top-level route absent from both
/// is refused to EVERY role — and the refusal is a redirect, not an error, so
/// the button draws, accepts the tap, and returns the user to their dashboard.
/// It looks exactly like a screen that loads and immediately goes home.
///
///   · `reportProblem` — a tile on all seven More screens. Dead for everyone.
///   · `yearInReview` — reachable only by tapping its notification. Dead.
///   · `notifications` — a cockpit tile on every dashboard. Dead, and reported
///     from a real device within minutes of the build being installed.
///
/// `notification_route_test` caught the first two, because it walks the
/// destinations a NOTIFICATION can produce. It could not catch the third: that
/// route is reached from a tile, and nothing had taught it about tiles.
///
/// So this asks the blunter question instead — for each route the app declares,
/// is there ANY role that may enter it? A route no profile can reach is either
/// a dead button or a route that should have been deleted, and both are worth
/// failing over.
void main() {
  // One profile per office. `isRouteAllowed` reads only the fields that decide
  // a role, so these are as real as the guard can tell.
  Profile who({
    String role = 'member',
    bool circle = false,
    bool bazm = false,
    bool pocket = false,
    String department = 'general',
    String? halqaId = 'h1',
    String? ilaqaId,
    String? circleId,
  }) =>
      Profile(
        id: 'p',
        fullName: 'Test',
        halqaId: halqaId,
        ilaqaId: ilaqaId,
        circleId: circleId,
        role: role,
        isCircleIncharge: circle,
        isBazmIncharge: bazm,
        isPocketIncharge: pocket,
        department: department,
        createdAt: DateTime(2026, 1, 1),
      );

  final everybody = <String, Profile>{
    'nazim': who(role: 'nazim'),
    'ilaqa head': who(role: 'nazim_ilaqa', halqaId: null, ilaqaId: 'i1'),
    'circle in-charge': who(role: 'roofka', circle: true),
    'bazm in-charge': who(role: 'roofka', bazm: true),
    'pocket in-charge': who(role: 'roofka', pocket: true),
    'finance': who(role: 'roofka', department: 'finance'),
    'library': who(role: 'roofka', department: 'library'),
    // ⚠️ WITH A CIRCLE. A member who has none routes to /waiting, correctly —
    // so a circle-less fixture makes /member look unreachable and the app look
    // broken when it is the fixture that is wrong.
    'member': who(circleId: 'c1'),
    'guest': who(role: 'guest', halqaId: null),
  };

  // ⚠️ READ OUT OF THE SOURCE, NOT LISTED HERE. A hand-kept list of routes is
  // the same trap one level up: somebody adds a route, forgets the list, and
  // the test that was meant to catch it never looks at it. Parsing
  // `router.dart` means a new route is covered the moment it is declared.
  final declared = RegExp(r"static const \w+ = '(/[a-z\-]*)'")
      .allMatches(File('lib/app/router.dart').readAsStringSync())
      .map((m) => m.group(1)!)
      .toSet()
      .toList()
    ..sort();

  test('the route table was found at all', () {
    expect(declared.length, greaterThan(12),
        reason: 'Only ${declared.length} routes were parsed out of '
            'router.dart. The declaration style has probably changed and this '
            'test is now checking almost nothing — which is worse than not '
            'having it.');
  });

  test('every top-level route can be entered by at least one role', () {
    final unreachable = <String>[];

    for (final route in declared) {
      // The pre-sign-in routes are guarded in the other direction — they are
      // refused to somebody who IS signed in, which is correct.
      if (const [Routes.splash, Routes.login, Routes.onboarding]
          .contains(route)) {
        continue;
      }

      final canReach =
          everybody.values.any((p) => isRouteAllowed(p, route));
      if (!canReach) unreachable.add(route);
    }

    expect(unreachable, isEmpty,
        reason: 'These routes are refused to EVERY role, so whatever opens '
            'them is a dead button. The redirect sends the user back to their '
            'dashboard, which looks like a screen that loads and immediately '
            'goes home.\n\n'
            'Either add the route to `_sharedPrefixes` in router.dart, or put '
            'it under a role root, or delete it.\n\n'
            '${unreachable.join('\n')}');
  });
}
