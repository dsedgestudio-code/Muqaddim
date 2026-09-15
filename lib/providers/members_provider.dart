import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/paged.dart';
import '../core/realtime.dart';
import '../core/supabase_service.dart';
import '../models/org_member.dart';
import 'realtime_scope.dart';

part 'members_provider.g.dart';

/// Org members, scoped automatically by RLS.
///
/// ⚠️ CORRECTED FROM BUILD_03. The spec queries:
///
///     .from('org_members')
///     .select('*, member_engagement!left(streak, longest_streak, last_attended)')
///
/// That fails outright. `member_engagement` is polymorphic on
/// (entity_type, entity_id) so it has NO foreign key to `org_members`, and
/// PostgREST refuses to embed without one:
///
///     PGRST200 — Could not find a relationship between 'org_members' and
///                'member_engagement' in the schema 'public'
///
/// `org_members_view` does that join in SQL and exposes flat `streak`,
/// `longest_streak`, `last_attended` columns, which is exactly what
/// [OrgMember.fromJson] reads — so no post-processing is needed either.
///
/// The view also omits `dormant_password`, so `select('*')` is safe here.
/// Against the raw table it would not be: SELECT on that column is revoked
/// from client roles, and `*` would fail with "permission denied for column".
@riverpod
class MembersNotifier extends _$MembersNotifier {
  @override
  Future<List<OrgMember>> build() async {
    // BUILD_18 items 1 and 6 — "have to reopen the app to add a new member".
    //
    // ⚠️ THE WRITE METHODS BELOW CALL `ref.invalidateSelf()` AND THAT WAS
    // NEVER ENOUGH. It refreshes this notifier, which no screen watches: the
    // rosters people look at are `myPocketMembers`, `myPocketMemberList`,
    // `myCircleMembers`, `orgMemberForProfile` and `circleRosterCount`, five
    // separate providers that were never told. Rather than make every writer
    // maintain a list of five names — a list that is wrong the moment a sixth
    // provider is added — each of them now watches the table itself.
    //
    // Unfiltered here because this notifier is the org-wide list and has no
    // scope to filter by. `org_members` changes a few times a week, not a few
    // times a minute, so the cost that made `wall_posts` need a filter does
    // not apply.
    refreshOnMyHalqaChange(ref, table: 'org_members');

    final data = await supabase
        .from('org_members_view')
        .select('*')
        .eq('is_active', true)
        .order('full_name');

    return (data as List)
        .map((e) => OrgMember.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Members of one pocket. RLS still applies on top of this filter — a Pocket
  /// In-Charge asking for another pocket's id simply gets nothing back.
  Future<List<OrgMember>> forPocket(String pocketId) async {
    final data = await supabase
        .from('org_members_view')
        .select('*')
        .eq('pocket_id', pocketId)
        .eq('is_active', true)
        .order('full_name');
    return (data as List)
        .map((e) => OrgMember.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Members of one circle.
  Future<List<OrgMember>> forCircle(String circleId) async {
    final data = await supabase
        .from('org_members_view')
        .select('*')
        .eq('circle_id', circleId)
        .eq('is_active', true)
        .order('full_name');
    return (data as List)
        .map((e) => OrgMember.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Add a pocket member.
  ///
  /// [profileId] is deliberately optional: pocket members often have no app
  /// account at all (CLAUDE.md rule 20), and that is the normal case, not an
  /// error state.
  ///
  /// Writes go to the TABLE, not the view. `om_insert_scoped` enforces that a
  /// Pocket In-Charge may only write their own pocket, so a forged `pocketId`
  /// is rejected by the database rather than by this method.
  /// [dormantEmail] reserves an address for a future Supabase Auth invitation.
  /// No password is ever written: `dormant_password` stays null, because a
  /// recoverable credential in an application table is a credential at rest
  /// with none of `auth.users`' protections.
  /// [rank] is the Jamiat rank the Rudad counts by — 'shaheen' or 'member'
  /// for a pocket. Defaults to 'member', which is what the column defaults to
  /// and keeps the report's counts conservative.
  Future<void> addPocketMember({
    required String pocketId,
    required String fullName,
    String rank = 'member',
    String? phone,
    String? address,
    String? profileId,
    String? notes,
    String? dormantEmail,
  }) async {
    await supabase.from('org_members').insert({
      'pocket_id': pocketId,
      'member_type': 'pocket',
      'rank': rank,
      'full_name': fullName,
      'phone': phone,
      'address': address,
      'profile_id': profileId,
      'notes': notes,
      if (dormantEmail != null) 'dormant_email': dormantEmail,
    });
    ref.invalidateSelf();
  }

  /// Add a circle member. Circle members always have an app account — they
  /// self-registered through the join-request flow.
  /// [rank] for a circle is 'rufaqa' or 'karkunan'; the circle Rudad counts
  /// both separately.
  Future<void> addCircleMember({
    required String circleId,
    required String fullName,
    required String profileId,
    String rank = 'member',
    String? phone,
    String? address,
  }) async {
    await supabase.from('org_members').insert({
      'circle_id': circleId,
      'member_type': 'circle',
      'rank': rank,
      'full_name': fullName,
      'profile_id': profileId,
      'phone': phone,
      'address': address,
    });
    ref.invalidateSelf();
  }

  Future<void> updateMember(String id, Map<String, dynamic> patch) async {
    await supabase.from('org_members').update(patch).eq('id', id);
    ref.invalidateSelf();
  }

  /// Deactivate rather than delete, so attendance history stays intact.
  Future<void> deactivate(String id) async {
    await supabase
        .from('org_members')
        .update({'is_active': false}).eq('id', id);
    ref.invalidateSelf();
  }
}

/// Members of the pocket the signed-in user runs.
@riverpod
Future<List<OrgMember>> myPocketMembers(
    MyPocketMembersRef ref, String? pocketId) async {
  if (pocketId == null) return const [];
  refreshOnChange(ref,
      table: 'org_members', filter: eqFilter('pocket_id', pocketId));
  return ref.read(membersNotifierProvider.notifier).forPocket(pocketId);
}

/// One member's recent attendance, newest first.
///
/// Powers the history block on the member detail screen. Bounded to a page —
/// `attendance_records` is a ledger that grows with every programme forever,
/// and nobody scrolls two years back to check whether someone came.
///
/// The join reaches through to `programs` for the name and date, because a
/// list of programme ids tells a reader nothing.
@riverpod
Future<List<({String programName, DateTime heldOn})>> memberAttendance(
  MemberAttendanceRef ref,
  String entityId, {
  String entityType = 'org_member',
}) async {
  final data = await supabase
      .from('attendance_records')
      .select('programs(name, held_on)')
      .eq('entity_type', entityType)
      .eq('entity_id', entityId)
      .limit(kPageSize);

  final rows = (data as List).cast<Map<String, dynamic>>();

  final out = <({String programName, DateTime heldOn})>[];
  for (final row in rows) {
    final p = row['programs'] as Map<String, dynamic>?;
    // A deleted programme leaves its attendance rows behind; skip rather than
    // render a blank line.
    if (p == null) continue;
    out.add((
      programName: p['name'] as String? ?? 'Programme',
      heldOn: DateTime.parse(p['held_on'] as String),
    ));
  }

  // Ordered here rather than in SQL: PostgREST cannot ORDER BY a column of an
  // embedded table, and the page is 50 rows.
  out.sort((a, b) => b.heldOn.compareTo(a.heldOn));
  return out;
}

/// How many people are on one circle's roster, accounts or not.
///
/// A COUNT, not the rows. The Nazim's circle screen needs one integer to
/// explain why its own list is shorter than the In-Charge's — pulling the
/// roster to take `.length` would be the pattern the whole department sweep
/// exists to remove.
///
/// `head: true` sends no body at all; PostgREST answers in the `content-range`
/// header, which `.count()` reads.
@riverpod
Future<int> circleRosterCount(CircleRosterCountRef ref, String circleId) async {
  refreshOnChange(ref,
      table: 'org_members', filter: eqFilter('circle_id', circleId));
  final res = await supabase
      .from('org_members_view')
      .select('id')
      .eq('circle_id', circleId)
      .eq('member_type', 'circle')
      .eq('is_active', true)
      .count(CountOption.exact);
  return res.count;
}

/// The same count for a pocket — SUGGESTIONS S5.1.
///
/// Mirrors [circleRosterCount] exactly, including `head`-style counting, so the
/// wall composer can say how many people a post is about to reach without
/// pulling a roster to measure it.
@riverpod
Future<int> pocketRosterCount(PocketRosterCountRef ref, String pocketId) async {
  refreshOnChange(ref,
      table: 'org_members', filter: eqFilter('pocket_id', pocketId));
  final res = await supabase
      .from('org_members_view')
      .select('id')
      .eq('pocket_id', pocketId)
      .eq('member_type', 'pocket')
      .eq('is_active', true)
      .count(CountOption.exact);
  return res.count;
}

/// The roster row behind one profile, or null when there is none.
///
/// ⚠️ NULL IS A REAL STATE, NOT AN ERROR. Promotion writes to `profiles`; it
/// does not put anybody on a roster. So a Rufqa can hold a responsibility,
/// appear in the Nazim's list, and have no `org_members` row at all — no
/// attendance, no streak, nothing to show. The screen says so rather than
/// rendering an empty person.
///
/// One row, asked for as one row. `org_members_view` so the streak and the
/// live profile name come with it (`104`).
@riverpod
Future<OrgMember?> orgMemberForProfile(
    OrgMemberForProfileRef ref, String profileId) async {
  refreshOnChange(ref,
      table: 'org_members', filter: eqFilter('profile_id', profileId));
  final data = await supabase
      .from('org_members_view')
      .select('*')
      .eq('profile_id', profileId)
      .maybeSingle();
  return data == null ? null : OrgMember.fromJson(data);
}
