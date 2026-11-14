import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/core/notification_route.dart';
import 'package:muqaddim/models/profile.dart';

/// Where a tapped notification takes each role.
///
/// ⚠️ BEFORE THIS EXISTED, TAPPING ANY NOTIFICATION DID NOTHING AT ALL.
/// `push_service.dart` had no `onMessageOpenedApp` and no `getInitialMessage`,
/// so every push opened the app on whatever screen it was last on — including
/// the year-in-review, a feature designed entirely around being tapped.
///
/// The routing is a pure function precisely so it can be checked here: the
/// interesting cases are the ones that are painful to reach by hand — a
/// Library Rufqa tapping a Rudad reminder, a member tapping a problem report —
/// and each of them is a role/route pair that `isRouteAllowed` would refuse.
void main() {
  group('notificationRoute', () {
    test('a Rudad reminder goes to the filer’s own Rudad, per role', () {
      expect(_route('rudad_reminder', _nazim), '${Routes.nazim}/rudad');
      expect(_route('rudad_reminder', _circleIc), '${Routes.circle}/rudad');
      expect(_route('rudad_reminder', _bazmIc), '${Routes.bazm}/rudad');
      expect(_route('rudad_reminder', _pocketIc), '${Routes.pocket}/rudad');
    });

    test('a role that files no Rudad is sent nowhere, not somewhere wrong', () {
      // Finance and Library have no Rudad. Sending them to another role's
      // subtree would be refused by `isRouteAllowed` and bounce them to their
      // dashboard — a notification that reads as broken.
      expect(_route('rudad_reminder', _finance), isNull);
      expect(_route('rudad_reminder', _library), isNull);
      expect(_route('rudad_reminder', _member), isNull);
    });

    test('a wall post goes to the wall that role actually has', () {
      expect(_route('wall_post', _nazim), '${Routes.nazim}/wall');
      expect(_route('wall_post', _circleIc), '${Routes.circle}/wall');
      expect(_route('wall_post', _pocketIc), '${Routes.pocket}/wall');
      expect(_route('wall_post', _member), '${Routes.member}/wall');
    });

    test('a problem report is the Nazim’s alone', () {
      expect(_route('problem_report', _nazim), '${Routes.nazim}/problem-reports');
      expect(_route('problem_report', _circleIc), isNull);
      expect(_route('problem_report', _member), isNull);
    });

    test('the year in review carries its year', () {
      expect(
        notificationRoute(
            {'type': 'year_in_review', 'year': '2026'}, _member),
        '${Routes.yearInReview}?year=2026',
      );
      // ⚠️ FCM STRINGIFIES EVERY VALUE in a data payload, so the year arrives
      // as text even though the column is an int. Passing an int here would
      // pass this test and fail on a device.
      expect(
        notificationRoute({'type': 'year_in_review', 'year': 2026}, _member),
        '${Routes.yearInReview}?year=2026',
      );
      expect(_route('year_in_review', _member), Routes.yearInReview);
    });

    test('a nudge lands on the dashboard, where its banner is', () {
      // The nudge has no screen — it is a banner over whatever you are looking
      // at. Navigating anywhere else would go PAST the thing being announced.
      expect(_route('nudge', _finance), Routes.finance);
      expect(_route('nudge', _member), Routes.member);
    });

    test('new routing types navigate to expected destinations per role', () {
      expect(_route('wall_rsvp', _nazim), '${Routes.nazim}/wall');
      expect(_route('rudad_submitted', _circleIc), '${Routes.circle}/rudad');
      expect(_route('circle_approved', _circleIc), Routes.circle);
      expect(_route('circle_approved', _member), Routes.member);
      expect(_route('member_transfer', _nazim), '${Routes.nazim}/members');
      expect(_route('member_transfer', _circleIc), '${Routes.circle}/members');
      expect(_route('member_transfer', _member), isNull);
      expect(_route('budget_extension', _nazim), '${Routes.nazim}/budgets');
      expect(_route('budget_extension', _finance), '${Routes.finance}/budgets');
      expect(_route('budget_extension', _member), isNull);
    });

    test('an unknown or absent type navigates nowhere', () {
      expect(_route('something_added_next_year', _nazim), isNull);
      expect(notificationRoute(const {}, _nazim), isNull);
      expect(notificationRoute(const {'type': ''}, _nazim), isNull);
    });
  });

  /// ⚠️ THE HALF THAT MATTERS: every destination must be a route this role is
  /// actually allowed into. A plausible-looking path that `isRouteAllowed`
  /// refuses is bugv2 FEAT-B-01 all over again — the redirect sends them to
  /// their dashboard and the notification looks broken.
  test('every route this can produce is one the router will admit', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final config = container.read(routerProvider).configuration;

    const types = [
      'rudad_reminder',
      'rudad_submitted',
      'wall_post',
      'wall_rsvp',
      'problem_report',
      'year_in_review',
      'nudge',
      'nudge_reply',
      'circle_approved',
      'member_transfer',
      'budget_extension',
    ];
    final everyone = {
      'Nazim': _nazim,
      'Circle In-Charge': _circleIc,
      'Bazm In-Charge': _bazmIc,
      'Pocket In-Charge': _pocketIc,
      'Finance': _finance,
      'Library': _library,
      'member': _member,
    };

    final problems = <String>[];
    var produced = 0;
    for (final who in everyone.entries) {
      for (final type in types) {
        final target = _route(type, who.value);
        if (target == null) continue;
        produced++;
        final path = target.split('?').first;
        if (config.findMatch(path).routes.isEmpty) {
          problems.add('${who.key} · $type → $path matches no route');
        } else if (!isRouteAllowed(who.value, path)) {
          problems.add('${who.key} · $type → $path is refused by the guard');
        }
      }
    }

    expect(produced, greaterThan(0),
        reason: 'no routes were produced at all, so this checked nothing.');
    expect(problems, isEmpty, reason: problems.join('\n  '));
  });
}

String? _route(String type, Profile p) => notificationRoute({'type': type}, p);

Profile _p({
  String role = 'roofka',
  bool circleIc = false,
  bool bazmIc = false,
  bool pocketIc = false,
  String department = 'general',
  String? circleId,
}) =>
    Profile(
      id: 'id-1',
      fullName: 'Test',
      // Everybody real belongs to a halqa; a Nazim without one is not
      // seated and no longer routes to /nazim. See profile.isSeatedNazim.
      halqaId: 'h1',
      role: role,
      isCircleIncharge: circleIc,
      isBazmIncharge: bazmIc,
      isPocketIncharge: pocketIc,
      department: department,
      circleId: circleId,
      isActive: true,
      createdAt: DateTime(2026),
    );

final _nazim = _p(role: 'nazim');
final _circleIc = _p(circleIc: true, circleId: 'c1');
final _bazmIc = _p(bazmIc: true);
final _pocketIc = _p(pocketIc: true);
final _finance = _p(department: 'finance');
final _library = _p(department: 'library');
final _member = _p(role: 'member', circleId: 'c1');
