import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/models/profile.dart';

/// BUILD_05's acceptance criteria, as runnable assertions.
///
/// The router is described as "the access control enforcement layer", so a
/// mistake here shows a role a screen it should never reach. RLS still refuses
/// the data, but the user lands on a page of permission errors instead of being
/// kept out — and a future route added without a guard would be a real leak.

Profile _p({
  String role = 'roofka',
  bool circleIc = false,
  bool bazmIc = false,
  bool pocketIc = false,
  String department = 'general',
  String? circleId,
  String? pocketId,
  String? halqaId = 'h1',
}) =>
    Profile(
      id: 'id-1',
      fullName: 'Test',
      // Everybody real belongs to a halqa; a Nazim without one is not
      // seated and no longer routes to /nazim. See profile.isSeatedNazim.
      halqaId: halqaId,
      role: role,
      isCircleIncharge: circleIc,
      isBazmIncharge: bazmIc,
      isPocketIncharge: pocketIc,
      department: department,
      circleId: circleId,
      pocketId: pocketId,
      createdAt: DateTime(2026, 1, 1),
    );

final _nazim = _p(role: 'nazim');
final _circleIc = _p(circleIc: true, circleId: 'c1');
final _bazmIc = _p(bazmIc: true);
final _pocketIc = _p(pocketIc: true, pocketId: 'p1');
final _finance = _p(department: 'finance');
final _library = _p(department: 'library');
final _member = _p(circleId: 'c1');
final _unplaced = _p();

