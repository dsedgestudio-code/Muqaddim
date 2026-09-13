import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/shared/leaderboard_screen.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';

/// The podium's arity cases.
///
/// A leaderboard's first day is not three circles — it is one, then two. The
/// podium ships with `Expanded` slots for all three places whether or not a
/// place is filled, and this file is why: without the empty slots a lone
/// champion took the full screen width and its laurel scaled with it, which
/// looked like a different screen rather than a podium with two steps missing.
/// These tests pin the arithmetic that keeps a 1-, 2- and 3-entry board
/// looking like the same object.
///
/// They also cover the `RANK()` tie, which is a genuine live state on every
/// board (two circles on the same consistency share a position), and the
/// building-only board, where nothing is ranked and the podium must not draw
/// an empty stage.
LeaderboardStanding _s(
  String name, {
  int? rank,
  bool isRanked = true,
  bool isMine = false,
  double consistency = 0.5,
  int streak = 0,
  String? avatarUrl,
}) =>
    LeaderboardStanding(
      rankPosition: rank,
      prevRankPosition: null,
      entityId: name,
      displayName: name,
      avatarUrl: avatarUrl,
      streak: streak,
      consistency: consistency,
      isRanked: isRanked,
      isMine: isMine,
    );

Future<void> _pump(
  WidgetTester tester,
  List<LeaderboardStanding> standings, {
  double width = 412,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = Size(width * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: brightness == Brightness.dark ? buildDarkTheme() : buildAppTheme(),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: SingleChildScrollView(
          child: LeaderboardPodium(
            standings: standings,
            board: LeaderboardBoard.circles,
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  /// ── ⚠️ THE WINNER'S FACE MUST SURVIVE THE PHOTO NOT ARRIVING ────────────
  ///
  /// `_PodiumTile` drew its avatar with a bare `Image.network` — no
  /// `errorBuilder`, no `frameBuilder` — while `Avatar`, the widget every
  /// other list in the app uses, carries both and says why: rule 14, this app
  /// works in airplane mode.
  ///
  /// So offline, mid-load, or against a URL left behind by a cleared bucket,
  /// the champion's tile rendered as a plain navy square inside a gold ring —
  /// the largest and most prominent element on the screen, blank. Second and
  /// third place looked fine, which is the worst part: they only looked fine
  /// because neither of them had uploaded a photo.
  ///
  /// The initial was already computed one line above the image. It just was
  /// not wired to the failure paths.
  ///
  /// The test binding answers every HTTP request with a 400, so mounting a
  /// standing that HAS a URL is exactly the offline case.
  group('LeaderboardPodium avatar fallback', () {
    testWidgets('a photo that will not load falls back to the initial',
        (tester) async {
      await _pump(tester, [
        _s('Farooq Zafar',
            rank: 1, avatarUrl: 'https://example.invalid/face.jpg'),
        _s('Zaid', rank: 2),
        _s('M.Yousuf', rank: 3),
      ]);

      // 'F' appears nowhere else on the podium: the caption is the full name,
      // the plinth carries a numeral, and the other two tiles show Z and M.
      expect(
        find.text('F'),
        findsOneWidget,
        reason: "the champion's tile rendered empty instead of falling back",
      );
    });

    testWidgets('the other two places already fell back, and still do',
        (tester) async {
      await _pump(tester, [
        _s('Farooq Zafar', rank: 1),
        _s('Zaid', rank: 2, avatarUrl: 'https://example.invalid/z.jpg'),
        _s('M.Yousuf', rank: 3),
      ]);

      expect(find.text('Z'), findsOneWidget);
      expect(find.text('M'), findsOneWidget);
    });
  });

  group('LeaderboardPodium arity', () {
    testWidgets('one ranked circle renders a single plinth, not a full-width '
        'one', (tester) async {
      await _pump(tester, [_s('CIRCLE JAMA', rank: 1)]);

      expect(find.text('CIRCLE JAMA'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsNothing);

      // The champion's caption keeps its own share of the width (flex 4 of
      // 4+3+3) rather than expanding across the screen — the empty second and
      // third slots are what hold it there. Anything close to the full 412
      // means the empty `Expanded`s were dropped.
      final caption = tester.getSize(find.text('CIRCLE JAMA'));
      expect(caption.width, lessThan(220));
    });

    testWidgets('two ranked circles render two plinths and no third',
        (tester) async {
      await _pump(tester, [
        _s('CIRCLE JAMA', rank: 1),
        _s('CIRCLE NOOR', rank: 2),
      ]);

      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsNothing);

      // Second place still sits to the LEFT of first, in its own column,
      // rather than sliding into the centre — the podium's shape does not
      // change with how many places are filled.
      final first = tester.getCenter(find.text('CIRCLE JAMA'));
      final second = tester.getCenter(find.text('CIRCLE NOOR'));
      expect(second.dx, lessThan(first.dx));
    });

    testWidgets('three ranked circles step down from first place',
        (tester) async {
      await _pump(tester, [
        _s('CIRCLE JAMA', rank: 1),
        _s('CIRCLE NOOR', rank: 2),
        _s('CIRCLE FIRDAUS', rank: 3),
      ]);

      // The plinths share a floor and step in height, which is the one
      // structural claim a podium makes. Compare their tops: first place's
      // numeral sits highest, third's lowest.
      final one = tester.getCenter(find.text('1'));
      final two = tester.getCenter(find.text('2'));
      final three = tester.getCenter(find.text('3'));
      expect(one.dy, lessThan(two.dy));
      expect(two.dy, lessThan(three.dy));
    });

    testWidgets('a RANK() tie renders both plinths reading the same number',
        (tester) async {
      // Live state, not a hypothetical: two circles on equal consistency share
      // position 2, and the next circle is 4th. The podium must show the tie
      // honestly rather than inventing a 3.
      await _pump(tester, [
        _s('CIRCLE JAMA', rank: 1),
        _s('CIRCLE NOOR', rank: 2),
        _s('CIRCLE FIRDAUS', rank: 2),
      ]);

      expect(find.text('2'), findsNWidgets(2));
      expect(find.text('3'), findsNothing);
    });

    testWidgets('an unranked board draws no podium at all', (tester) async {
      // `_BoardBody` only passes ranked rows, but the guard belongs in the
      // widget: an empty stage with three bare plinths reads as broken, not as
      // early.
      await _pump(tester, const []);
      expect(find.byType(SizedBox), findsWidgets);
      expect(find.textContaining('CIRCLE'), findsNothing);
    });
  });

  group('LeaderboardPodium survives its worst inputs', () {
    for (final (width, scale) in const [(320.0, 1.0), (320.0, 1.6)]) {
      testWidgets('no overflow at ${width}dp × $scale', (tester) async {
        await _pump(
          tester,
          [
            _s('Muhammad Abdur Rahman Siddiqui', rank: 1, isMine: true),
            _s('Hafiz Muhammad Usman Ghani', rank: 2),
            _s('Abdul Rehman Bin Muhammad Tariq', rank: 2),
          ],
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('renders in dark mode', (tester) async {
      await _pump(
        tester,
        [
          _s('CIRCLE JAMA', rank: 1),
          _s('CIRCLE NOOR', rank: 2),
          _s('CIRCLE FIRDAUS', rank: 3),
        ],
        brightness: Brightness.dark,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('1'), findsOneWidget);
    });
  });
}
