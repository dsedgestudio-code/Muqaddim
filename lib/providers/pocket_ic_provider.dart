import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/storage.dart';

import '../core/paged.dart';
import '../core/offline_queue_service.dart';
import '../core/realtime.dart';
import '../core/supabase_service.dart';
import '../models/expense.dart';
import '../models/org_member.dart';
import '../models/pocket.dart';
import '../models/program.dart';
import 'auth_provider.dart';
import 'leaderboard_provider.dart';
import 'members_provider.dart';
import 'pockets_provider.dart';
import 'programs_provider.dart';
import '../core/provider_cache.dart';

part 'pocket_ic_provider.g.dart';

/// Everything the Pocket In-Charge sees and does.
///
/// The boundary is narrow and worth stating: ONE pocket. Not the circle it sits
/// in, not the other pockets, not Finance. `my_pocket_id()` appears in every
/// relevant policy, so a Pocket In-Charge asking for another pocket's rows gets
/// an empty list rather than an error — which is why nothing here re-filters in
/// Dart. Doing so would put the rule in a second place where it can drift.
///
/// Two things the spec asks for that are NOT here:
///  * Offline queueing. BUILD_09 says attendance and programs save to Hive
///    first (CLAUDE.md rule 13). The queue itself is BUILD_15 — these are the
///    direct writes it will wrap, and the call sites are already the only two
///    places that need wrapping.
///  * Any path to Finance. Pocket expenses insert with
///    `submitted_to_finance = FALSE` and stay there until the Bazm In-Charge
///    forwards them (rule 19).

/// The pocket this person runs, or null if they run none.
@riverpod
Future<Pocket?> myPocket(MyPocketRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final pocketId = ref.watch(currentProfileProvider).valueOrNull?.pocketId;
  if (pocketId == null) return null;

  // ⚠️ WAS THE WHOLE POCKET LIST, SCANNED IN DART FOR ONE ROW BY PRIMARY KEY.
  //
  // It also inherited a behaviour nobody chose: `pocketsNotifier` filters out
  // retired pockets, so an In-Charge whose pocket had been retired got null
  // and an empty dashboard. `pocketById` resolves it either way and the
  // screens can say "retired" instead of showing nothing and explaining
  // nothing.
  return ref.watch(pocketByIdProvider(pocketId).future);
}

/// Members of this person's pocket.
@riverpod
Future<List<OrgMember>> myPocketMemberList(MyPocketMemberListRef ref) async {
  final pocketId = ref.watch(currentProfileProvider).valueOrNull?.pocketId;
  if (pocketId == null) return const [];
  // BUILD_18 item 1 — the roster the Pocket In-Charge adds people to.
  refreshOnChange(ref,
      table: 'org_members', filter: eqFilter('pocket_id', pocketId));
  return ref.read(membersNotifierProvider.notifier).forPocket(pocketId);
}

/// Programs logged for this pocket, newest first.
@riverpod
Future<List<Program>> myPocketPrograms(MyPocketProgramsRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final pocketId = ref.watch(currentProfileProvider).valueOrNull?.pocketId;
  if (pocketId == null) return const [];
  refreshOnChange(ref,
      table: 'programs', filter: eqFilter('pocket_id', pocketId));
  return ref.read(programsNotifierProvider.notifier).forPocket(pocketId);
}

