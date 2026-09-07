import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/provider_cache.dart';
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
Future<List<LeaderboardStanding>> circleBoard(CircleBoardRef ref) async {
  // Sealed for ten days — it cannot go stale inside the cache window.
  cacheFor(ref);
  return _parse(await supabase.rpc('leaderboard_circles'));
}

/// Pockets, org-wide. Empty until pocket scores are written — see
/// `leaderboard_pockets()` in 118 §4; the snapshot builder only writes
/// `board = 'circle'` rows so far, so an empty list here is an ordinary
/// state, not an error.
@riverpod
Future<List<LeaderboardStanding>> pocketBoard(PocketBoardRef ref) async {
  // Sealed for ten days — it cannot go stale inside the cache window.
  cacheFor(ref);
  return _parse(await supabase.rpc('leaderboard_pockets'));
}

/// Which people the member board shows.
///
/// ⚠️ THE WHOLE HALQA IS THE DEFAULT, AND THAT IS THE POINT OF THE TOGGLE.
/// The owner's reason for adding it: a member leads his own circle, assumes he
/// leads outright, and does not — *"the prizes go to the people ranking
/// highest of the halqa, not in their circle."* So the wider board is what he
/// sees first, and his circle is the view he opts into.
enum BoardScope {
  halqa('halqa', 'Everyone'),
  circle('circle', 'My circle');

  /// The value `leaderboard_members(p_scope)` accepts. It raises 22023 on
  /// anything else rather than guessing, so this string is not free-form.
  final String value;
  final String label;

  const BoardScope(this.value, this.label);
}

/// The member board, live rather than sealed, at the caller's chosen scope.
///
/// `leaderboard_members()` ranks on a score computed for the current
/// half-month — attendance rate plus three times prayer rate (patch 166) —
/// rather than reading a snapshot, so a prayer logged this morning moves the
/// reader this morning.
@riverpod
Future<List<LeaderboardStanding>> memberBoard(
  MemberBoardRef ref, {
  BoardScope scope = BoardScope.halqa,
}) async {
  // ⚠️ SHORTER THAN THE OTHER TWO, DELIBERATELY. This board is live rather
  // than sealed, so the cache is here to cover a tab switch and nothing
  // more — thirty seconds, not three minutes.
  cacheFor(ref, const Duration(seconds: 30));
  return _parse(
      await supabase.rpc('leaderboard_members', params: {'p_scope': scope.value}));
}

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

/// One member's breakdown, for the sheet behind a plinth on the member board.
///
/// ⚠️ NOT `standingDetail`. That one explains a SEALED SNAPSHOT and raises
/// 22023 on `board = 'member'` by design — the member board is live, so a
/// member has no snapshot row to explain. `member_standing_detail()` (patch
/// 146) reads the current figures instead.
///
/// ⚠️ IT DELIBERATELY READS ANOTHER PERSON'S ATTENDANCE, which `att_select_scoped`
/// forbids a member to do directly. The RPC is SECURITY DEFINER and returns
/// exactly four figures — streak, best streak, programmes attended, best medal.
/// Never points (rule 21), never prayer data.
class MemberStandingDetail {
  final String displayName;
  final String? avatarUrl;
  final int streak;
  final int longestStreak;
  final int programsAttended;

  /// 1, 2 or 3 — the best medal ever held. Null for somebody who has never
  /// placed, which is most people.
  final int? bestMedal;

  const MemberStandingDetail({
    required this.displayName,
    this.avatarUrl,
    required this.streak,
    required this.longestStreak,
    required this.programsAttended,
    this.bestMedal,
  });

  factory MemberStandingDetail.fromJson(Map<String, dynamic> j) =>
      MemberStandingDetail(
        displayName: j['display_name'] as String? ?? '',
        avatarUrl: j['avatar_url'] as String?,
        streak: (j['streak'] as num?)?.toInt() ?? 0,
        longestStreak: (j['longest_streak'] as num?)?.toInt() ?? 0,
        programsAttended: (j['programs_attended'] as num?)?.toInt() ?? 0,
        bestMedal: (j['best_medal'] as num?)?.toInt(),
      );
}

@riverpod
Future<MemberStandingDetail?> memberStandingDetail(
  MemberStandingDetailRef ref,
  String profileId,
) async {
  final rows = await supabase.rpc(
    'member_standing_detail',
    params: {'p_profile': profileId},
  ) as List;
  // Empty is a real state: a member deactivated between the board loading and
  // the sheet opening. The sheet says so rather than showing zeroes.
  if (rows.isEmpty) return null;
  return MemberStandingDetail.fromJson(rows.first as Map<String, dynamic>);
}

/// How many of each medal a member holds — gold first, then silver, then
/// bronze. Tiers never won are absent rather than zero (patch 148), so the
/// caller draws one badge per returned row and nothing for the rest.
@riverpod
Future<List<({int medal, int count})>> memberMedalCounts(
  MemberMedalCountsRef ref,
  String profileId,
) async {
  final rows = await supabase.rpc(
    'member_medal_counts',
    params: {'p_profile': profileId},
  ) as List;
  return [
    for (final r in rows.cast<Map<String, dynamic>>())
      (
        medal: (r['rank_position'] as num).toInt(),
        count: (r['medals'] as num).toInt(),
      ),
  ];
}
