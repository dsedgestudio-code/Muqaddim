import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/leaderboard_screen.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';

/// The header card's no-circle branch — the one a Nazim, Finance, Library
/// Rufqa, Bazm In-Charge or pocket-only member actually sees.
///
/// It used to be an apology ("You are not part of a circle, so there is no
/// standing to show here") above an empty board. Patch 139 fixed the board and
/// the card now names whoever leads the organisation instead. No golden covers
/// this branch: `design_preview_test.dart` renders the card with a standing.
LeaderboardStanding _standing({
  required String name,
  int rank = 1,
  int streak = 12,
  bool isMine = false,
}) =>
    LeaderboardStanding(
      rankPosition: rank,
      prevRankPosition: null,
      entityId: 'e-$name',
      displayName: name,
      avatarUrl: null,
      streak: streak,
      consistency: 0,
      isRanked: true,
      isMine: isMine,
    );

// ⚠️ A ProviderScope, because Avatar.person reads who the Nazim is so it can
// draw the office insignia — and without a scope above it, that throws.
Future<void> _pump(WidgetTester tester, Widget card) => tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: SingleChildScrollView(child: card)),
        ),
      ),
    );

void main() {
  testWidgets('with no circle it names whoever leads the organisation',
      (tester) async {
    await _pump(
      tester,
      LeaderboardHeaderCard(
        board: LeaderboardBoard.members,
        standing: null,
        topEntity: _standing(name: 'Bilal Hussain', streak: 12),
      ),
    );

    expect(find.text('Bilal Hussain'), findsOneWidget);
    expect(find.text('Leading the organisation'), findsOneWidget);
    expect(find.textContaining('not part of a circle'), findsNothing);
  });

  testWidgets('it never presents that name as the viewer\'s own rank',
      (tester) async {
    // ⚠️ THE ONE WAY THIS CARD COULD LIE. "YOUR CURRENT RANK" over a big
    // ordinal is the treatment for the viewer's OWN standing; beside somebody
    // else's name it would tell a Nazim they are first in the organisation.
    await _pump(
      tester,
      LeaderboardHeaderCard(
        board: LeaderboardBoard.members,
        standing: null,
        topEntity: _standing(name: 'Bilal Hussain'),
      ),
    );

    expect(find.text('YOUR CURRENT RANK'), findsNothing);
    expect(find.text('1st'), findsNothing);
  });

  testWidgets('with nobody ranked yet it says so rather than showing a blank',
      (tester) async {
    // A fresh organisation, or the board still loading. Naming nobody is a
    // real state — the card must not render an empty row for it.
    await _pump(
      tester,
      const LeaderboardHeaderCard(standing: null, topEntity: null, board: LeaderboardBoard.members),
    );

    expect(find.textContaining('Nothing ranked yet'), findsOneWidget);
  });

  testWidgets('a viewer who HAS a circle still sees their own standing',
      (tester) async {
    // The regression that would matter: the no-circle branch taking over for
    // everyone would replace every member's own rank with someone else's name.
    await _pump(
      tester,
      LeaderboardHeaderCard(
        board: LeaderboardBoard.members,
        standing: _standing(name: 'Circle A', rank: 2, isMine: true),
        topEntity: _standing(name: 'Bilal Hussain'),
      ),
    );

    expect(find.text('Circle A'), findsOneWidget);
    expect(find.text('YOUR CURRENT RANK'), findsOneWidget);
    expect(find.text('Bilal Hussain'), findsNothing);
    expect(find.text('Leading the organisation'), findsNothing);
  });
}
