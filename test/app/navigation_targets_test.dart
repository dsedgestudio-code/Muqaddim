import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/models/profile.dart';

/// Every path the app navigates to must be a path the router registers.
///
/// ⚠️ THIS IS THE TEST THAT WOULD HAVE CAUGHT BUILD_18 ITEMS 11 AND 12.
///
/// Honours is registered as `path: 'honours'` NESTED under `Routes.member`, so
/// its real path is `/member/honours`. Two call sites navigated to a bare
/// `/honours` — the bottom-nav Honours tab, and More → Badges.
///
/// Nothing catches that. `context.go` takes a `String`, so the analyzer is
/// happy; the route simply does not match, GoRouter's redirect sends the user
/// to `dashboardFor(profile)`, and the button silently lands on the home
/// screen. It looks like a working button that goes to the wrong place, which
/// is the hardest kind of bug to notice and the easiest to prevent.
///
/// So this reads both sides out of the source and compares them. No router
/// instance and no widget pumping: both facts are plain text in the repository.
void main() {
  linksMustBeReachableByTheirOwnRole();
  circleOnlyAffordancesStayGatedOnTheMemberDashboard();

  test('every literal navigation target resolves to a registered route', () {
    final registered = _registeredPaths();
    final targets = _navigationTargets();

    expect(registered, isNotEmpty,
        reason: 'no routes parsed — has router.dart been restructured?');
    expect(targets, isNotEmpty,
        reason: 'no navigation calls found — has context.go been replaced?');

    final unmatched = targets.where((t) => !_matches(t, registered)).toList();

    expect(unmatched, isEmpty,
        reason: 'These paths are navigated to but match no registered route. '
            'GoRouter does not throw for this — the redirect quietly sends the '
            'user to their dashboard instead, so it presents as a button that '
            'goes to the wrong screen:\n  ${unmatched.join("\n  ")}');
  });

  /// ⚠️ THE BOTTOM NAV MUST USE `go`, AND DRILL-DOWNS MUST USE `push`.
  ///
  /// BUILD_18 item 14 — "many screens have no back option" — was one decision:
  /// the app used `context.go` for all 188 navigations and `push` for none.
  /// `go` REPLACES the navigation stack, so `Navigator.canPop()` is false and
  /// no `AppBar` can draw a back button. Every drill-down was a one-way trip.
  ///
  /// The split is now deliberate, and this is what holds it:
  ///   * a `*Tab(BuildContext, int)` switcher changes which ROOT you are on,
  ///     so it must replace the stack — `push` there would pile dashboards on
  ///     top of each other and make Back walk backwards through tabs;
  ///   * everything reached FROM a list, card or tile goes deeper, so it must
  ///     push, or the back button has nothing to return to.
  test('bottom-nav tab switchers replace the stack, never push onto it', () {
    final offenders = <String>[];

    for (final f in _dartFiles()) {
      final lines = f.readAsStringSync().split('\n');
      var inTab = false;
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'^void [a-zA-Z]*Tab\(BuildContext').hasMatch(lines[i])) {
          inTab = true;
        } else if (inTab && lines[i].startsWith('}')) {
          inTab = false;
        }
        if (inTab && lines[i].contains('context.push(')) {
          offenders.add('${f.path}:${i + 1}');
        }
      }
    }

    expect(offenders, isEmpty,
        reason: 'A bottom-nav tab switcher used push(). Switching tabs must '
            'REPLACE the stack — pushing piles one dashboard on another and '
            'turns Back into a walk through every tab you visited:\n'
            '  ${offenders.join("\n  ")}');
  });

  test('drill-downs still use push, so back buttons exist at all', () {
    // A floor, not an exact count — it guards against somebody reverting the
    // item 14 change wholesale, without breaking every time a screen is added.
    var pushes = 0;
    for (final f in _dartFiles()) {
      pushes += 'context.push('.allMatches(f.readAsStringSync()).length;
    }
    expect(pushes, greaterThan(50),
        reason: 'context.push has nearly vanished from the app. `go` replaces '
            'the navigation stack, so a codebase with no pushes has no back '
            'button on any drill-down — which is exactly what item 14 was.');
  });
}

Iterable<File> _dartFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));

