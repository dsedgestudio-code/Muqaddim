
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/paged.dart';
import '../core/realtime.dart';
import '../core/storage.dart';
import '../core/supabase_service.dart';
import '../models/achievement.dart';
import '../models/program.dart';
import 'auth_provider.dart';

part 'member_provider.g.dart';

/// The ordinary member's own view of themselves.
///
/// BUILD_10's framing: a personal Islamic companion first, an org tool second.
/// So what a member reads here is their own attendance, their own badges, and
/// the little of their circle that concerns them — never a members list, never
/// a programs register, never an expense.
///
/// ⚠️ NECKI POINTS. `GamificationNotifier` reads the member's own engagement
/// row, points included, because it is theirs. Rule 21 governs DISPLAY: no
/// screen may render `neckiPoints`, not even the owner's. The leaderboard
/// below cannot leak them even by mistake — the database function it calls has
/// no points column in its return type.

/// How many programs this member has been marked present at, ever.
///
/// `att_select_scoped` lets a member read their own attendance rows
/// (`entity_type = 'profile' AND entity_id = auth.uid()`) and nobody else's, so
/// this count is self-scoped by RLS rather than by the filter.
@riverpod
Future<int> myAttendanceCount(MyAttendanceCountRef ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null) return 0;

  // ⚠️ COUNTED IN POSTGRES, not by measuring a list. Selecting every id and
  // taking the list length capped this at 1000 — PostgREST truncates silently — so a
  // long-serving member's total would stop climbing and never say why. It also
  // sent every row over the wire to produce one integer.
  final res = await supabase
      .from('attendance_records')
      .select('id')
      .eq('entity_type', 'profile')
      .eq('entity_id', profile.id)
      .count(CountOption.exact);
  return res.count;
}

/// Badges this member has earned, newest first.
///
/// Awards are made server-side inside `recalculate_engagement()` — there is no
/// client insert path and `member_achievements` deliberately has no write
/// policy, so a member cannot award themselves.
@riverpod
Future<List<EarnedAchievement>> myAchievements(MyAchievementsRef ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null) return const [];

  final data = await supabase
      .from('member_achievements')
      .select('earned_at, achievements(*)')
      .eq('entity_type', 'profile')
      .eq('entity_id', profile.id)
      .order('earned_at', ascending: false);

  return (data as List)
      .map((e) => e as Map<String, dynamic>)
      .where((e) => e['achievements'] != null)
      .map((e) => EarnedAchievement(
            achievement: Achievement.fromJson(
                e['achievements'] as Map<String, dynamic>),
            earnedAt: DateTime.parse(e['earned_at'] as String),
          ))
      .toList();
}

/// An achievement plus when this member got it.
class EarnedAchievement {
  final Achievement achievement;
  final DateTime earnedAt;

  const EarnedAchievement({required this.achievement, required this.earnedAt});
}

