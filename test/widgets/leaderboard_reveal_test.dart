import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/leaderboard_reveal.dart';
import 'package:muqaddim/models/leaderboard_detail.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';
import 'package:muqaddim/providers/leaderboard_provider.dart';

import '../support/preview_fonts.dart';

const _champion = LeaderboardStanding(
  rankPosition: 1,
  prevRankPosition: 2,
  entityId: 'circle-jama',
  displayName: 'CIRCLE JAMA',
  avatarUrl: null,
  streak: 0,
  consistency: 1.0,
  isRanked: true,
  isMine: false,
);

/// ⚠️ THREE, BECAUSE THE CROWNING CROWNS THREE. The overlay took one champion
/// and now takes the podium — the choreography rises three and tugs them out
/// to their places, so a one-entry fixture would exercise a case production
/// never reaches on a real board.
const _podium = [
  _champion,
  LeaderboardStanding(
    rankPosition: 2,
    prevRankPosition: 1,
    entityId: 'circle-noor',
    displayName: 'CIRCLE NOOR',
    avatarUrl: null,
    streak: 0,
    consistency: 0.8,
    isRanked: true,
    isMine: false,
  ),
  LeaderboardStanding(
    rankPosition: 3,
    prevRankPosition: 4,
    entityId: 'circle-hira',
    displayName: 'CIRCLE HIRA',
    avatarUrl: null,
    streak: 0,
    consistency: 0.6,
    isRanked: true,
    isMine: false,
  ),
];

const _detail = LeaderboardDetail(
  rankPosition: 1,
  programsHeld: 35,
  attendances: 146,
  activeMembers: 5,
  consistency: 1.0,
  isRanked: true,
  seasonYear: 2026,
  periodIndex: 24,
);

Future<void> _pump(
  WidgetTester tester, {
  RevealPhase phase = RevealPhase.countdown,
}) async {
  tester.view.physicalSize = const Size(1170, 2000);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      standingDetailProvider(board: 'circle', entityId: 'circle-jama')
          .overrideWith((ref) async => _detail),
    ],
    child: MaterialApp(
      theme: buildAppTheme(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: colorNavy,
        body: LeaderboardRevealOverlay(
          podium: _podium,
          board: 'circle',
          initialPhase: phase,
        ),
      ),
    ),
  ));
  await tester.pump();
}

