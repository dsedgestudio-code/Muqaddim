import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';

/// The leaderboard row is the one place a member sees data about OTHER members,
/// so what it can CARRY matters more than how it renders.
///
/// ⚠️ THIS FILE USED TO TEST `LeaderboardEntry`, WHICH NO LONGER EXISTS.
///
/// That class parsed `circle_leaderboard()` — a second member ranking that
/// nothing in the app rendered, and which disagreed with the board that does:
/// it used `RANK()`, so two members on the same streak shared a position.
/// Patch 164 deleted both, because the owner's rule is that no board may ever
/// produce a tie and fixing the same thing twice is how the two drift apart.
///
/// The tests were kept and re-aimed at [LeaderboardStanding], the model the
/// three real boards actually use. A test that only exercises deleted code is
/// worse than no test: it reports green about nothing.
///
/// Rule 21 — necki points are private, even from the person who earned them —
/// is enforced in the database, in the RETURNS TABLE of the three leaderboard
/// RPCs. This pins the client half.

void main() {
  Map<String, dynamic> row(Map<String, dynamic> overrides) => {
        'rank_position': 2,
        'prev_rank_position': null,
        'entity_id': 'e1',
        'display_name': 'Bilal Ahmed',
        'avatar_url': null,
        'streak': 9,
        'consistency': 0.5,
        'is_ranked': true,
        'is_mine': false,
        ...overrides,
      };

  group('LeaderboardStanding.fromJson', () {
    test('parses a full row from the RPC', () {
      final e = LeaderboardStanding.fromJson(row({}));

      expect(e.rankPosition, 2);
      expect(e.displayName, 'Bilal Ahmed');
      expect(e.streak, 9);
      expect(e.isMine, isFalse);
      expect(e.isRanked, isTrue);
    });

    test('a points column, if one ever appeared, is ignored', () {
      // Not a hypothetical: widening a SQL function is a one-line change, and
      // this is the tripwire that keeps the value from reaching a widget.
      final e = LeaderboardStanding.fromJson(row({'necki_points': 4500}));

      expect(e.streak, 9);
      // The class has no field for it — nothing downstream can render it.
      expect(() => (e as dynamic).neckiPoints, throwsNoSuchMethodError);
    });

    test('a member with no engagement row ranks with a zero streak', () {
      // LEFT JOIN in the SQL means streak comes back null for someone who has
      // never been marked present. They must still appear, not vanish.
      final e = LeaderboardStanding.fromJson(
          row({'streak': null, 'display_name': 'New Member'}));

      expect(e.streak, 0);
      expect(e.displayName, 'New Member');
    });

    test('an unranked row carries no position at all', () {
      // Spec §4: a circle below the size floor is shown as building, not given
      // a misleading place. The model forces this rather than trusting every
      // widget to check `isRanked` first.
      final e = LeaderboardStanding.fromJson(
          row({'is_ranked': false, 'rank_position': 1}));

      expect(e.isRanked, isFalse);
      expect(e.rankPosition, isNull);
    });
  });
}