/// Full paths the router registers, flattened from its nesting.
///
/// `router.dart` nests `GoRoute(path: 'honours')` inside
/// `GoRoute(path: Routes.member)`, so the registered path is the concatenation.
/// Rather than re-implement GoRouter's tree walk, this collects every leading
/// `Routes.x` constant and every nested segment, and builds the cross product
/// of prefix + segment. That over-generates — it will accept `/member/audit` —
/// which is the right direction for a guard: it catches a path that exists
/// NOWHERE, and never fails on a path that exists somewhere.
Set<String> _registeredPaths() {
  final src = File('lib/app/router.dart').readAsStringSync();

  final roots = <String>{};
  for (final m in RegExp(r"static const \w+ = '(/[a-z-]*)'").allMatches(src)) {
    roots.add(m.group(1)!);
  }

  final segments = <String>{};
  for (final m in RegExp(r"path: '([a-z][a-z0-9\-/:]*)'").allMatches(src)) {
    segments.add(m.group(1)!);
  }

  // ⚠️ A BRANCH ROUTE'S PATH IS INTERPOLATED, NOT A BARE SEGMENT.
  //
  // `StatefulShellBranch` routes are top-level within their branch, so they
  // carry an ABSOLUTE path and are written `path: '${Routes.library}/books'`.
  // The bare-segment regex above cannot see them, and without this every tab
  // in the app reads as an unregistered destination — which would fail this
  // test for twenty-odd paths that are perfectly correct.
  for (final m
      in RegExp(r"path: '\$\{Routes\.\w+\}/([a-z0-9\-/:]+)'").allMatches(src)) {
    segments.add(m.group(1)!);
  }

  // TWO levels of nesting, not one. `/finance/collection/muawineen` and
  // `/nazim/finance/statements` are both root + segment + segment, and a
  // one-level cross product reports them as unregistered — which is a false
  // alarm about four paths that are perfectly correct. Two levels covers every
  // route this router declares.
  return {
    ...roots,
    for (final r in roots) ...[
      for (final a in segments) ...[
        '$r/$a',
        for (final b in segments) '$r/$a/$b',
      ],
    ],
  };
}

/// Literal paths passed to `context.go` / `push` / `replace`.
///
/// Interpolated targets like `'${Routes.member}/honours'` are resolved by
/// substituting the constant's value, which is what makes the comparison
/// meaningful — those are the overwhelming majority and they are the correct
/// form. Anything with a runtime `$id` in it is skipped: its shape is a
/// `:param` route and this test cannot know the value.
Set<String> _navigationTargets() {
  final consts = <String, String>{};
  final routerSrc = File('lib/app/router.dart').readAsStringSync();
  for (final m
      in RegExp(r"static const (\w+) = '(/[a-z-]*)'").allMatches(routerSrc)) {
    consts[m.group(1)!] = m.group(2)!;
  }

  final out = <String>{};
  final call = RegExp(r"context\.(?:go|push|replace)\(\s*'([^']*)'");

  for (final f in Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))) {
    for (final m in call.allMatches(f.readAsStringSync())) {
      var path = m.group(1)!;

      // Resolve `${Routes.x}` prefixes. A constant this test cannot resolve
      // means the router was restructured, and guessing past it would let a
      // broken path through — so the target is dropped rather than half-built.
      var resolved = true;
      path = path.replaceAllMapped(RegExp(r'\$\{Routes\.(\w+)\}'), (mm) {
        final value = consts[mm.group(1)!];
        if (value == null) resolved = false;
        return value ?? '';
      });
      if (!resolved) continue;

      // Anything still holding an interpolation is a runtime id — its shape is
      // a `:param` route and this test cannot know the value.
      if (path.contains(r'$')) continue;

      // Query strings are not part of the route.
      out.add(path.split('?').first);
    }
  }
  return out;
}

