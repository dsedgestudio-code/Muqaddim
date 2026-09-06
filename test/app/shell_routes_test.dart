import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/widgets/app_bottom_nav.dart';

/// The router is built, and every tab in every role's nav resolves.
///
/// ⚠️ NOTHING ELSE IN THE SUITE CONSTRUCTS THE ROUTER. `flutter analyze` type-
/// checks the route tree and 800-odd widget tests pump individual screens, but
/// a `StatefulShellRoute` fails at CONSTRUCTION — a branch whose route carries
/// a relative path, a duplicate location, a `parentNavigatorKey` naming a
/// navigator that is not an ancestor. All of those are assertions thrown the
/// first time the router is built, which on a device is the first frame after
/// sign-in and in this suite was nowhere at all.
void main() {
  test('the router builds', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(routerProvider), isNotNull);
  });

  test('every tab in every role nav resolves to a route', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final config = container.read(routerProvider).configuration;

    // The nav's tab list and the shell's branches are two separate lists that
    // have to stay the same length, in the same order. They are written in
    // different files by different hands; this is what ties them together.
    final missing = <String>[];
    for (final entry in _tabPathsByRole.entries) {
      final tabs = AppBottomNav.itemsFor(entry.key);
      expect(tabs.length, entry.value.length,
          reason: '${tabs.length} tabs in the nav for this role but '
              '${entry.value.length} destinations listed here — one of the two '
              'was changed without the other, and the extra tab either does '
              'nothing or lands on its neighbour.');
      for (final path in entry.value) {
        if (config.findMatch(path).routes.isEmpty) {
          missing.add(path);
        }
      }
    }
    expect(missing, isEmpty,
        reason: 'These bottom-nav destinations match no route. A tab that '
            'matches nothing is redirected to the dashboard, so it presents '
            'as a tab that does not work:\n  ${missing.join("\n  ")}');
  });
}

Profile _p({
  bool nazim = false,
  bool circle = false,
  bool bazm = false,
  bool pocket = false,
  String dept = 'general',
}) =>
    Profile(
      id: 'x',
      fullName: 'x',
      role: nazim ? 'nazim' : 'roofka',
      department: dept,
      isCircleIncharge: circle,
      isBazmIncharge: bazm,
      isPocketIncharge: pocket,
      isActive: true,
      createdAt: DateTime(2026),
    );

/// Every role's tab destinations, in nav order.
final _tabPathsByRole = <Profile, List<String>>{
  _p(nazim: true): [
    Routes.nazim,
    '${Routes.nazim}/circles',
    '${Routes.nazim}/leaderboard',
    '${Routes.nazim}/members',
    '${Routes.nazim}/more',
  ],
  _p(circle: true): [
    Routes.circle,
    '${Routes.circle}/members',
    '${Routes.circle}/programs',
    '${Routes.circle}/rudad',
    '${Routes.circle}/more',
  ],
  _p(bazm: true): [
    Routes.bazm,
    '${Routes.bazm}/pockets',
    '${Routes.bazm}/expenses',
    '${Routes.bazm}/rudad',
    '${Routes.bazm}/more',
  ],
  _p(pocket: true): [
    Routes.pocket,
    '${Routes.pocket}/members',
    '${Routes.pocket}/programs',
    '${Routes.pocket}/rudad',
    '${Routes.pocket}/more',
  ],
  _p(dept: 'finance'): [
    Routes.finance,
    '${Routes.finance}/collection',
    '${Routes.finance}/expenses',
    '${Routes.finance}/more',
  ],
  _p(dept: 'library'): [
    Routes.library,
    '${Routes.library}/books',
    '${Routes.library}/loans',
    '${Routes.library}/more',
  ],
  _p(): [
    Routes.member,
    '${Routes.member}/leaderboard',
    '${Routes.member}/wall',
    '${Routes.member}/more',
  ],
};
