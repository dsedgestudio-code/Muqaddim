import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import '../models/profile.dart';
import '../models/rudad_report.dart';
import '../models/waiting_member.dart';
import '../core/provider_cache.dart';

part 'nazim_provider.g.dart';

/// A Rufqa plus the circle they came from, for the Nazim's list.
class RoofkaEntry {
  final Profile profile;

  /// Circle the person belongs to. Null when they belong to none yet.
  final String? circleName;

  /// Pocket, when the responsibility is pocket-scoped.
  final String? pocketName;

  const RoofkaEntry({
    required this.profile,
    this.circleName,
    this.pocketName,
  });

  /// What they do. Empty when promoted but not yet given anything.
  List<String> get responsibilities => [
        if (profile.isCircleIncharge) 'Circle In-Charge',
        if (profile.isBazmIncharge) 'Bazm In-Charge',
        if (profile.isPocketIncharge) 'Pocket In-Charge',
        if (profile.isFinanceRoofka) 'Finance',
        if (profile.isLibraryRoofka) 'Library',
      ];

  bool get isUnassigned => responsibilities.isEmpty;

  /// Where they sit — the pocket if pocket-scoped, otherwise the circle.
  String get scopeLabel => pocketName ?? circleName ?? 'No circle';
}

/// The Nazim's Rufqa list — PROMOTED people only.
///
/// Deliberately excludes `role = 'member'`. An unpromoted member belongs to
/// their circle and is managed from the circle drill-down; they appear here
/// only once the Nazim promotes them. That is the whole point of the three
/// ranks — see [Profile.role].
///
/// Each entry carries its circle (and pocket where relevant) so the list reads
/// "who, where, doing what" without a second lookup.
@riverpod
Future<List<RoofkaEntry>> roofkaList(RoofkaListRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  // ⚠️ THE NAMES COME BACK WITH THE ROW. This used to fetch every circle and
  // every pocket in the organisation as two further round trips, then walk both
  // lists linearly per profile to resolve two strings — an O(n·m) scan in Dart
  // to do a join the database does for free.
  //
  // `profiles.circle_id` and `profiles.pocket_id` are real foreign keys, so
  // PostgREST resolves both embeds. One query, one pass.
  final data = await supabase
      .from('profiles')
      .select('*, circles(name), pockets(name)')
      .eq('role', 'roofka')
      .order('full_name');

  return [
    for (final row in (data as List).cast<Map<String, dynamic>>())
      RoofkaEntry(
        profile: Profile.fromJson(row),
        circleName: (row['circles'] as Map?)?['name'] as String?,
        pocketName: (row['pockets'] as Map?)?['name'] as String?,
      ),
  ];
}

/// Nazim CRUD over Rufqa profiles.
///
/// ⚠️ WHAT THE DATABASE ACTUALLY PERMITS — this is narrower than "CRUD", by
/// design, and the limits are not enforceable from here:
///
///   CREATE — impossible from the client. A profile row is created by the
///     `handle_new_user()` trigger when an account signs up. There is no INSERT
///     policy on `profiles`, so people join by registering, and the Nazim then
///     assigns them a role.
///
///   READ   — [roofkaList].
///
///   UPDATE — full_name and phone only. Every privilege field (role, the
///     In-Charge flags, department, circle_id, pocket_id, handover_until) is
///     unwritable even for the Nazim; those go through `assign_role()`
///     (CLAUDE.md rule 10).
///
///   DELETE — no policy exists, so it is denied. That is deliberate: deleting a
///     profile would leave its `auth.users` row orphaned, which is exactly the
///     state that broke this project once already. Removing someone means
///     deleting the auth account, which needs the admin API and a service_role
///     key — a server-side job, never the client's.
@riverpod
class ProfileAdmin extends _$ProfileAdmin {
  @override
  void build() {}

  /// Correct someone's name or phone. Nothing else is writable.
  Future<void> updateDetails({
    required String profileId,
    String? fullName,
    String? phone,
  }) async {
    final patch = <String, dynamic>{
      if (fullName != null) 'full_name': fullName.trim(),
      if (phone != null) 'phone': phone.trim().isEmpty ? null : phone.trim(),
    };
    if (patch.isEmpty) return;

    await supabase.from('profiles').update(patch).eq('id', profileId);
    ref.invalidate(roofkaListProvider);
    ref.invalidate(allProfilesProvider);
  }

