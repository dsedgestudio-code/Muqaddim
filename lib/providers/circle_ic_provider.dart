import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/storage.dart';

import '../core/paged.dart';
import '../core/offline_queue_service.dart';
import '../core/realtime.dart';
import '../core/supabase_service.dart';
import '../models/org_member.dart';
import '../models/pocket.dart';
import '../models/program.dart';
import 'auth_provider.dart';
import 'members_provider.dart';
import 'circles_provider.dart';
import 'leaderboard_provider.dart';
import 'pockets_provider.dart';
import 'programs_provider.dart';
import '../core/provider_cache.dart';

part 'circle_ic_provider.g.dart';

/// A pending or decided request to join a circle.
///
/// Kept as a light record rather than a full model — BUILD_02 defines none, and
/// this shape is used on exactly one screen.
class JoinRequest {
  final String id;
  final String requesterId;
  final String requesterName;
  final String? requesterPhone;
  final String circleId;
  final String status; // pending | approved | rejected
  final DateTime createdAt;

  const JoinRequest({
    required this.id,
    required this.requesterId,
    required this.requesterName,
    this.requesterPhone,
    required this.circleId,
    required this.status,
    required this.createdAt,
  });

  bool get isPending => status == 'pending';

  factory JoinRequest.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map?;
    return JoinRequest(
      id: json['id'] as String,
      requesterId: json['requester_id'] as String,
      requesterName: profile?['full_name'] as String? ?? 'Unknown',
      requesterPhone: profile?['phone'] as String?,
      circleId: json['circle_id'] as String,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

/// Join requests for the signed-in Circle In-Charge's circle.
///
/// No circle filter is applied here and none is needed: `cjr_select_circle_ic`
/// restricts rows to `circle_id = my_circle_id()`, so another circle's requests
/// never arrive. Filtering again in Dart would duplicate that rule somewhere it
/// can drift.
///
/// The Nazim receives NOTHING from this table — there is deliberately no policy
/// granting it (CLAUDE.md rule 16).
@riverpod
Future<List<JoinRequest>> circleJoinRequests(CircleJoinRequestsRef ref) async {
  final data = await supabase
      .from('circle_join_requests')
      .select(
          '*, profiles!circle_join_requests_requester_id_fkey(full_name, phone)')
      .order('created_at', ascending: false);

  return (data as List)
      .map((e) => JoinRequest.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Members of the signed-in In-Charge's circle.
@riverpod
Future<List<OrgMember>> myCircleMembers(MyCircleMembersRef ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final circleId = profile?.circleId;
  if (circleId == null) return const [];
  // BUILD_18 item 1 — this is the list the Circle In-Charge is looking at when
  // a member is added, and it was refreshed by nothing.
  refreshOnChange(ref,
      table: 'org_members', filter: eqFilter('circle_id', circleId));
  return ref.read(membersNotifierProvider.notifier).forCircle(circleId);
}

/// Programs logged by this circle.
@riverpod
Future<List<Program>> myCirclePrograms(MyCircleProgramsRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final circleId = profile?.circleId;
  if (circleId == null) return const [];
  refreshOnChange(ref,
      table: 'programs', filter: eqFilter('circle_id', circleId));
  return ref.read(programsNotifierProvider.notifier).forCircle(circleId);
}

/// Pockets sitting inside this circle — NAME AND COUNT ONLY.
///
/// CLAUDE.md rule 17: the Circle In-Charge has zero authority over pockets.
/// This exists for orientation, and the screen must not offer a drill-down.
/// RLS backs that up: `om_select_circle_ic_pocket_readonly` grants read access
/// to those members and nothing else — no insert, update or delete path exists.
///
/// ⚠️ THIS DOWNLOADED EVERY POCKET IN THE ORGANISATION to keep the handful in
/// this circle. `pocketsNotifierProvider` is the org-wide list, and watching it
/// here pulled all of them — every dashboard open — so that Dart could throw
/// most of them away. `forCircle` filters in Postgres against the index, which
/// is what the two providers directly above already do for members and
/// programmes. One shape for all three, and nothing arrives that is not shown.
@riverpod
Future<List<Pocket>> myCirclePockets(MyCirclePocketsRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final circleId = profile?.circleId;
  if (circleId == null) return const [];
  return ref.read(pocketsNotifierProvider.notifier).forCircle(circleId);
}

/// Dashboard numbers for the Circle In-Charge — one round trip, counted in
/// Postgres.
///
/// This awaited three providers in series — the whole member roster, every
/// programme this circle has ever held, and every join request — then took
/// three `.length`s off them. `circle_summary()` (102 §2) counts against an
/// index and sends three integers.
///
/// SECURITY INVOKER, so the counts are still scoped by `om_select_*`,
/// `prog_select_*` and `cjr_select_circle_ic` rather than by a filter written
/// here that could drift from them.
@riverpod
Future<CircleSummary> circleSummary(CircleSummaryRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final rows = await supabase.rpc('circle_summary');
  final r = (rows as List).cast<Map<String, dynamic>>().firstOrNull ?? const {};

  return CircleSummary(
    memberCount: (r['member_count'] as num?)?.toInt() ?? 0,
    programsThisMonth: (r['programs_this_month'] as num?)?.toInt() ?? 0,
    pendingRequests: (r['pending_requests'] as num?)?.toInt() ?? 0,
  );
}

class CircleSummary {
  final int memberCount;
  final int programsThisMonth;
  final int pendingRequests;

  const CircleSummary({
    required this.memberCount,
    required this.programsThisMonth,
    required this.pendingRequests,
  });

  bool get hasPendingRequests => pendingRequests > 0;
}

/// Circle In-Charge actions.
@riverpod
class CircleIcActions extends _$CircleIcActions {
  @override
  void build() {}

  /// Approve a join request. One RPC, one transaction (`99w` §1).
  ///
  /// ⚠️ THIS USED TO LOCK THE MEMBER OUT. It did two client writes — insert the
  /// `org_members` row, mark the request approved — and never set
  /// `profiles.circle_id`. It could not: 99 §3 revokes table-wide UPDATE on
  /// `profiles` and grants back only `(full_name, phone, avatar_url)`, because
  /// `circle_id` decides what a person can see and must not be client-writable.
  ///
  /// So an approved member kept a NULL circle. `my_circle_id()` returned
  /// nothing, their wall and programme list came back empty, and `dashboardFor`
  /// parked them on the waiting screen — which went on saying their request was
  /// pending, forever, for a request that had already been approved.
  ///
  /// The placement is privileged, so it happens where the client cannot reach,
  /// with the same authorisation `cjr_update_circle_ic` names checked inside.
  /// That also collapses the old two-write hazard into one transaction.
  Future<void> approve(JoinRequest request) async {
    await supabase
        .rpc('approve_join_request', params: {'p_request_id': request.id});
    _refresh();
  }

  Future<void> reject(JoinRequest request) async {
    await supabase
        .rpc('reject_join_request', params: {'p_request_id': request.id});
    _refresh();
  }

  /// Set or clear the CIRCLE's own picture — a monogram, a logo, whatever the
  /// In-Charge wants the circle to be known by.
  ///
  /// ⚠️ THE WRITE GOES THROUGH AN RPC, NOT A PATCH ON `circles`. That table has
  /// one UPDATE policy and it is Nazim-only (`circles_update_nazim`,
  /// 00_schema §839), so a direct update from an In-Charge fails RLS. Widening
  /// the policy is not the fix: a policy loose enough to let an In-Charge write
  /// `avatar_url` on their own row is loose enough to let them write `name` and
  /// `is_active`. `set_circle_avatar()` (126 §2) writes one column after
  /// checking one thing — that the caller is THIS circle's In-Charge, not
  /// merely an In-Charge somewhere.
  ///
  /// The upload happens first and the row second, so a failed upload leaves the
  /// old picture in place rather than a row pointing at nothing — the same
  /// order `setOwnAvatar` uses and for the same reason.
  ///
  /// ⚠️ THE OBJECT LANDS UNDER THE UPLOADER'S OWN FOLDER, NOT THE CIRCLE'S.
  /// The `avatars` bucket's write policy checks that the first path segment is
  /// `auth.uid()` (99s §3), so a circle picture lives at `<ic-uid>/<random>`.
  /// The bucket is public, so it keeps working after that person stops being
  /// the In-Charge — but the NEXT In-Charge cannot delete it, which is why the
  /// cleanup below is allowed to fail quietly.
  Future<void> setCircleAvatar(XFile? file, {String? previousUrl}) async {
    final uid = currentUserId;
    final circleId = ref.read(currentProfileProvider).valueOrNull?.circleId;
    if (uid == null || circleId == null) return;

    final url = file == null
        ? null
        : await uploadAvatar(
            userId: uid,
            bytes: await file.readAsBytes(),
            filename: file.name,
            previousUrl: previousUrl,
          );

    // Removing: drop the object too, or a "deleted" picture stays public
    // forever at a URL somebody may already have.
    if (file == null) await deleteAvatar(previousUrl);

    await supabase
        .rpc('set_circle_avatar', params: {'p_circle': circleId, 'p_url': url});

    ref.invalidate(circlesNotifierProvider);
    ref.invalidate(circleByIdProvider(circleId));
    ref.invalidate(circleBoardProvider);
  }

  /// Log a circle expense.
  ///
  /// ⚠️ CHANGED — `submitted_to_finance` is now FALSE at insert.
  ///
  /// It used to be true, on the reading that circle expenses skip the Bazm
  /// review that pocket ones need. `06_SCREENS_FINANCE.md` says otherwise:
  /// "On save: expense inserted with `expense_source = 'circle'`,
  /// `submitted_to_finance = FALSE`".
  ///
  /// Finance still sees it immediately — `exp_select_finance` (99e §6.1) hides
  /// only UNSUBMITTED POCKET expenses, which is what CLAUDE.md rule 19 actually
  /// says. So nothing is delayed by this; what changes is that the flag now
  /// means "the Bazm In-Charge passed it on" rather than "Finance may look",
  /// and it stays honest for pocket rows.
  ///
  /// The welcome side effect: `exp_update_scoped` lets an author edit their own
  /// row only while it is NOT submitted, so a Circle In-Charge can now correct
  /// a typo instead of living with it.
  Future<void> logExpense({
    required double amount,
    required String description,
    String? category,
    DateTime? date,
    String? notes,
  }) async {
    final profile = ref.read(currentProfileProvider).valueOrNull;
    if (profile == null || profile.circleId == null) return;

    await OfflineQueueService.insertOrQueue('expenses', {
      'expense_source': 'circle',
      'logged_by': profile.id,
      'circle_id': profile.circleId,
      'amount': amount,
      'description': description,
      'category': category,
      'expense_date':
          (date ?? DateTime.now()).toIso8601String().split('T').first,
      'submitted_to_finance': false,
      'notes': notes,
    });
  }

  // `postToWall` used to live here AND in pocket_ic_provider, differing only in
  // which two columns they set. Both were dead — every wall screen goes through
  // `WallActions` — and neither knew about images or `asks_rsvp`, so wiring
  // either one up again would have silently posted an invitation nobody could
  // answer. Deleted rather than updated twice.

  void _refresh() {
    ref.invalidate(circleJoinRequestsProvider);
    ref.invalidate(myCircleMembersProvider);
    ref.invalidate(circleSummaryProvider);
  }
}

/// Posts on this circle's wall.
@riverpod
Future<List<Map<String, dynamic>>> circleWall(CircleWallRef ref) async {
  final circleId = ref.watch(currentProfileProvider).valueOrNull?.circleId;
  if (circleId == null) return const [];

  // BUILD_16 §6 — new posts appear without a manual refresh.
  //
  // ⚠️ FILTERED. Unfiltered, every wall post anywhere in the organisation woke
  // this subscriber and triggered a full re-query. RLS refused the DATA, so
  // nothing leaked — but eight circles posting means eight needless refetches
  // on every device, which is exactly the kind of background churn that makes
  // an app feel slow for no visible reason.
  refreshOnChange(ref,
      table: 'wall_posts',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'circle_id',
        value: circleId,
      ));

  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url), '
          'programs(name, held_on), circles(name, avatar_url), '
          'pockets(name, avatar_url)')
      .eq('wall_type', 'circle')
      // ⚠️ THIS FILTER WAS MISSING, AND ONLY RLS WAS HIDING IT.
      //
      // The realtime subscription above has always been scoped to this
      // circle; the QUERY was not. For a Circle In-Charge that made no
      // difference — `wall_select_circle` narrows them to their own circle
      // anyway — so the bug was invisible for as long as only an In-Charge
      // called this. It stops being invisible the moment a privileged
      // caller does: `wall_select_circle` leads with `is_nazim()`, so a
      // Nazim reading this provider would have got every circle's posts
      // interleaved into one wall, newest first, with nothing to say which
      // circle each belonged to.
      //
      // A query that depends on RLS for its CORRECTNESS rather than its
      // security is one role change away from being wrong.
      .eq('circle_id', circleId)
      .order('created_at', ascending: false)
      // Ledger, not roster — bounded so it cannot silently truncate at 1000.
      .limit(kPageSize);
  return (data as List).cast<Map<String, dynamic>>();
}

/// The signed-in member's OWN join request, if they have one.
///
/// The member side of `circle_join_requests`. It exists so the member dashboard
/// can say where a request stands instead of parking the person on a dead-end
/// waiting screen — see MembershipBanner and `dashboardFor`.
///
/// No status filter: a rejected request is exactly the case worth showing, and
/// filtering it out here is how someone ends up staring at "pending" forever.
/// Newest first, because re-applying after a rejection creates a second row and
/// the latest one is the live answer.
///
/// Returns null when they have never asked — a genuinely different state from
/// "asked and waiting", and the banner words them differently.
@riverpod
Future<JoinRequest?> myJoinRequest(MyJoinRequestRef ref) async {
  final uid = currentUserId;
  if (uid == null) return null;

  final rows = await supabase
      .from('circle_join_requests')
      .select()
      .eq('requester_id', uid)
      .order('created_at', ascending: false)
      .limit(1);

  if (rows.isEmpty) return null;

  // `fromJson` expects the joined `profiles` shape the In-Charge query selects;
  // this one does not join, and does not need to — the requester is the person
  // reading the screen.
  final r = rows.first;
  return JoinRequest(
    id: r['id'] as String,
    requesterId: r['requester_id'] as String,
    requesterName: '',
    circleId: r['circle_id'] as String,
    status: r['status'] as String,
    createdAt: DateTime.parse(r['created_at'] as String),
  );
}