/// Expenses this pocket has logged.
///
/// Shows both states deliberately: still awaiting the Bazm In-Charge's review,
/// and already forwarded. The Pocket In-Charge cannot send one to Finance, so
/// seeing where each stands is the only visibility they get.
@riverpod
Future<List<Expense>> myPocketExpenses(MyPocketExpensesRef ref) async {
  final pocketId = ref.watch(currentProfileProvider).valueOrNull?.pocketId;
  if (pocketId == null) return const [];

  final data = await supabase
      .from('expenses')
      // FK hint required — two profile FKs on `expenses`. Without it this
      // query fails outright and the Pocket In-Charge's expense list shows
      // "That did not load". See expense_admin_provider.
      .select('*, profiles!expenses_logged_by_fkey(full_name)')
      .eq('pocket_id', pocketId)
      // ponytail: all-time and unpaged, so PostgREST's silent 1000-row cap is
      // the real ceiling. Left alone because both consumers need the WHOLE
      // list, not a page — pocket_expenses_screen exports it to CSV and
      // pocket_more_screen counts the unsubmitted ones off it. Paging this
      // means giving those two a server-side count and a scoped export first.
      .order('expense_date', ascending: false);
  return (data as List)
      .map((e) => Expense.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// This pocket's wall.
@riverpod
Future<List<Map<String, dynamic>>> myPocketWall(MyPocketWallRef ref) async {
  final pocketId = ref.watch(currentProfileProvider).valueOrNull?.pocketId;
  if (pocketId == null) return const [];

  // BUILD_16 §6 — new posts appear without a manual refresh. Filtered to this
  // pocket: unfiltered, every wall post in the organisation woke this
  // subscriber and forced a re-query it would then throw away.
  refreshOnChange(ref,
      table: 'wall_posts',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'pocket_id',
        value: pocketId,
      ));

  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url), '
          'programs(name, held_on), circles(name, avatar_url), '
          'pockets(name, avatar_url)')
      .eq('wall_type', 'pocket')
      .eq('pocket_id', pocketId)
      .order('created_at', ascending: false)
      // Ledger, not roster — bounded so it cannot silently truncate at 1000.
      .limit(kPageSize);
  return (data as List).cast<Map<String, dynamic>>();
}

/// Who was marked present at one program.
///
/// Returned as a set of `entity_id`, which is what the attendance screen
/// toggles against. Pocket members are `org_members`, so `entity_type` is
/// always 'org_member' here — the polymorphic pair also covers profiles, but a
/// pocket roster has none.
@riverpod
Future<Set<String>> programAttendance(
    ProgramAttendanceRef ref, String programId) async {
  final data = await supabase
      .from('attendance_records')
      .select('entity_id')
      .eq('program_id', programId)
      .eq('entity_type', 'org_member');

  return (data as List)
      .map((e) => (e as Map<String, dynamic>)['entity_id'] as String)
      .toSet();
}

/// Dashboard numbers.
@riverpod

/// One round trip. This awaited the whole roster and every programme the pocket
/// has ever held, to produce two counts and the newest row.
Future<PocketSummary> pocketSummary(PocketSummaryRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final rows = await supabase.rpc('pocket_summary');
  final r = (rows as List).cast<Map<String, dynamic>>().firstOrNull ?? const {};

  final lastId = r['last_program_id'] as String?;

  return PocketSummary(
    memberCount: (r['member_count'] as num?)?.toInt() ?? 0,
    programsThisMonth: (r['programs_this_month'] as num?)?.toInt() ?? 0,
    lastProgram: lastId == null
        ? null
        : (
            id: lastId,
            name: r['last_program_name'] as String? ?? 'Programme',
            heldOn: DateTime.parse(r['last_program_on'] as String),
          ),
  );
}

class PocketSummary {
  final int memberCount;
  final int programsThisMonth;

  /// Newest programme, or null if none was ever logged. The dashboard's absent
  /// list is computed against this one.
  ///
  /// Three fields rather than a whole [Program]: the only things anybody asks
  /// of it are its id, its name and its date, and returning a full row would
  /// mean the summary carrying columns nothing reads.
  final ({String id, String name, DateTime heldOn})? lastProgram;

  const PocketSummary({
    required this.memberCount,
    required this.programsThisMonth,
    this.lastProgram,
  });

  bool get hasLoggedAnything => lastProgram != null;
}

/// Members who missed the most recent program — the follow-up list.
///
/// Empty when no program has been logged yet: nobody can be absent from an
/// event that never happened, and showing the whole roster as "absent" on day
/// one would be a screen full of false alarms.
@riverpod
Future<List<OrgMember>> absentFromLastProgram(
    AbsentFromLastProgramRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  // The summary has to land first — it names the programme the other two are
  // about. After that the roster and the marks have nothing to do with each
  // other, so they go together: two round trips rather than three.
  final summary = await ref.watch(pocketSummaryProvider.future);
  final last = summary.lastProgram;
  if (last == null) return const [];

  final (members, present) = await (
    ref.watch(myPocketMemberListProvider.future),
    ref.watch(programAttendanceProvider(last.id).future),
  ).wait;

  // ⚠️ NOBODY CAN MISS A PROGRAMME HELD BEFORE THEY JOINED. BUILD_18 item 3.
  //
  // This was the roster minus whoever was marked, with no regard for when the
  // member arrived — so somebody added today appeared on the follow-up list for
  // last week's programme. A chase list with people on it who could not
  // possibly have come is a chase list the In-Charge stops trusting.
  //
  // A null `joinedDate` is treated as "has always been here", which is the
  // conservative direction: it keeps a long-standing member with a missing date
  // on the list rather than quietly excusing them.
  return members
      .where((m) =>
          !present.contains(m.id) &&
          (m.joinedDate == null || !m.joinedDate!.isAfter(last.heldOn)))
      .toList();
}

