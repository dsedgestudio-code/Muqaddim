@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/ilaqa/ilaqa_dashboard.dart';
import 'package:muqaddim/features/ilaqa/ilaqa_halqas_screen.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/providers/halqa_provider.dart';
import '../support/preview_fonts.dart';

/// The Nazim-e-Ilaqa's one screen, in the three states it actually has.
///
/// ── ⚠️ WHY THIS EXISTS ────────────────────────────────────────────────────
///
/// Owner, 2026-09-15: *"you never showed me the Nazim-e-Ilaqa dashboard, you
/// said u made it but never showed it to me."*
///
/// It was built, routed and backed by five live RPCs, and it had never been
/// LOOKED at — because nobody can reach it. The `ilaqas` table is empty, no
/// halqa carries an `ilaqa_id`, and no account holds `role = 'nazim_ilaqa'`,
/// so `ilaqa_halqa_board()` returns nothing for everybody. A screen whose only
/// reachable state is "empty" is a screen nobody has reviewed.
///
/// These goldens are how it gets reviewed before a region exists. The data is
/// a fixture shaped exactly like `ilaqa_halqa_board()`'s rows; the widget and
/// every provider it reads are the real ones.
class _Head extends CurrentProfile {
  @override
  Future<Profile?> build() async => Profile(
        id: 'head-1',
        fullName: 'Nazim-e-Ilaqa Karachi',
        halqaId: null,
        role: 'nazim_ilaqa',
        isCircleIncharge: false,
        isBazmIncharge: false,
        isPocketIncharge: false,
        department: 'general',
        createdAt: DateTime(2026, 1, 1),
      );
}

void main() {
  setUpAll(loadPreviewFonts);

  HalqaStanding standing(
    int rank,
    String name,
    String? nazim, {
    required int circles,
    required int members,
    double? score,
  }) =>
      HalqaStanding(
        rankPosition: rank,
        halqaId: 'h$rank',
        name: name,
        nazimName: nazim,
        circles: circles,
        members: members,
        score: score,
      );

  // Shaped on the one real halqa — Paposh, 5 circles, 128 members — with the
  // rest of a plausible Karachi region around it.
  final full = <HalqaStanding>[
    standing(1, 'Paposh', 'Ahmed Raza', circles: 5, members: 128, score: 84.20),
    standing(2, 'Nazimabad', 'Bilal Hussain',
        circles: 4, members: 96, score: 78.55),
    standing(3, 'Liaquatabad', 'Usman Tariq',
        circles: 3, members: 71, score: 66.10),
    // ⚠️ THE VACANT ROW IS THE POINT OF THE SCREEN. The head is acting in that
    // seat himself, and the row has to say so rather than look unfinished.
    standing(4, 'Golimar', null, circles: 2, members: 40, score: 51.75),
    // And a halqa too new to be ranked — null score, not zero.
    standing(5, 'North Karachi', 'Hamza Sheikh', circles: 1, members: 12),
  ];

  final waiting = <Successor>[
    const Successor(
        id: 'n1', fullName: 'Saad Anwar', role: 'nazim', avatarUrl: null),
    const Successor(
        id: 'n2', fullName: 'Kashif Iqbal', role: 'nazim', avatarUrl: null),
  ];

  Future<void> pump(
    WidgetTester tester, {
    required List<HalqaStanding> board,
    required List<Successor> pool,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = const Size(1170, 2300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentProfileProvider.overrideWith(_Head.new),
        // Both are plain FutureProviders, so the override is a builder that
        // returns the value rather than a notifier.
        halqaBoardProvider.overrideWith((ref) async => board),
        unassignedNazimsProvider.overrideWith((ref) async => pool),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        home: const IlaqaHalqasScreen(),
      ),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  testWidgets('the region board — five halqas, one vacant', (tester) async {
    await pump(tester, board: full, pool: waiting, theme: buildAppTheme());
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/ilaqa_board_light.png'));
  });

  testWidgets('the region board — dark', (tester) async {
    await pump(tester, board: full, pool: waiting, theme: buildDarkTheme());
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/ilaqa_board_dark.png'));
  });

  testWidgets('the state everybody would see today — no region exists',
      (tester) async {
    // ⚠️ THIS IS THE ONLY STATE REACHABLE ON THE LIVE DATABASE. `ilaqas` is
    // empty and no halqa carries an `ilaqa_id`, so the board comes back with
    // nothing for anybody. Worth a golden of its own: if the region tier is
    // ever demonstrated before it is seeded, this is what will be on screen.
    await pump(tester, board: const [], pool: const [], theme: buildAppTheme());
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/ilaqa_board_empty.png'));
  });

  testWidgets('the region dashboard — the frame', (tester) async {
    tester.view.physicalSize = const Size(1170, 2300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentProfileProvider.overrideWith(_Head.new),
        halqaBoardProvider.overrideWith((ref) async => full),
        unassignedNazimsProvider.overrideWith((ref) async => waiting),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const IlaqaDashboard(),
      ),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/ilaqa_dashboard.png'));
  });
}