  /// Strip every responsibility, leaving them a Rufqa with nothing assigned.
  ///
  /// Goes through `assign_role()` like any other role change — there is no
  /// other path the database accepts.
  /// ⚠️ `'member'`, NOT `'roofka'`. This sent `'roofka'` and `assign_role`
  /// raises `Unknown role: roofka` on it — the RPC's whitelist is
  /// circle_incharge / bazm_incharge / pocket_incharge / finance / library /
  /// member, and rank is not its business at all. `set_member_rank` owns rank;
  /// this owns responsibility.
  ///
  /// `'member'` is the branch that clears every responsibility WITHOUT touching
  /// `role`, which is exactly "stays a Rufqa, holds nothing" — it is the only
  /// value that skips the "promote to Roufka first" guard for that reason.
  ///
  /// The screen offers this to the Nazim, so it threw every time it was used.
  Future<void> clearRole(String profileId) async {
    await supabase.rpc('assign_role', params: {
      'p_profile_id': profileId,
      'p_new_role': 'member',
      'p_circle_id': null,
      'p_pocket_id': null,
    });
    _refresh();
  }

  /// Promote a circle member to Rufqa.
  ///
  /// This is how someone ENTERS the Nazim's list. Until it happens they are a
  /// `member`, visible only inside their circle.
  Future<void> promoteToRoofka(String profileId) =>
      _setRank(profileId, 'roofka');

  /// Return a Rufqa to plain member.
  ///
  /// The RPC also clears every responsibility — someone who is no longer a
  /// Rufqa cannot remain a Circle In-Charge.
  Future<void> demoteToMember(String profileId) =>
      _setRank(profileId, 'member');

  Future<void> _setRank(String profileId, String rank) async {
    await supabase.rpc('set_member_rank', params: {
      'p_profile_id': profileId,
      'p_rank': rank,
    });
    _refresh();
  }

  /// Deactivate or restore an account.
  ///
  /// Replaces deletion: the auth account survives, so nothing is orphaned, and
  /// every `is_*()` check in the database requires `is_active` — so an
  /// inactive profile loses its powers the moment this returns.
  Future<void> setActive(String profileId, bool isActive) async {
    await supabase.rpc('set_profile_active', params: {
      'p_profile_id': profileId,
      'p_active': isActive,
    });
    _refresh();
  }

  /// Take a waiting person into the circle they asked for.
  ///
  /// ── ⚠️ THE OWNER'S ONE DOOR, 2026-09-12 ─────────────────────────────────
  /// Accepting somebody into a circle is the In-Charge's job and stays so.
  /// This exists for the case where there is no In-Charge to do it — a new
  /// halqa, where nobody can be placed because placing needs an In-Charge and
  /// appointing one needs somebody placed.
  ///
  /// ⚠️ IT LIVES HERE, NOT ON `CircleIcActions`. That notifier's `approve`
  /// takes a whole `JoinRequest` — a row out of a table the Nazim cannot read
  /// — and refreshes the In-Charge's own screens. This takes the single id
  /// `waiting_members()` hands back and refreshes his.
  ///
  /// ⚠️ AND THERE IS NO `reject` BESIDE IT, DELIBERATELY. Turning somebody
  /// away is a judgement about a person and belongs to the In-Charge who knows
  /// them. Adding one here would undo a decision rather than extend one.
  ///
  /// Authorisation is `approve_join_request`'s, unchanged: it has always
  /// admitted `is_nazim_of(...)` as well as the circle's In-Charge, so nothing
  /// is widened by calling it.
  Future<void> acceptWaitingMember(String requestId) async {
    await supabase
        .rpc('approve_join_request', params: {'p_request_id': requestId});
    ref.invalidate(waitingMembersProvider);
    _refresh();
  }

  void _refresh() {
    ref.invalidate(roofkaListProvider);
    ref.invalidate(allProfilesProvider);
    ref.invalidate(nazimSummaryProvider);
  }
}

/// Who runs one pocket.
///
/// The Nazim's pocket screen used to read `allProfiles` — EVERY profile in the
/// organisation — and then scan the list in Dart for the one person whose
/// `pocket_id` matched. That is a whole-directory download to answer a question
/// with a single row in it, and it grows with the organisation while the answer
/// stays one row.
///
/// `uniq_one_pocket_incharge_per_pocket` (99 §5) makes at most one row
/// possible, so `maybeSingle` is exact rather than optimistic.
@riverpod
Future<Profile?> pocketIncharge(PocketInchargeRef ref, String pocketId) async {
  final data = await supabase
      .from('profiles')
      .select('*')
      .eq('pocket_id', pocketId)
      .eq('is_pocket_incharge', true)
      .maybeSingle();

  return data == null ? null : Profile.fromJson(data);
}