/// Streak leaders in this pocket.
///
/// Rank and streak ONLY (CLAUDE.md rule 21). Necki points are private and are
/// not even selected — `org_members_view` omits the column entirely, so there
/// is nothing here to leak.
@riverpod
Future<List<OrgMember>> pocketStreakLeaders(PocketStreakLeadersRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final members = await ref.watch(myPocketMemberListProvider.future);
  final ranked = [...members.where((m) => m.streak > 0)]
    ..sort((a, b) => b.streak.compareTo(a.streak));
  return ranked.take(5).toList();
}

/// The Pocket In-Charge's writes.
@riverpod
class PocketIcActions extends _$PocketIcActions {
  @override
  void build() {}

  /// Log a program for this pocket.
  ///
  /// `prog_insert` requires `logged_by = auth.uid()` AND
  /// `pocket_id = my_pocket_id()`, so neither a forged author nor another
  /// pocket's id gets past the database.
  Future<String?> logProgram({
    required String name,
    required DateTime heldOn,
    String? notes,
  }) async {
    final profile = ref.read(currentProfileProvider).valueOrNull;
    if (profile?.pocketId == null) return null;

    final row = {
      'name': name,
      'held_on': heldOn.toIso8601String().split('T').first,
      'logged_by': profile!.id,
      'pocket_id': profile.pocketId,
      // ⚠️ WITHOUT THIS THE INSERT IS REJECTED — the same defect as in
      // `programs_provider.logProgram`. The column defaults to 'halqa', and
      // 'halqa' with a pocket_id set violates `programs_scope_matches_ids`.
      'scope': 'pocket',
      'notes': notes,
    };

    // Returns the new id so the caller can go straight to marking attendance,
    // which is the flow BUILD_09 asks for.
    //
    // Offline there is no id to return: the row is queued and Postgres assigns
    // its id on replay. Null means "saved, but you cannot mark attendance on it
    // yet" — the caller says so rather than opening an attendance screen
    // pointed at nothing.
    try {
      final saved =
          await supabase.from('programs').insert(row).select('id').single();
      _refresh();
      return saved['id'] as String;
    } on PostgrestException {
      rethrow;
    } catch (_) {
      await OfflineQueueService.enqueue(
          action: 'insert', table: 'programs', data: row);
      _refresh();
      return null;
    }
  }

  /// Save who attended a program.
  ///
  /// Diffed against what is already stored rather than written blind, for two
  /// reasons: `UNIQUE (entity_type, entity_id, program_id)` makes a blind
  /// re-insert fail outright, and `after_attendance_insert` fires
  /// `recalculate_engagement()` per row — so re-inserting an unchanged roster
  /// would recompute every streak in the pocket for nothing.
  ///
  /// ⚠️ Un-marking someone does NOT lower their streak. The trigger is AFTER
  /// INSERT only, so a delete leaves `member_engagement` as it was until the
  /// next attendance insert recomputes it. Correcting a mistake therefore
  /// settles on the next program rather than immediately. Fixing it properly
  /// means an AFTER DELETE trigger, which belongs with the rest of the
  /// gamification work in BUILD_16.
  Future<void> saveAttendance({
    required String programId,
    required Set<String> presentMemberIds,
  }) async {
    final profile = ref.read(currentProfileProvider).valueOrNull;
    if (profile == null) return;

    final already = await ref.read(programAttendanceProvider(programId).future);

    final added = presentMemberIds.difference(already);
    final removed = already.difference(presentMemberIds);

    // BUILD_15 / rule 13: the marks are queued when offline and replayed on
    // reconnect. Un-marking is NOT queued — a delete needs the server to know
    // which rows exist, and there is nothing to lose by making it wait.
    var sent = true;
    if (added.isNotEmpty) {
      sent = await OfflineQueueService.insertAllOrQueue('attendance_records', [
        for (final id in added)
          {
            'entity_type': 'org_member',
            'entity_id': id,
            'program_id': programId,
            'marked_by': profile.id,
          },
      ]);
    }

    if (removed.isNotEmpty && sent) {
      await supabase
          .from('attendance_records')
          .delete()
          .eq('program_id', programId)
          .eq('entity_type', 'org_member')
          .inFilter('entity_id', removed.toList());
    }

    // ⚠️ THE CLIENT NO LONGER WRITES `programs.attendance`. `99v` MADE IT
    // DERIVED, AND THIS WRITE OUTLIVED THE PATCH.
    //
    // It used to keep the denormalised count in step by hand, with a comment
    // explaining that the program row is the caller's own to update. Both
    // stopped being true:
    //
    //   · `attendance_syncs_program` (99v §2) already recomputes it on every
    //     insert and delete of an `attendance_records` row — which is exactly
    //     what the lines above just did. This was a second round trip to set a
    //     value the database had already set.
    //
    //   · `force_program_attendance` is a BEFORE trigger that OVERWRITES
    //     whatever the client sends. So the write did nothing at all, and the
    //     offline branch queued work whose only effect on reconnect would have
    //     been to be discarded.
    //
    //   · Worse if either trigger were ever dropped: this counted marked
    //     members ONLY. The real definition is marked + `guest_count`, so a
    //     circle programme with guests would have silently under-reported
    //     itself into the Rudad.
    //
    // Attendance is derived. Mark the records and let the database do the
    // arithmetic — there is one definition of the number and it lives in 99v.
    ref.invalidate(programAttendanceProvider(programId));
    _refresh();
  }