void main() {
  setUpAll(loadPreviewFonts);

  group('LeaderboardRevealGate', () {
    setUp(() => LeaderboardRevealGate.debugStore = {});
    tearDown(() => LeaderboardRevealGate.debugStore = null);

    final day = DateTime.utc(2026, 9, 5); // period 24 of 2026

    test('a fresh install is marked seen, not celebrated', () {
      // Someone opening the app for the first time has no standing to compare
      // against — a ceremony would read as a splash screen.
      expect(LeaderboardRevealGate.claim(day), isFalse);
    });

    test('the first open of a NEW period claims it', () {
      LeaderboardRevealGate.claim(day);
      // Ten days on is the next period.
      expect(LeaderboardRevealGate.claim(day.add(const Duration(days: 10))),
          isTrue);
    });

    test('a second open in the same period does not', () {
      LeaderboardRevealGate.claim(day);
      final next = day.add(const Duration(days: 10));
      expect(LeaderboardRevealGate.claim(next), isTrue);
      expect(LeaderboardRevealGate.claim(next), isFalse);
      // Later the same period, still no. One day, not four: periods run ten
      // days from 1 January, and 2026-09-15 sits at index 25 while 09-19 has
      // already rolled into 26 — a "+4 days is surely the same period"
      // assumption that failed here first time and would have read as a bug
      // in the gate rather than in the test.
      expect(LeaderboardRevealGate.claim(next.add(const Duration(days: 1))),
          isFalse);
    });

    test('someone who misses a period still gets the next reveal', () {
      // The people most worth showing a crowning to are the ones who were not
      // looking on the day — a date test would skip them entirely.
      LeaderboardRevealGate.claim(day);
      expect(LeaderboardRevealGate.claim(day.add(const Duration(days: 35))),
          isTrue);
    });

    test('claiming marks even when the caller shows nothing', () {
      // `claim` marks as it answers, deliberately: a caller that returned
      // early would otherwise leave the period unmarked and re-fire on every
      // open. Asserted so a refactor into a pure predicate fails here.
      final next = day.add(const Duration(days: 10));
      LeaderboardRevealGate.claim(day);
      LeaderboardRevealGate.claim(next);
      expect(LeaderboardRevealGate.claim(next), isFalse);
    });
  });

  group('the overlay', () {
    testWidgets('counts down from ten and can be skipped', (tester) async {
      // The semantics tree is off by default in a widget test, and the readout
      // only exists there.
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      // ⚠️ BY SEMANTICS, NOT BY TEXT. The readout is a painted dot-matrix now,
      // so there is no Text widget to find — and a display a test cannot read
      // is a display a screen reader cannot read either, which is why the
      // label exists rather than a test-only key.
      expect(find.bySemanticsLabel('10'), findsOneWidget);
      expect(find.text('Tap to skip'), findsOneWidget);

      await tester.pump(LeaderboardRevealOverlay.tick);
      expect(find.bySemanticsLabel('9'), findsOneWidget);

      await tester.tap(find.text('Tap to skip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Past the countdown, on the crowning: the readout is gone and the
      // podium is on stage.
      expect(find.bySemanticsLabel('9'), findsNothing);
      expect(find.text('CIRCLE JAMA'), findsOneWidget);
      // ⚠️ INLINE, NOT addTearDown. The framework verifies that every
      // SemanticsHandle is gone BEFORE tear-downs run, so a handle disposed
      // there fails the test it was meant to serve.
      semantics.dispose();
    });

    testWidgets('the countdown runs out on its own', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      // Nine ticks takes it from 10 to 1, the tenth switches phase.
      for (var i = 0; i < 11; i++) {
        await tester.pump(LeaderboardRevealOverlay.tick);
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.bySemanticsLabel('1'), findsNothing);
      expect(find.text('CIRCLE JAMA'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the crowning names the champion', (tester) async {
      await _pump(tester, phase: RevealPhase.wreath);
      // ⚠️ ALL THREE, BECAUSE THE CROWNING CROWNS THREE. Asserting only the
      // champion would pass on a build that silently dropped second and third
      // — which is most of what this phase now is.
      expect(find.text('CIRCLE JAMA'), findsOneWidget);
      expect(find.text('CIRCLE NOOR'), findsOneWidget);
      expect(find.text('CIRCLE HIRA'), findsOneWidget);
    });

    testWidgets('the summary shows the same figures the sheet does',
        (tester) async {
      // Not a coincidence to be maintained — both surfaces render
      // `LeaderboardSummaryBody`. This asserts the wiring, so splitting them
      // back into two widgets fails here.
      await _pump(tester, phase: RevealPhase.summary);
      await tester.pumpAndSettle();
      expect(find.text('35'), findsOneWidget);
      expect(find.text('146'), findsOneWidget);
      expect(find.text('Back to the board'), findsOneWidget);
    });

    testWidgets('the summary never shows a score', (tester) async {
      await _pump(tester, phase: RevealPhase.summary);
      await tester.pumpAndSettle();
      expect(find.textContaining('points', findRichText: true), findsNothing);
      expect(find.textContaining('Score', findRichText: true), findsNothing);
    });
  });

  // The ceremony's frames. Two of them are the crowning, because the crowning
  // is a four-second choreography and a single still cannot say whether it
  // works — the laurel beat and the settled podium are different pictures with
  // different failure modes, and each has already hidden one.
  //
  // ⚠️ THE PUMP IS PART OF THE SPECIFICATION HERE, NOT A DETAIL.
  // `pumpAndSettle` runs the crowning's clock to completion, which fires
  // `onDone` and advances to the summary — so the "crowning" golden
  // photographed the summary card. Pumping only 200ms photographed the
  // opposite failure: at t=0 nothing has risen, so the golden was an empty
  // dial that told us nothing about the phase it names, and hid a crash in
  // `_Riser` besides.
  for (final (name, phase, at) in [
    ('countdown', RevealPhase.countdown, 200),
    // Mid-flight: the three on their way up, the dial still lit. The frame
    // where the movement can be wrong — a crash here hid behind a t=0 golden
    // once already.
    ('crowning_rise', RevealPhase.wreath, 1100),
    // 5800 of 6000: all three on their plinths wearing their metals, the
    // moment before the clock completes and hands off to the summary.
    //
    // ⚠️ THE WREATHS THEMSELVES ARE NOT IN THIS PICTURE AND THAT IS NOT A
    // BUG. `Lottie.asset` decodes off a future that two pumps do not resolve,
    // so no golden of this phase can ever show one. What these check is the
    // composition underneath them; the wreaths stay a device check.
    ('crowning', RevealPhase.wreath, 5800),
    ('summary', RevealPhase.summary, 200),
  ]) {
    testWidgets(
      'reveal — $name',
      (tester) async {
        await _pump(tester, phase: phase);
        await tester.pump();
        await tester.pump(Duration(milliseconds: at));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../preview/leaderboard_reveal_$name.png'),
        );
      },
      tags: 'preview',
    );
  }
}