/// Every profile the Nazim can see, unfiltered — for the role-assignment
/// picker, which must be able to reach someone who holds nothing yet.
@riverpod
Future<List<Profile>> allProfiles(AllProfilesRef ref) async {
  final data = await supabase.from('profiles').select('*').order('full_name');
  return (data as List)
      .map((e) => Profile.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Everyone assigned to one circle, both ranks.
///
/// The circle drill-down splits these into Rufqa (promoted) and members (the
/// promotion pool). Unpromoted members exist ONLY here — they never reach the
/// Nazim's Rufqa list until promoted.
@riverpod
Future<List<Profile>> circleProfiles(
    CircleProfilesRef ref, String circleId) async {
  final data = await supabase
      .from('profiles')
      .select('*')
      .eq('circle_id', circleId)
      .neq('role', 'nazim')
      .order('full_name');

  return (data as List)
      .map((e) => Profile.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// This month's reports, asked for as this month's reports.
///
/// Drives the red "OVERDUE RUDAD" section and the recent-activity list. A
/// report counts as filed once it leaves draft — a draft is not a submission.
///
/// It used to await `rudadNotifierProvider` — EVERY Rudad ever filed, with
/// three embeds — and then keep the dozen rows for the current month. That is
/// an unbounded ledger download to render six activity rows, and it would have
/// crossed PostgREST's silent 1000-row cap in a few years, at which point the
/// oldest reports would start vanishing with no error anywhere.
///
/// Two integers in a WHERE clause instead. `idx_rudad_period` (102 §3b) covers
/// it.
@riverpod
Future<List<RudadReport>> currentMonthRudad(CurrentMonthRudadRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final now = DateTime.now();

  final data = await supabase
      .from('rudad_reports')
      .select('*, profiles(full_name), circles(name), pockets(name)')
      .eq('month', now.month)
      .eq('year', now.year)
      .order('submitted_at', ascending: false);

  return (data as List)
      .map((e) => RudadReport.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Everything the cockpit grid needs, in one place.
@riverpod

/// ⚠️ ONE ROUND TRIP. THIS WAS THE LAG.
///
/// It awaited SEVEN providers in series, and each one is a whole table: every
/// circle, every pocket, EVERY org_member, twelve months of programmes, every
/// Rufqa, the carry-forward chain, and every Rudad ever filed — then filtered
/// them in Dart to produce seven integers.
///
/// Seven sequential round trips and megabytes of JSON decoded on the main
/// isolate, for numbers Postgres can count against an index without sending a
/// single row anywhere. `nazim_summary()` (102 §1) returns them as one row of
/// about two hundred bytes.
///
/// The RPC is SECURITY INVOKER, so every count still runs under the caller's
/// own RLS and reports exactly what this person may see.
Future<NazimSummary> nazimSummary(NazimSummaryRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final rows = await supabase.rpc('nazim_summary');
  final r = (rows as List).cast<Map<String, dynamic>>().firstOrNull ?? const {};

  final expected = (r['expected_rudad'] as num?)?.toInt() ?? 0;
  final filed = (r['filed_rudad'] as num?)?.toInt() ?? 0;

  return NazimSummary(
    circleCount: (r['circle_count'] as num?)?.toInt() ?? 0,
    pocketCount: (r['pocket_count'] as num?)?.toInt() ?? 0,
    memberCount: (r['member_count'] as num?)?.toInt() ?? 0,
    roofkaCount: (r['roofka_count'] as num?)?.toInt() ?? 0,
    programsThisMonth: (r['programs_this_month'] as num?)?.toInt() ?? 0,
    pendingRudad: (expected - filed).clamp(0, expected),
    financeBalance: (r['finance_balance'] as num?)?.toDouble() ?? 0,
  );
}

class NazimSummary {
  final int circleCount;
  final int pocketCount;
  final int memberCount;
  final int roofkaCount;
  final int programsThisMonth;
  final int pendingRudad;
  final double financeBalance;

  const NazimSummary({
    required this.circleCount,
    required this.pocketCount,
    required this.memberCount,
    required this.roofkaCount,
    required this.programsThisMonth,
    required this.pendingRudad,
    required this.financeBalance,
  });

  bool get hasOverdueRudad => pendingRudad > 0;
}

/// Role changes.
///
/// ⚠️ ALWAYS through the `assign_role()` RPC, never a direct profile update
/// (CLAUDE.md rule 10). The database enforces this independently: UPDATE on
/// `profiles` is granted only on full_name and phone, and a trigger rejects any
/// privilege change that did not come from this function. A direct write here
/// would not merely be wrong style — it would fail.
@riverpod
class RoleAssignment extends _$RoleAssignment {
  @override
  void build() {}

  /// Assigns [newRole] to [profileId].
  ///
  /// The RPC is atomic: it demotes the outgoing holder and promotes the new one
  /// in a single transaction, with row locks, so the role is never held by two
  /// people or by nobody. The outgoing holder's handover window is stamped from
  /// the DATABASE clock, not the device's.
  ///
  /// ⚠️ SEVEN DAYS HERE, AND THAT IS NOT THE 24-HOUR RULE. The 24 hours belongs
  /// to `hand_over_seat` — the NAZIM's seat changing hands. This window is the
  /// separate one an In-Charge gets when somebody replaces him, and it is seven
  /// days. Owner's clarification, 2026-09-08; an earlier reading of this comment
  /// conflated the two and briefly changed the database to match.
  ///
  /// ⚠️ AND THE WINDOW GRANTS NOTHING YET. `is_in_handover()` exists for
  /// policies that need handover semantics, and no policy calls it — the
  /// In-Charge flags are cleared immediately, so the outgoing holder loses
  /// access at once. The stamp drives one "Handover" badge and nothing else.
  /// The owner wants it to keep READ access for the window; that is not built.
  ///
  /// Valid roles: circle_incharge, bazm_incharge, pocket_incharge, finance,
  /// library, member. Anything else is rejected server-side.
  /// ⚠️ THIS LIST SAID `roofka` AND THE RPC HAS NEVER ACCEPTED IT. A caller
  /// trusted the comment over the function and shipped a button that threw.
  /// `roofka` is a RANK and belongs to `set_member_rank`; this call assigns
  /// RESPONSIBILITY, and `member` is how you assign none.
  /// ⚠️ [bazmId] IS REQUIRED FOR `bazm_incharge` SINCE PATCH 131, AND THE
  /// FOUR-ARGUMENT RPC NO LONGER EXISTS. `assign_role` was replaced by a
  /// five-argument version and the old signature DROPPED rather than left
  /// beside it — Postgres would have kept both as overloads, and a caller
  /// still passing four would silently have got the old behaviour, which
  /// demoted EVERY Bazm In-Charge in the organisation whenever one was
  /// appointed. Correct while the schema allowed only one; a coup once patch
  /// 130 made several Bazms possible.
  ///
  /// Passing no bazm for a `bazm_incharge` now raises server-side, and that is
  /// deliberate: the appointment would otherwise succeed and leave the person
  /// seeing nothing, because every Bazm-scoped policy keys on
  /// `bazm_id = my_bazm_id()`.
  Future<void> assign({
    required String profileId,
    required String newRole,
    String? circleId,
    String? pocketId,
    String? bazmId,
  }) async {
    await supabase.rpc('assign_role', params: {
      'p_profile_id': profileId,
      'p_new_role': newRole,
      'p_circle_id': circleId,
      'p_pocket_id': pocketId,
      'p_bazm_id': bazmId,
    });

    ref.invalidate(roofkaListProvider);
    ref.invalidate(allProfilesProvider);
    ref.invalidate(nazimSummaryProvider);
  }
}

/// The people standing outside: registered, in this halqa, in nothing yet.
///
/// ── ⚠️ THIS EXISTS TO BREAK A DEADLOCK, NOT TO LIST PEOPLE ────────────────
/// [roofkaList] is `profiles WHERE role = 'roofka'`, and it is the only list of
/// people the Nazim has. Somebody who registered this morning is `member`, so
/// he appears in nothing — and a Circle In-Charge can only be appointed from
/// somebody the Nazim can find. On a brand-new halqa with no In-Charge alive
/// that is a closed loop: nobody can be placed, because placing requires an
/// In-Charge, and appointing one requires somebody placed.
///
/// The database was never the obstacle — `choose_halqa`, `set_member_rank` and
/// `assign_role` all work on an unplaced person, rehearsed end to end in patch
/// 187. The obstacle was that no screen showed them.
///
/// ⚠️ AND IT IS NOT A JOIN-REQUEST QUEUE. `waiting_members()` returns no
/// request id, so there is nothing here to accept anybody with; the Nazim still
/// cannot read `circle_join_requests` at all. Accepting into a circle remains
/// the In-Charge's, which is CLAUDE.md's rule and is enforced by RLS rather
/// than by this provider's good manners.
@riverpod
Future<List<WaitingMember>> waitingMembers(WaitingMembersRef ref) async {
  cacheFor(ref);
  final rows = await supabase.rpc('waiting_members');
  return ((rows as List?) ?? const [])
      .map((e) => WaitingMember.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
}
