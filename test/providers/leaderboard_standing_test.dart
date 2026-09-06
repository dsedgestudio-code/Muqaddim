import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';

/// The keys here are copied from the RETURNS TABLE in 118, not from what the
/// Dart wishes they were. A fixture written from the parser's expectations
/// agrees with the bug — that is exactly how `position` survived from 99d to
/// 107 with every row silently ranked 0.
void main() {
  group('LeaderboardStanding.fromJson', () {
    test('parses a circle row', () {
      final s = LeaderboardStanding.fromJson({
        'rank_position': 2,
        'prev_rank_position': 5,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000001',
        'display_name': 'Circle Paposh',
        'avatar_url': 'https://example.test/a.png',
        'streak': 0,
        'consistency': 0.6667,
        'is_ranked': true,
        'is_mine': true,
      });

      expect(s.rankPosition, 2);
      expect(s.prevRankPosition, 5);
      expect(s.displayName, 'Circle Paposh');
      expect(s.consistency, closeTo(0.6667, 0.0001));
      expect(s.isRanked, isTrue);
      expect(s.isMine, isTrue);
    });

    test('a first-ever season has no previous position', () {
      final s = LeaderboardStanding.fromJson({
        'rank_position': 1,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000002',
        'display_name': 'Circle Nazimabad',
        'avatar_url': null,
        'streak': 0,
        'consistency': 1,
        'is_ranked': true,
        'is_mine': false,
      });

      // Null, not 0 — the climb animation must be able to tell "new entry"
      // from "was 0th", and there is no 0th place.
      expect(s.prevRankPosition, isNull);
      expect(s.avatarUrl, isNull);
    });

    test('a points column, if one ever appeared, is ignored', () {
      final s = LeaderboardStanding.fromJson({
        'rank_position': 1,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000003',
        'display_name': 'Circle Gulshan',
        'avatar_url': null,
        'streak': 12,
        'consistency': 0.9,
        'is_ranked': true,
        'is_mine': false,
        'necki_points': 4500,
      });

      expect(s.streak, 12);
      expect(() => (s as dynamic).neckiPoints, throwsNoSuchMethodError);
    });

    test('an unranked circle keeps its flag, and its rank is forced to null '
        'even though the JSON carries a number', () {
      // `rank_position: 9` here is exactly what a live row looked like:
      // `RANK()` still hands an unranked row a real integer (production has
      // shown 1), and a widget must never be able to render it. The model,
      // not the caller, is what makes that unrepresentable.
      final s = LeaderboardStanding.fromJson({
        'rank_position': 9,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000004',
        'display_name': 'Circle Korangi',
        'avatar_url': null,
        'streak': 0,
        'consistency': 0,
        'is_ranked': false,
        'is_mine': false,
      });

      expect(s.isRanked, isFalse);
      expect(s.rankPosition, isNull);
    });

    test('member board consistency arrives as the numeric string PostgREST sends', () {
      // `consistency` is declared NUMERIC in 118. The Supabase client can
      // hand this back as a String rather than a double to avoid precision
      // loss — a naive `.toDouble()` cast on that String throws.
      final s = LeaderboardStanding.fromJson({
        'rank_position': 3,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000005',
        'display_name': 'Member Zainab',
        'avatar_url': null,
        'streak': 4,
        'consistency': '0',
        'is_ranked': true,
        'is_mine': false,
      });

      expect(s.consistency, 0);
    });

    test('a malformed consistency string reads as 0, not a crash', () {
      // Not well-formed numeric text at all — double.tryParse cannot handle
      // it. This is the deliberate silent-zero fallback, asserted rather
      // than left unverified.
      final s = LeaderboardStanding.fromJson({
        'rank_position': 4,
        'prev_rank_position': null,
        'entity_id': 'ee6e6e6e-0000-4000-8000-000000000006',
        'display_name': 'Member Asad',
        'avatar_url': null,
        'streak': 1,
        'consistency': 'not-a-number',
        'is_ranked': true,
        'is_mine': false,
      });

      expect(s.consistency, 0);
    });
  });
}
