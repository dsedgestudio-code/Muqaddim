import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/leaderboard_summary_sheet.dart';
import 'package:muqaddim/models/leaderboard_detail.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';
import 'package:muqaddim/providers/leaderboard_provider.dart';

import '../support/preview_fonts.dart';

/// The breakdown sheet, in each of the three states it can be in.
///
/// The provider is overridden rather than mocked at the network layer: this
/// file is about what the sheet DOES with a `LeaderboardDetail`, and the RPC
/// behind it is verified in the database, by patch 125's own §5 checks, on
/// real rows. Two different questions, tested where each one lives.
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

/// The live figures for Circle Jama on 2026-09-05 — 35 programmes, 146
/// attendances, 5 members, 100% consistency, period 24. A transcript, not
/// invented numbers, so the golden shows what a reader actually sees.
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
  WidgetTester tester,
  LeaderboardDetail? detail, {
  ThemeMode mode = ThemeMode.light,
}) async {
  tester.view.physicalSize = const Size(1170, 1400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      standingDetailProvider(board: 'circle', entityId: 'circle-jama')
          .overrideWith((ref) async => detail),
    ],
    child: MaterialApp(
      theme: buildAppTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: mode,
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: context.pageSurface,
          body: const Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              child: LeaderboardSummarySheet(
                standing: _champion,
                board: 'circle',
              ),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('shows the four inputs the ranking was computed from',
      (tester) async {
    await _pump(tester, _detail);

    expect(find.text('CIRCLE JAMA'), findsOneWidget);
    expect(find.text('1st this period'), findsOneWidget);
    expect(find.text('35'), findsOneWidget); // programmes
    expect(find.text('146'), findsOneWidget); // attendances
    expect(find.text('5'), findsOneWidget); // members
    expect(find.text('100%'), findsOneWidget); // consistency
    expect(find.text('4.2 per programme'), findsOneWidget); // 146 / 35
  });

  testWidgets('says which period the figures were sealed at', (tester) async {
    // Without this line the numbers read as live and look stale the moment a
    // circle holds another programme — see the sheet's own doc comment.
    await _pump(tester, _detail);
    expect(find.textContaining('period 24 of 2026'), findsOneWidget);
  });

  testWidgets('never renders a score', (tester) async {
    // Rule 21's last wall. The composite score has no column, no RETURNS TABLE
    // entry and no model field — this asserts the word never reaches a reader
    // either, so a future "helpful" addition fails here rather than shipping.
    await _pump(tester, _detail);
    expect(find.textContaining('score', findRichText: true), findsNothing);
    expect(find.textContaining('Score', findRichText: true), findsNothing);
    expect(find.textContaining('points', findRichText: true), findsNothing);
  });

  testWidgets('a circle with nothing held says so instead of showing zeros',
      (tester) async {
    // Two situations land here and a reader cannot tell them apart: a circle
    // that genuinely held nothing, and a snapshot sealed before patch 125
    // added the columns. Both must read as "no story yet", never as "0
    // programmes", which looks like a broken screen.
    await _pump(
      tester,
      const LeaderboardDetail(
        rankPosition: 4,
        programsHeld: 0,
        attendances: 0,
        activeMembers: 2,
        consistency: 0,
        isRanked: false,
        seasonYear: 2026,
        periodIndex: 24,
      ),
    );
    expect(find.textContaining('No breakdown recorded'), findsOneWidget);
    expect(find.text('Programmes held'), findsNothing);
  });

  testWidgets('an entity missing from the snapshot is not an error',
      (tester) async {
    // A circle created since the seal has no row to explain. That is an
    // ordinary state — the sheet must not show a retry button for it.
    await _pump(tester, null);
    expect(find.textContaining('No breakdown recorded'), findsOneWidget);
    expect(find.textContaining('Try again'), findsNothing);
  });

  testWidgets('renders in dark mode', (tester) async {
    await _pump(tester, _detail, mode: ThemeMode.dark);
    expect(tester.takeException(), isNull);
    expect(find.text('146'), findsOneWidget);
  });

  testWidgets(
    'leaderboard summary — light',
    (tester) async {
      await _pump(tester, _detail);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../preview/leaderboard_summary_light.png'),
      );
    },
    tags: 'preview',
  );

  testWidgets(
    'leaderboard summary — dark',
    (tester) async {
      await _pump(tester, _detail, mode: ThemeMode.dark);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../preview/leaderboard_summary_dark.png'),
      );
    },
    tags: 'preview',
  );
}