void main() {
  theBoardIsOpenToEveryRole();
  theOrientationIsReachableByEveryOffice();

  group('dashboardFor — all seven roles', () {
    test('each role lands on its own root', () {
      expect(dashboardFor(_nazim), Routes.nazim);
      expect(dashboardFor(_circleIc), Routes.circle);
      expect(dashboardFor(_bazmIc), Routes.bazm);
      expect(dashboardFor(_pocketIc), Routes.pocket);
      expect(dashboardFor(_finance), Routes.finance);
      expect(dashboardFor(_library), Routes.library);
      expect(dashboardFor(_member), Routes.member);
    });

    // ⚠️ THE RANK IS NOT THE SEAT (HALQA.md stage 2).
    //
    // A Nazim who has handed his halqa over keeps `role = 'nazim'` and runs
    // nothing. In the database `is_nazim_of()` is false for him and all 71
    // sealed policies return him no rows, so routing him to `/nazim` would
    // draw the dashboard as empty lists and permission errors instead of
    // asking him the one question that places him again.
    //
    // This is the only assertion standing between that and a screen full of
    // errors, because a stale `profile.isNazim` check reads perfectly.
    // The tier above every Nazim. He holds no halqa and none of the In-Charge
    // flags, so without an explicit branch he falls all the way through to the
    // waiting screen — a region head parked in a queue for a circle.
    test('the Nazim-e-Ilaqa gets the region, not the waiting screen', () {
      final head = _p(role: 'nazim_ilaqa', halqaId: null);

      expect(head.isIlaqaHead, isTrue);
      expect(head.isNazim, isFalse, reason: 'a different office, not a Nazim');
      expect(head.isSeatedNazim, isFalse);
      expect(dashboardFor(head), Routes.ilaqa);
      expect(isRouteAllowed(head, Routes.ilaqa), isTrue);
      expect(isRouteAllowed(head, '${Routes.ilaqa}/add-nazim'), isTrue);

      // ⚠️ AND HE IS KEPT OUT OF EVERY HALQA-LEVEL ROOT. Oversight is not the
      // same as running one, the database draws the same line, and a screen
      // he could open would be a page of empty lists.
      for (final r in [
        Routes.nazim,
        Routes.circle,
        Routes.bazm,
        Routes.pocket,
        Routes.finance,
        Routes.library,
        Routes.member,
      ]) {
        expect(isRouteAllowed(head, r), isFalse, reason: 'head reached $r');
      }
    });

    test('a Nazim with no halqa is not seated and waits instead', () {
      final unassigned = _p(role: 'nazim', halqaId: null);

      expect(unassigned.isNazim, isTrue, reason: 'he keeps the rank');
      expect(unassigned.isSeatedNazim, isFalse);
      expect(unassigned.isUnassignedNazim, isTrue);
      expect(dashboardFor(unassigned), Routes.waiting);
      expect(isRouteAllowed(unassigned, Routes.nazim), isFalse);
      expect(isRouteAllowed(unassigned, '${Routes.nazim}/hand-over'), isFalse);
    });

    test('a member belonging nowhere gets the waiting screen', () {
      // ⚠️ THIS ASSERTION HAS FLIPPED TWICE. Both flips were right at the time
      // and the history is the point.
      //
      // It first asserted `Routes.waiting`, when the waiting screen was a dead
      // end: no nav, no way to join a circle, no way out, and — after a
      // rejection — it went on saying "your request will be approved" forever.
      // So it was changed to `Routes.member`, which reached the app's offline
      // half by giving up on the idea of a waiting state entirely.
      //
      // The owner's decision is that waiting deserves its own screen: a waiting
      // room, not a locked door. `WaitingDashboard` now carries the same four
      // bands as every other dashboard, states the request's REAL status
      // including rejection, and reaches the profile, the circle picker and
      // everything that works offline.
      //
      // If this fails, check the screen before changing the assertion — the
      // route is only correct while the screen is worth landing on.
      expect(dashboardFor(_unplaced), Routes.waiting);
    });

    test('the circle picker stays reachable once signed in', () {
      // Both buttons that lead here — the waiting screen's tile and
      // MembershipBanner's "Find my circle" — were dead links: `/onboarding` was
      // treated wholesale as an auth route, so a signed-in visitor was bounced
      // straight back. It needs a session to work at all (`cjr_insert_own`
      // requires auth.uid()), so it is the one onboarding path that must stay
      // open afterwards.
      expect(isRouteAllowed(_unplaced, '${Routes.onboarding}/circle'), isTrue);
    });

    test('your own profile is reachable from every role', () {
      // It lived under `/member`, so the guard refused it to everyone whose
      // dashboard is not `/member` — including the newly registered member on
      // `/waiting`, for whom setting a photo and a phone number is most of
      // what there is to do.
      for (final p in [_nazim, _circleIc, _finance, _member, _unplaced]) {
        expect(isRouteAllowed(p, Routes.profile), isTrue);
      }
    });

    test('a pocket member with no circle still gets the member dashboard', () {
      expect(dashboardFor(_p(pocketId: 'p1')), Routes.member);
    });

    test('nazim outranks every other flag', () {
      final everything = _p(
        role: 'nazim',
        circleIc: true,
        bazmIc: true,
        pocketIc: true,
        department: 'finance',
      );
      expect(dashboardFor(everything), Routes.nazim);
    });
  });

  group('isRouteAllowed — cross-role access is refused', () {
    test('Nazim cannot enter circle, bazm, pocket, finance or library', () {
      // Nazim has his OWN /nazim/finance and /nazim/library views; the
      // department roots belong to the department holders.
      for (final r in [
        Routes.circle,
        Routes.bazm,
        Routes.pocket,
        Routes.finance,
        Routes.library,
        Routes.member,
      ]) {
        expect(isRouteAllowed(_nazim, r), isFalse, reason: 'nazim reached $r');
      }
      expect(isRouteAllowed(_nazim, Routes.nazim), isTrue);
      expect(isRouteAllowed(_nazim, '/nazim/finance'), isTrue);
    });

    test('Circle IC cannot enter bazm or pocket', () {
      expect(isRouteAllowed(_circleIc, Routes.bazm), isFalse);
      expect(isRouteAllowed(_circleIc, Routes.pocket), isFalse);
      expect(isRouteAllowed(_circleIc, Routes.nazim), isFalse);
      expect(isRouteAllowed(_circleIc, Routes.circle), isTrue);
      expect(isRouteAllowed(_circleIc, '/circle/members'), isTrue);
    });

    test('Bazm IC cannot enter circle — the two tracks never meet', () {
      expect(isRouteAllowed(_bazmIc, Routes.circle), isFalse);
      expect(isRouteAllowed(_bazmIc, '/circle/requests'), isFalse);
      expect(isRouteAllowed(_bazmIc, Routes.bazm), isTrue);
    });

    test('Pocket IC is confined to pocket', () {
      expect(isRouteAllowed(_pocketIc, Routes.bazm), isFalse);
      expect(isRouteAllowed(_pocketIc, Routes.circle), isFalse);
      expect(isRouteAllowed(_pocketIc, Routes.pocket), isTrue);
    });

    test('Finance cannot enter circle, bazm, pocket or nazim', () {
      for (final r in [
        Routes.circle,
        Routes.bazm,
        Routes.pocket,
        Routes.nazim,
        Routes.library,
      ]) {
        expect(isRouteAllowed(_finance, r), isFalse, reason: 'finance reached $r');
      }
      expect(isRouteAllowed(_finance, Routes.finance), isTrue);
    });

    test('Library cannot enter finance', () {
      expect(isRouteAllowed(_library, Routes.finance), isFalse);
      expect(isRouteAllowed(_library, Routes.library), isTrue);
    });

    test('a plain member cannot enter any staff area', () {
      for (final r in [
        Routes.nazim,
        Routes.circle,
        Routes.bazm,
        Routes.pocket,
        Routes.finance,
        Routes.library,
      ]) {
        expect(isRouteAllowed(_member, r), isFalse, reason: 'member reached $r');
      }
      expect(isRouteAllowed(_member, Routes.member), isTrue);
    });
  });

  group('CLAUDE.md rule 16 — Nazim never sees join requests', () {
    test('the only join-request path lives under /circle, which Nazim cannot enter', () {
      const joinRequests = '/circle/requests';
      expect(isRouteAllowed(_nazim, joinRequests), isFalse);
      expect(isRouteAllowed(_bazmIc, joinRequests), isFalse);
      expect(isRouteAllowed(_pocketIc, joinRequests), isFalse);
      expect(isRouteAllowed(_member, joinRequests), isFalse);
      // Only the Circle In-Charge reviews them.
      expect(isRouteAllowed(_circleIc, joinRequests), isTrue);
    });
  });

  group('pocket → circle promotion — only the receiving side decides', () {
    test('the decision screen lives under /circle and nowhere else', () {
      const promotions = '/circle/promotions';
      // The Bazm In-Charge PROPOSES the move and must not be able to reach the
      // screen that completes it — they have no authority over circles.
      expect(isRouteAllowed(_bazmIc, promotions), isFalse);
      expect(isRouteAllowed(_pocketIc, promotions), isFalse);
      expect(isRouteAllowed(_nazim, promotions), isFalse);
      expect(isRouteAllowed(_member, promotions), isFalse);
      expect(isRouteAllowed(_circleIc, promotions), isTrue);
    });

    test('the Bazm side of the flow stays inside /bazm', () {
      expect(isRouteAllowed(_bazmIc, '/bazm/more'), isTrue);
      expect(isRouteAllowed(_circleIc, '/bazm/more'), isFalse);
    });
  });

  group('BUILD_09 — the Pocket In-Charge is confined to one pocket', () {
    test('every pocket screen is closed to every other role', () {
      const screens = [
        '/pocket/members',
        '/pocket/members/add',
        '/pocket/programs',
        '/pocket/attendance/prog-1',
        '/pocket/expenses',
        '/pocket/wall',
        '/pocket/rudad',
        '/pocket/more',
      ];

      for (final s in screens) {
        expect(isRouteAllowed(_pocketIc, s), isTrue, reason: 'blocked from $s');
        // The Bazm In-Charge manages every pocket but through their OWN
        // screens — /bazm/pockets/:id — never by entering this subtree.
        expect(isRouteAllowed(_bazmIc, s), isFalse, reason: 'bazm reached $s');
        expect(isRouteAllowed(_circleIc, s), isFalse,
            reason: 'circle IC reached $s');
        expect(isRouteAllowed(_nazim, s), isFalse, reason: 'nazim reached $s');
        expect(isRouteAllowed(_member, s), isFalse, reason: 'member reached $s');
        expect(isRouteAllowed(_finance, s), isFalse,
            reason: 'finance reached $s');
      }
    });

    test('the shared add-member form is reachable from both sides', () {
      // One screen, two routes. RLS is what scopes the write
      // (`om_insert_scoped`), not which path was used to open it.
      expect(isRouteAllowed(_pocketIc, '/pocket/members/add'), isTrue);
      expect(isRouteAllowed(_bazmIc, '/bazm/members/add'), isTrue);
      // But neither can enter through the other's door.
      expect(isRouteAllowed(_pocketIc, '/bazm/members/add'), isFalse);
      expect(isRouteAllowed(_bazmIc, '/pocket/members/add'), isFalse);
    });

    test('a Pocket IC still cannot reach circle join requests', () {
      // Rule 16 again, from the newly-built side.
      expect(isRouteAllowed(_pocketIc, '/circle/requests'), isFalse);
      expect(isRouteAllowed(_pocketIc, '/circle/promotions'), isFalse);
    });
  });

  group('BUILD_10 — the member dashboard is personal only', () {
    test('a member reaches their own four tabs and the profile', () {
      for (final s in [
        '/member',
        '/member/honours',
        '/member/wall',
        '/member/profile',
        '/member/more',
      ]) {
        expect(isRouteAllowed(_member, s), isTrue, reason: 'blocked from $s');
      }
    });

    test('a member cannot reach any register, roster or ledger', () {
      // BUILD_10: "member_dashboard has no access to programs list, members
      // list, or expenses". Every one of these lives under a role root the
      // guard already refuses — this pins that it stays true as routes grow.
      for (final s in [
        '/circle/members',
        '/circle/programs',
        '/pocket/members',
        '/pocket/programs',
        '/pocket/expenses',
        '/bazm/expenses',
        '/nazim/members',
        '/finance',
      ]) {
        expect(isRouteAllowed(_member, s), isFalse, reason: 'member reached $s');
      }
    });

    test('staff cannot wander into the member area either', () {
      // Not symmetry for its own sake: a Circle IC landing on /member/wall
      // would get the read-only wall and no compose button, which looks like
      // the app losing a feature rather than a routing mistake.
      for (final p in [_nazim, _circleIc, _bazmIc, _pocketIc, _finance]) {
        expect(isRouteAllowed(p, '/member'), isFalse);
        expect(isRouteAllowed(p, '/member/honours'), isFalse);
      }
    });

    test('a member still reaches the offline utilities', () {
      // Rule 14 — prayer times, Qibla and the Islamic date need no network and
      // belong to everyone, which is why /utilities is a shared prefix.
      expect(isRouteAllowed(_member, Routes.utilities), isTrue);
    });
  });

  group('Rudad — one screen, three scopes, no crossing', () {
    test('each in-charge reaches only their own Rudad tab', () {
      // The screen is shared, but which report you file follows from your role.
      // A Pocket In-Charge reaching /circle/rudad would be handed the circle
      // template for a circle they do not run.
      expect(isRouteAllowed(_circleIc, '/circle/rudad'), isTrue);
      expect(isRouteAllowed(_pocketIc, '/pocket/rudad'), isTrue);
      expect(isRouteAllowed(_bazmIc, '/bazm/rudad'), isTrue);

      expect(isRouteAllowed(_pocketIc, '/circle/rudad'), isFalse);
      expect(isRouteAllowed(_circleIc, '/pocket/rudad'), isFalse);
      expect(isRouteAllowed(_circleIc, '/bazm/rudad'), isFalse);
      expect(isRouteAllowed(_bazmIc, '/pocket/rudad'), isFalse);
    });

    test('nobody without an in-charge role files a Rudad', () {
      // "Regular members: no Rudad access at all."
      for (final r in ['/circle/rudad', '/pocket/rudad', '/bazm/rudad']) {
        expect(isRouteAllowed(_member, r), isFalse, reason: 'member reached $r');
        expect(isRouteAllowed(_finance, r), isFalse,
            reason: 'finance reached $r');
        expect(isRouteAllowed(_library, r), isFalse,
            reason: 'library reached $r');
      }
    });

    test('the Nazim files none of them either', () {
      // The Nazim READS every report but submits none — there is no Nazim
      // template, and the guard keeps them out of all three filing roots.
      for (final r in ['/circle/rudad', '/pocket/rudad', '/bazm/rudad']) {
        expect(isRouteAllowed(_nazim, r), isFalse, reason: 'nazim reached $r');
      }
    });

    test('the receiving end lives under /nazim and only the Nazim reaches it',
        () {
      // Bundled by month: /nazim/rudad lists the bundles, /nazim/rudad/YYYY/M
      // opens one. An in-charge must not read another scope's reports, which
      // is what this subtree exposes.
      for (final r in ['/nazim/rudad', '/nazim/rudad/2026/8']) {
        expect(isRouteAllowed(_nazim, r), isTrue, reason: 'nazim blocked from $r');
        expect(isRouteAllowed(_circleIc, r), isFalse);
        expect(isRouteAllowed(_pocketIc, r), isFalse);
        expect(isRouteAllowed(_bazmIc, r), isFalse);
        expect(isRouteAllowed(_member, r), isFalse);
      }
    });
  });

  group('BUILD_12 — the librarian sees a catalogue, not an organisation', () {
    test('the librarian reaches every library screen', () {
      for (final r in [
        '/library',
        '/library/books',
        '/library/books/abc-123',
        '/library/loans',
        '/library/more',
      ]) {
        expect(isRouteAllowed(_library, r), isTrue, reason: 'blocked from $r');
      }
    });

    test('and nothing else at all', () {
      // "Librarian sees NO join requests, NO programs, NO reports, NO
      // circle/pocket structure." The guard is the first line; RLS and the
      // borrower-search RPC are the ones that actually hold.
      for (final r in [
        '/circle/members',
        '/circle/requests',
        '/circle/rudad',
        '/pocket/programs',
        '/bazm/pockets',
        '/nazim/members',
        '/nazim/rudad',
        '/finance/collection',
        '/member/honours',
      ]) {
        expect(isRouteAllowed(_library, r), isFalse,
            reason: 'librarian reached $r');
      }
    });

    test('nobody else wanders into the library', () {
      for (final p in [_nazim, _circleIc, _bazmIc, _pocketIc, _finance, _member]) {
        expect(isRouteAllowed(p, '/library/books'), isFalse);
        expect(isRouteAllowed(p, '/library/loans'), isFalse);
      }
    });

    test('the librarian still gets the offline utilities', () {
      expect(isRouteAllowed(_library, Routes.utilities), isTrue);
    });
  });

  group('shared routes', () {
    test('utilities and waiting are open to every role', () {
      for (final p in [
        _nazim,
        _circleIc,
        _bazmIc,
        _pocketIc,
        _finance,
        _library,
        _member,
        _unplaced,
      ]) {
        expect(isRouteAllowed(p, Routes.utilities), isTrue);
        expect(isRouteAllowed(p, '/utilities/qibla'), isTrue);
        expect(isRouteAllowed(p, Routes.waiting), isTrue);
      }
    });
  });
}

