import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/leaderboard_detail.dart';
import '../models/leaderboard_standing.dart';

part 'leaderboard_provider.g.dart';

/// The three boards.
///
/// Each reads a snapshot the database publishes every 10 days — never a live
/// score. That is deliberate and is the feature, not a caching decision: if
/// the client could compute the standing itself the seal would be a UI lie.
///
/// The member board is the exception and is live, because a member's own
/// streak is already on their dashboard and sealing it would hide a number
/// they can see two taps away.
List<LeaderboardStanding> _parse(dynamic data) => (data as List)
    .map((e) => LeaderboardStanding.fromJson(e as Map<String, dynamic>))
    .toList();

/// Circles, org-wide. Every member can see this, not just the Nazim.
///
/// `leaderboard_circles()` is VOLATILE, not STABLE — it can build the
/// period's snapshot on first read via `leaderboard_current_season()`. A
/// STABLE declaration here would make PostgREST pick a read-only transaction
/// and that write would fail with 25006, so this is not something to "fix"
/// if it is ever revisited.
@riverpod
Future<List<LeaderboardStanding>> circleBoard(CircleBoardRef ref) async =>
    _parse(await supabase.rpc('leaderboard_circles'));

/// Pockets, org-wide. Empty until pocket scores are written — see
/// `leaderboard_pockets()` in 118 §4; the snapshot builder only writes
/// `board = 'circle'` rows so far, so an empty list here is an ordinary
/// state, not an error.
@riverpod
Future<List<LeaderboardStanding>> pocketBoard(PocketBoardRef ref) async =>
    _parse(await supabase.rpc('leaderboard_pockets'));

/// The people in the caller's own circle, ranked on streak.
///
/// `leaderboard_members()` is STABLE and live — it ranks on current streak
/// rather than reading a sealed snapshot.
@riverpod
Future<List<LeaderboardStanding>> memberBoard(MemberBoardRef ref) async =>
    _parse(await supabase.rpc('leaderboard_members'));

/// The breakdown behind one circle's or pocket's place — patch 125's
/// `leaderboard_standing_detail()`.
///
/// ⚠️ `board` IS 'circle' OR 'pocket', NEVER 'member'. The RPC raises 22023 on
/// anything else, deliberately: the member board is live rather than sealed,
/// so a member has no snapshot row to explain and no programmes of their own
/// to count. Passing 'member' is a programming error and is meant to be loud —
/// do not "fix" it here by returning null.
///
/// Family-keyed on both arguments so two entities' sheets do not share a cache
/// entry. `keepAlive` is deliberately OFF: the standing this describes is
/// sealed for ten days, but the sheet is transient, and holding every tapped
/// circle's detail for the life of the app buys nothing a reader would notice.
@riverpod
Future<LeaderboardDetail?> standingDetail(
  StandingDetailRef ref, {
  required String board,
  required String entityId,
}) async {
  assert(board == 'circle' || board == 'pocket',
      'standingDetail: board must be circle or pocket, got $board');
  final rows = await supabase.rpc(
    'leaderboard_standing_detail',
    params: {'p_board': board, 'p_entity': entityId},
  ) as List;
  // Empty is a real state, not an error: an entity that has no row in the
  // latest snapshot (created since the seal, or on a board that has never
  // been built) has nothing to explain. The sheet says so rather than
  // showing an error a reader cannot act on.
  if (rows.isEmpty) return null;
  return LeaderboardDetail.fromJson(rows.first as Map<String, dynamic>);
}
