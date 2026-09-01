import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/member_provider.dart';

/// The leaderboard row is the one place a member sees data about OTHER members,
/// so what it can carry matters more than how it renders.
///
/// CLAUDE.md rule 21 is enforced in the database — `circle_leaderboard()` has
/// no necki_points column in its return type, so the RPC cannot send one. This
/// pins the client half: the parser reads four named fields and would have
/// nowhere to put a points value even if one arrived.
///
/// ⚠️ THE FIXTURE BELOW USED TO SAY `position`, AND IT WAS WRONG.
///
/// The function returns `rank_position`. This test passed anyway, because the
/// fixture was written from what the Dart expected rather than from what the
/// database sends — so it agreed with the bug and pinned it in place. Every
/// row on the member leaderboard ranked 0 while this test was green.
///
/// That is the argument for `rpc_shape_test.dart`, which reads the column
/// names out of the SQL instead of restating them here. A hand-written fixture
/// can only ever confirm that the parser does what its author believed.

void main() {
  group('LeaderboardEntry.fromJson', () {
    test('parses a full row from the RPC', () {
      final e = LeaderboardEntry.fromJson({
        'rank_position': 2,
        'full_name': 'Bilal Ahmed',
        'streak': 9,
        'is_me': false,
      });

      expect(e.position, 2);
      expect(e.fullName, 'Bilal Ahmed');
      expect(e.streak, 9);
      expect(e.isMe, isFalse);
    });

    test('a points column, if one ever appeared, is ignored', () {
      // Not a hypothetical: widening the SQL function is a one-line change, and
      // this is the tripwire that keeps the value from reaching a widget.
      final e = LeaderboardEntry.fromJson({
        'rank_position': 1,
        'full_name': 'Ayesha',
        'streak': 20,
        'is_me': true,
        'necki_points': 4500,
      });

      expect(e.streak, 20);
      expect(e.isMe, isTrue);
      // The class has no field for it — nothing downstream can render it.
      expect(
        () => (e as dynamic).neckiPoints,
        throwsNoSuchMethodError,
      );
    });

    test('a member with no engagement row ranks with a zero streak', () {
      // LEFT JOIN in the SQL means streak comes back null for someone who has
      // never been marked present. They must still appear, not vanish.
      final e = LeaderboardEntry.fromJson({
        'rank_position': 7,
        'full_name': 'New Member',
        'streak': null,
        'is_me': false,
      });

      expect(e.streak, 0);
      expect(e.fullName, 'New Member');
    });

    test('a missing name degrades rather than throwing', () {
      final e = LeaderboardEntry.fromJson({
        'rank_position': 3,
        'full_name': null,
        'streak': 4,
        'is_me': false,
      });
      expect(e.fullName, 'Unknown');
    });
  });
}