/// ⚠️ THE BOARD BELONGS TO EVERYONE, AND THAT HAS TO BE ENFORCED SOMEWHERE.
///
/// Owner, after reviewing every role's screens: the leaderboard "should be
/// accessible by all". It is a SHARED route rather than a member one for
/// exactly that reason, and `isRouteAllowed` is the only thing standing
/// between that intention and a role being bounced to its dashboard.
///
/// The tile in `SharedMoreTiles` is what makes it findable; this is what makes
/// it reachable. Both are needed — a tile pointing at a route the guard
/// refuses is a trapdoor, which is precisely what `/member/honours` was before
/// it became shared.
void theBoardIsOpenToEveryRole() {
  group('the leaderboard is open to every role', () {
    final everyone = <String, Profile>{
      'the Nazim': _p(role: 'nazim'),
      'a Circle In-Charge': _p(circleIc: true, circleId: 'c1'),
      'a Bazm In-Charge': _p(bazmIc: true),
      'a Pocket In-Charge': _p(pocketIc: true, pocketId: 'p1'),
      'Finance': _p(department: 'finance'),
      'Library': _p(department: 'library'),
      'a plain member': _p(role: 'member', circleId: 'c1'),
    };

    for (final who in everyone.entries) {
      test('${who.key} may open it', () {
        expect(isRouteAllowed(who.value, Routes.leaderboard), isTrue,
            reason: '${who.key} is refused ${Routes.leaderboard} and would be '
                'redirected to their dashboard. The More tile pointing at it '
                'would be a button that goes to the wrong screen.');
      });
    }

    // The two roles that own it as a TAB reach it by their own path as well.
    test('the Nazim reaches their tab copy', () {
      expect(isRouteAllowed(_p(role: 'nazim'), '${Routes.nazim}/leaderboard'),
          isTrue);
    });
    test('a member reaches their tab copy', () {
      expect(
          isRouteAllowed(
              _p(role: 'member', circleId: 'c1'), '${Routes.member}/leaderboard'),
          isTrue);
    });
  });
}