/// Programs coming up in this member's circle.
///
/// Reachable only because `99d` §4 added `prog_select_member`. Before that a
/// member could not read `programs` at all, which left their streak as a number
/// with nothing behind it to explain it.
@riverpod
Future<List<Program>> myUpcomingPrograms(MyUpcomingProgramsRef ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile?.circleId == null) return const [];

  final today = DateTime.now().toIso8601String().split('T').first;
  final data = await supabase
      .from('programs')
      .select('*, profiles(full_name)')
      .eq('circle_id', profile!.circleId!)
      .gte('held_on', today)
      .order('held_on')
      .limit(3);

  return (data as List)
      .map((e) => Program.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Upcoming programmes, each with the wall post that announced it.
///
/// The post id is what makes an answer possible: RSVPs are keyed to
/// `wall_post_responses.post_id`, so a programme nobody announced has nothing
/// to answer. Those still appear — a member should see what is coming whether
/// or not the In-Charge asked — they simply carry no buttons, which is honest
/// rather than broken.
///
/// One extra query for the whole list rather than one per row.
@riverpod
Future<List<({Program program, String? postId})>> upcomingInvitations(
    UpcomingInvitationsRef ref) async {
  final programs = await ref.watch(myUpcomingProgramsProvider.future);
  if (programs.isEmpty) return const [];

  final rows = await supabase
      .from('wall_posts')
      .select('id, program_id')
      .inFilter('program_id', [for (final p in programs) p.id]);

  final byProgram = {
    for (final r in (rows as List).cast<Map<String, dynamic>>())
      r['program_id'] as String: r['id'] as String,
  };

  return [
    for (final p in programs) (program: p, postId: byProgram[p.id]),
  ];
}

/// One row of the circle leaderboard.
class LeaderboardEntry {
  /// Shared rank — two members on the same streak both show the same position.
  final int position;
  final String fullName;
  final int streak;

  /// Whether this row is the signed-in member, so their own line can be marked
  /// without the screen having to know anyone's id.
  final bool isMe;

  const LeaderboardEntry({
    required this.position,
    required this.fullName,
    required this.streak,
    required this.isMe,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) =>
      LeaderboardEntry(
        position: (json['position'] as int?) ?? 0,
        fullName: json['full_name'] as String? ?? 'Unknown',
        streak: (json['streak'] as int?) ?? 0,
        isMe: (json['is_me'] as bool?) ?? false,
      );
}

/// This member's circle, ranked by streak.
///
/// An RPC, not a query. A regular member cannot read another member's
/// `member_engagement` row and must not be able to — `circle_leaderboard()`
/// returns the one projection they may see, and rule 21 is enforced by that
/// function's return type rather than by this file remembering to omit a
/// column.
@riverpod
Future<List<LeaderboardEntry>> circleLeaderboard(
    CircleLeaderboardRef ref) async {
  final data = await supabase.rpc('circle_leaderboard');
  return (data as List)
      .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Posts on this member's circle wall. READ ONLY.
///
/// `wall_insert` was tightened in 99d §5 so only the Circle In-Charge and the
/// Nazim may post — the screen has no compose button, and the database agrees
/// rather than relying on it.
@riverpod
Future<List<Map<String, dynamic>>> myCircleWall(MyCircleWallRef ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile?.circleId == null) return const [];

  // BUILD_16 §6 — a new post on this circle's wall arrives without a pull.
  refreshOnChange(ref,
      table: 'wall_posts',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'circle_id',
        value: profile!.circleId!,
      ));

  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url)')
      .eq('wall_type', 'circle')
      .eq('circle_id', profile.circleId!)
      .order('created_at', ascending: false)
      // A wall is a ledger: it grows with time and never shrinks. Nobody
      // scrolls a year back, and an unbounded select would silently truncate
      // at 1000 once it got there.
      .limit(kPageSize);
  return (data as List).cast<Map<String, dynamic>>();
}

/// The ceremonial titles this member holds, if any.
///
/// Titles are display only and carry no authority. A member usually has none,
/// which is why the profile screen omits the row entirely rather than showing
/// an empty field.
@riverpod
Future<List<String>> myTitles(MyTitlesRef ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null) return const [];

  final data = await supabase
      .from('member_title_assignments')
      .select('ceremonial_titles(name)')
      .eq('entity_type', 'profile')
      .eq('entity_id', profile.id);

  return (data as List)
      .map((e) => (e as Map<String, dynamic>)['ceremonial_titles'])
      .whereType<Map<String, dynamic>>()
      .map((t) => t['name'] as String)
      .toList();
}

/// The only thing a member may change about themselves.
///
/// Name and phone, nothing else. 99 §3 revokes table-wide UPDATE on `profiles`
/// and grants back exactly `(full_name, phone)`, so circle, role and every
/// privilege flag are unwritable from here no matter what this method sends.
@riverpod
class MemberProfileActions extends _$MemberProfileActions {
  @override
  void build() {}

  Future<void> updateOwnProfile({
    required String fullName,
    String? phone,
  }) async {
    final id = currentUserId;
    if (id == null) return;

    await supabase.from('profiles').update({
      'full_name': fullName,
      'phone': phone,
    }).eq('id', id);

    ref.invalidate(currentProfileProvider);
  }

  /// Set or clear the caller's profile picture.
  ///
  /// The upload happens first and the row is written second, so a failed
  /// upload leaves the old photo in place rather than a row pointing at
  /// nothing. `uploadAvatar` deletes the previous object only after the new
  /// one has landed, for the same reason.
  ///
  /// ⚠️ Writing `avatar_url` needs the column grant from `99s` §3a —
  /// `profiles` is granted UPDATE column by column, not table-wide. If this
  /// starts failing with a permission error, a replay of 99 or 99g has reset
  /// that grant to `(full_name, phone)`; re-run 99s.
  Future<void> setOwnAvatar(XFile? file, {String? previousUrl}) async {
    final id = currentUserId;
    if (id == null) return;

    final url = file == null
        ? null
        : await uploadAvatar(
            userId: id,
            bytes: await file.readAsBytes(),
            filename: file.name,
            previousUrl: previousUrl,
          );

    // Removing: drop the object too, or a "deleted" photo stays public forever
    // at a URL somebody may already have.
    if (file == null) await deleteAvatar(previousUrl);

    await supabase
        .from('profiles')
        .update({'avatar_url': url}).eq('id', id);

    ref.invalidate(currentProfileProvider);
  }
}
