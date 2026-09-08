// Does the ceremony actually FIRE?
//
// ── WHY THIS FILE EXISTS SEPARATELY ───────────────────────────────────────
// `leaderboard_reveal_test.dart` mounts `LeaderboardRevealOverlay` directly
// and proves the ceremony works. Nothing proved it was ever REACHED. The
// overlay was built, `LeaderboardScreen._maybeReveal` was built, and no test
// in the suite touched the seam between them — which is this project's most
// common defect, written down in PRODUCT.md as "built at both ends and
// connected at neither".
//
// Everything here is about the call site: the gate's answer, the shape of the
// podium handed over, and the conditions under which the ceremony must NOT
// appear. A change that leaves the overlay perfect and quietly stops calling
// it fails here.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/leaderboard_reveal.dart';
import 'package:muqaddim/features/shared/leaderboard_screen.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/auth_provider.dart';
import 'package:muqaddim/providers/leaderboard_provider.dart';

import '../support/preview_fonts.dart';

/// Period 24 of 2026. The gate is keyed on `(year, periodIndex)`.
final _inPeriod24 = DateTime.utc(2026, 9, 5);

/// Ten days on is period 25 — see the gate's own doc comment.
final _inPeriod25 = _inPeriod24.add(const Duration(days: 10));

LeaderboardStanding _standing(int rank, String name, {bool ranked = true}) =>
    LeaderboardStanding(
      rankPosition: ranked ? rank : null,
      prevRankPosition: null,
      entityId: 'circle-$rank',
      displayName: name,
      avatarUrl: null,
      streak: 0,
      consistency: 1,
      isRanked: ranked,
      isMine: false,
    );

final _board = [
  _standing(1, 'CIRCLE JAMA'),
  _standing(2, 'CIRCLE NOOR'),
  _standing(3, 'CIRCLE HIRA'),
  // A fourth, unranked, so the "take three ranked" rule has something to get
  // wrong. A build that handed the whole board over would crown four.
  _standing(4, 'CIRCLE BAAB', ranked: false),
];

final _member = Profile(
  id: 'id-1',
  fullName: 'Test',
  halqaId: 'h1',
  role: 'member',
  isCircleIncharge: false,
  isBazmIncharge: false,
  isPocketIncharge: false,
  department: 'none',
  circleId: 'c1',
  createdAt: DateTime(2026, 1, 1),
);

class _Signed extends CurrentProfile {
  @override
  Future<Profile?> build() async => _member;
}

Future<void> _open(
  WidgetTester tester, {
  required List<LeaderboardStanding> board,
  required DateTime now,
}) async {
  tester.view.physicalSize = const Size(1170, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  // ⚠️ TEAR THE OLD TREE DOWN FIRST, or "open it a second time" is a lie.
  // `pumpWidget` REUSES the element tree when the widget types match, so a
  // second call kept the same Navigator — with the first ceremony's route
  // still on it — and the same `_LeaderboardScreenState`, carrying its
  // in-session `_revealHandled` flag. Both tests that open twice passed or
  // failed for reasons that had nothing to do with the gate.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();

  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentProfileProvider.overrideWith(_Signed.new),
      circleBoardProvider.overrideWith((ref) async => board),
      // ⚠️ THE OTHER TWO BOARDS TOO. The screen watches all three — the reveal
      // reads CIRCLES whatever tab is open, but the MEMBERS tab is the default
      // and its provider would otherwise go to the network and throw, taking
      // the frame with it before the ceremony was ever scheduled.
      pocketBoardProvider.overrideWith((ref) async => const []),
      memberBoardProvider(scope: BoardScope.halqa)
          .overrideWith((ref) async => const []),
      memberBoardProvider(scope: BoardScope.circle)
          .overrideWith((ref) async => const []),
    ],
    child: MaterialApp(
      theme: buildAppTheme(),
      debugShowCheckedModeBanner: false,
      // ⚠️ A REAL NAVIGATOR, BECAUSE THE CEREMONY IS A PUSHED ROUTE. Mounting
      // the screen bare would make this test pass on a build whose push
      // silently threw.
      home: LeaderboardScreen(now: now),
    ),
  ));

  // ⚠️ NOT `pumpAndSettle`. The ceremony is a ten-second animation, so
  // settling runs the whole thing and times out. These are enough frames for
  // the profile future, then the board future, then the post-frame push, then
  // the route's own 320ms fade.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadPreviewFonts);

  setUp(() => LeaderboardRevealGate.debugStore = {});
  tearDown(() => LeaderboardRevealGate.debugStore = null);

  testWidgets('opening the board in a new period runs the ceremony',
      (tester) async {
    // A device that already saw period 24 — the state everyone is in by the
    // time a period rolls over.
    LeaderboardRevealGate.claim(_inPeriod24);

    await _open(tester, board: _board, now: _inPeriod25);

    expect(find.byType(LeaderboardRevealOverlay), findsOneWidget);
  });

  testWidgets('it crowns the top three, and only the ranked ones',
      (tester) async {
    LeaderboardRevealGate.claim(_inPeriod24);
    await _open(tester, board: _board, now: _inPeriod25);

    final overlay = tester.widget<LeaderboardRevealOverlay>(
        find.byType(LeaderboardRevealOverlay));

    // ⚠️ THE PODIUM ITSELF, NOT WHAT IS PAINTED. The ceremony takes three and
    // ignores the rest, so a call site that handed over the whole board would
    // still LOOK right — the extra circles simply would not be drawn — and
    // the bug would only appear the day a fourth circle mattered.
    expect(overlay.podium.map((s) => s.displayName),
        ['CIRCLE JAMA', 'CIRCLE NOOR', 'CIRCLE HIRA']);
    expect(overlay.board, 'circle');
  });

  testWidgets('a second open in the same period does not run it again',
      (tester) async {
    LeaderboardRevealGate.claim(_inPeriod24);
    await _open(tester, board: _board, now: _inPeriod25);
    expect(find.byType(LeaderboardRevealOverlay), findsOneWidget);

    // The gate has been claimed for period 25 by the run above.
    await _open(tester, board: _board, now: _inPeriod25);
    expect(find.byType(LeaderboardRevealOverlay), findsNothing);
  });

  testWidgets('a fresh install is not celebrated', (tester) async {
    // No prior claim: somebody who just installed has no standing to compare
    // against, and a ceremony would read as a splash screen.
    await _open(tester, board: _board, now: _inPeriod25);
    expect(find.byType(LeaderboardRevealOverlay), findsNothing);
  });

  testWidgets('a board with nobody ranked does not burn the period',
      (tester) async {
    LeaderboardRevealGate.claim(_inPeriod24);

    // An org whose circles have not been ranked yet. Nothing to crown.
    await _open(
      tester,
      board: [_standing(1, 'CIRCLE JAMA', ranked: false)],
      now: _inPeriod25,
    );
    expect(find.byType(LeaderboardRevealOverlay), findsNothing);

    // ⚠️ AND THE PERIOD IS STILL UNCLAIMED. This is the half that a "did the
    // ceremony show?" assertion misses: if the empty board had claimed period
    // 25, the ceremony would be skipped for good and the FIRST one anybody
    // ever saw would be period 26's.
    await _open(tester, board: _board, now: _inPeriod25);
    expect(find.byType(LeaderboardRevealOverlay), findsOneWidget);
  });
}