/// ⚠️ THE DEFECT THIS EXISTS FOR HAS ALREADY SHIPPED TWICE. `isRouteAllowed`
/// admits a profile to its own `dashboardFor` root and to `_sharedPrefixes`,
/// and nothing else — so a top-level route absent from both is refused to
/// EVERYONE and the redirect quietly sends them home. Both Report a problem and
/// the Year in Review shipped that way: registered, reachable in the code, and
/// dead for every role in the app.
///
/// The orientation is worse than either if it goes that way, because it is
/// shown exactly once. A reader who is bounced does not get a second chance to
/// notice.

void theOrientationIsReachableByEveryOffice() {
  group('the new-office orientation is reachable', () {
    // Six of the seven offices are not the Nazim, so a guard that admitted
    // only dashboard roots would refuse this to almost everybody it is for.
    final offices = {
      'Nazim': _nazim,
      'Circle In-Charge': _circleIc,
      'Bazm In-Charge': _bazmIc,
      'Pocket In-Charge': _pocketIc,
      'Finance Rufqa': _finance,
      'Library Rufqa': _library,
    };

    for (final entry in offices.entries) {
      test('${entry.key} can open it', () {
        expect(isRouteAllowed(entry.value, Routes.officeOrientation), isTrue,
            reason: '${entry.key} is bounced off their own orientation');
      });
    }

    // A plain member holds no office, so `my_office_overview()` returns null
    // and the trigger never fires — but the route is shared rather than
    // role-gated, and that is deliberate: the guard is not where this
    // decision belongs. The RPC reads `auth.uid()` and can show nobody else's
    // seat, so a member who reached the path sees the "nothing to show"
    // message rather than another person's figures.
    test('a member is not refused the path, and is shown nothing by it', () {
      expect(isRouteAllowed(_member, Routes.officeOrientation), isTrue);
    });
  });
}