  /// Log a pocket expense.
  ///
  /// `submitted_to_finance` is FALSE and is not a parameter. A Pocket
  /// In-Charge cannot send an expense to Finance — it goes to the Bazm
  /// In-Charge for review first (rule 19), and `exp_insert` only admits this
  /// row as `expense_source = 'pocket'` for their own pocket anyway.
  Future<void> logExpense({
    required double amount,
    required String description,
    String? category,
    DateTime? date,
    String? notes,
  }) async {
    final profile = ref.read(currentProfileProvider).valueOrNull;
    if (profile?.pocketId == null) return;

    await OfflineQueueService.insertOrQueue('expenses', {
      'expense_source': 'pocket',
      'logged_by': profile!.id,
      'pocket_id': profile.pocketId,
      'amount': amount,
      'description': description,
      'category': category,
      'expense_date':
          (date ?? DateTime.now()).toIso8601String().split('T').first,
      'submitted_to_finance': false,
      'notes': notes,
    });
    ref.invalidate(myPocketExpensesProvider);
  }

  // The pocket half of the dead `postToWall` pair — see circle_ic_provider.

  void _refresh() {
    ref.invalidate(myPocketProgramsProvider);
    ref.invalidate(myPocketMemberListProvider);
    ref.invalidate(pocketSummaryProvider);
    ref.invalidate(absentFromLastProgramProvider);
    ref.invalidate(pocketStreakLeadersProvider);
  }
}

/// Setting the POCKET's own picture.
///
/// A separate notifier rather than a method on an existing one: nothing else
/// in this file writes, and every other provider here is a plain read.
///
/// ⚠️ THE WRITE GOES THROUGH AN RPC, NOT A PATCH ON `pockets`. Same shape as
/// the circle side — `pockets` has a Nazim-only UPDATE policy, and a policy
/// wide enough to let an In-Charge write `avatar_url` is wide enough to let
/// them write `is_active`. `set_pocket_avatar()` (126 §2) writes one column
/// after checking that the caller is THIS pocket's In-Charge, not merely an
/// In-Charge somewhere.
@riverpod
class PocketAvatarActions extends _$PocketAvatarActions {
  @override
  void build() {}

  Future<void> setPocketAvatar(XFile? file, {String? previousUrl}) async {
    final uid = currentUserId;
    final pocketId = ref.read(currentProfileProvider).valueOrNull?.pocketId;
    if (uid == null || pocketId == null) return;

    // Upload first, write second: a failed upload leaves the old picture in
    // place rather than a row pointing at nothing.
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
        .rpc('set_pocket_avatar', params: {'p_pocket': pocketId, 'p_url': url});

    ref.invalidate(myPocketProvider);
    ref.invalidate(pocketByIdProvider(pocketId));
    ref.invalidate(pocketsNotifierProvider);
    ref.invalidate(pocketBoardProvider);
  }
}