/// A target matches when it equals a registered path, or when it is that path
/// with a concrete id where the route declares a `:param`.
bool _matches(String target, Set<String> registered) {
  if (registered.contains(target)) return true;

  final targetParts = target.split('/');
  for (final r in registered) {
    final rParts = r.split('/');
    if (rParts.length != targetParts.length) continue;
    var ok = true;
    for (var i = 0; i < rParts.length; i++) {
      if (rParts[i].startsWith(':')) continue;
      if (rParts[i] != targetParts[i]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

/// ⚠️ A LINK MUST NOT LEAD SOMEWHERE ITS OWN ROLE IS BOUNCED FROM.
///
/// `every literal navigation target resolves to a registered route` proves the
/// path EXISTS. It says nothing about whether the person looking at the button
/// may go there — and `isRouteAllowed` will silently redirect them to their
/// dashboard, which reads as "the app ate my tap".
///
/// This is not hypothetical. It has shipped three times:
///   * `aanat_tab`'s "Manage Muawineen" pointed at `/finance/...`, which the
///     guard refuses to the Nazim who was also being shown the button;
///   * the Nazim's flagged-expenses rows needed their own `/nazim/finance/
///     expenses/:id` because `/finance/...` is a department root;
///   * the catalogue's book rows are tappable only for the Library Rufqa for
///     the same reason.
///
/// A screen's folder is taken as its role. Shared folders are skipped: those
/// widgets render for several roles and gate their own links at the call site.
void linksMustBeReachableByTheirOwnRole() {
  test('no screen links somewhere its own role would be bounced from', () {
    Profile role({
      String r = 'roofka',
      bool circleIc = false,
      bool bazmIc = false,
      bool pocketIc = false,
      String dept = 'general',
    }) =>
        Profile(
          id: 'id-1',
          fullName: 'Test',
          role: r,
          isCircleIncharge: circleIc,
          isBazmIncharge: bazmIc,
          isPocketIncharge: pocketIc,
          department: dept,
          circleId: 'c1',
          pocketId: 'p1',
          createdAt: DateTime(2026, 1, 1),
        );

    final owners = <String, Profile>{
      'lib/features/nazim/': role(r: 'nazim'),
      'lib/features/circle/': role(circleIc: true),
      'lib/features/bazm/': role(bazmIc: true),
      'lib/features/pocket/': role(pocketIc: true),
      'lib/features/finance/': role(dept: 'finance'),
      'lib/features/library/': role(dept: 'library'),
      'lib/features/member/': role(r: 'member'),
    };

    final consts = <String, String>{};
    final routerSrc = File('lib/app/router.dart').readAsStringSync();
    for (final m
        in RegExp(r"static const (\w+) = '(/[a-z-]*)'").allMatches(routerSrc)) {
      consts[m.group(1)!] = m.group(2)!;
    }

    final call = RegExp(r"context\.(?:go|push|replace)\(\s*'([^']*)'");
    final offenders = <String>[];

    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))) {
      final relative = f.path.replaceAll(r'\', '/');
      final owner = owners.entries
          .where((e) => relative.contains(e.key))
          .map((e) => e.value)
          .firstOrNull;
      if (owner == null) continue;

      // Normalised: `core.autocrlf=true` gives CRLF on Windows.
      final src = f.readAsStringSync().replaceAll('\r\n', '\n');

      for (final m in call.allMatches(src)) {
        var path = m.group(1)!;
        var resolved = true;
        path = path.replaceAllMapped(RegExp(r'\$\{Routes\.(\w+)\}'), (mm) {
          final value = consts[mm.group(1)!];
          if (value == null) resolved = false;
          return value ?? '';
        });
        if (!resolved || path.contains(r'$')) continue;

        final target = path.split('?').first;
        if (!isRouteAllowed(owner, target)) {
          offenders.add('$relative → $target (as ${owner.role}'
              '${owner.department == 'general' ? '' : '/${owner.department}'})');
        }
      }
    }

    expect(offenders, isEmpty,
        reason: 'these links are shown to a role the router then bounces back '
            'to its dashboard — the tap looks like it did nothing. Either give '
            'that role its own copy of the route, or do not show the link.\n'
            '  ${offenders.join('\n  ')}');
  });
}

/// ⚠️ A DIFFERENT SHAPE OF DEAD AFFORDANCE: the route is real and the role may
/// open it, but the SCREEN behind it can never hold anything for this member.
///
/// `dashboardFor` sends a member with no circle AND no pocket to `/waiting`,
/// but one who belongs to a pocket only — no circle — is "placed" and lands
/// on `MemberDashboard` with `circleId == null`. For that member the gathering
/// streak footer and the Circle wall tile are permanently, structurally empty:
/// `myCircleWall` (member_provider.dart) returns `const []` whenever
/// `circleId == null`, and the streak can only be built from circle
/// programmes. Both must stay conditioned on having a circle, the same way
/// `MembershipBanner` above them disappears once one exists.
///
/// This cannot be a route-reachability check like the ones above — the route
/// IS reachable and the role IS allowed it. So it reads the dashboard's own
/// source, the same technique `_registeredPaths`/`_navigationTargets` already
/// use, and fails if a future edit drops the guard.
void circleOnlyAffordancesStayGatedOnTheMemberDashboard() {
  test('circle wall tile and gathering streak stay hidden with no circle',
      () {
    final src = File('lib/features/member/member_dashboard.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');

    expect(src, contains('profile.circleId != null'),
        reason: 'no `circleId != null` check found on the member dashboard — '
            'has the pocket-only-member guard been removed?');

    expect(
      RegExp(r"if\s*\(hasCircle\)\s*\n\s*CockpitCardData\(\s*\n\s*label:\s*'Circle wall'")
          .hasMatch(src),
      isTrue,
      reason: 'the Circle wall cockpit tile must stay wrapped in '
          '`if (hasCircle)` — without a circle, `myCircleWall` always returns '
          'an empty list, so the tile opens to a wall that can never hold '
          'anything for this member.',
    );

    expect(
      RegExp(r'footer:\s*hasCircle\s*\?').hasMatch(src),
      isTrue,
      reason: 'the gathering-streak footer on PrayerCheckCard must stay '
          'conditioned on `hasCircle` — that streak can only be built by '
          'attending circle programmes, so it is permanently zero without '
          'one.',
    );
  });
}
