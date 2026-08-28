import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/offline_queue_service.dart';
import '../core/paged.dart';
import '../core/supabase_service.dart';
import '../models/program.dart';
import 'auth_provider.dart';

part 'programs_provider.g.dart';

/// Programs, scoped by RLS.
///
/// The `profiles(full_name)` embed is verified against the live schema:
/// `programs.logged_by` is a real foreign key, so PostgREST resolves it.
/// (Unlike `member_engagement`, which is polymorphic and cannot be embedded.)
@riverpod
class ProgramsNotifier extends _$ProgramsNotifier {
  /// ⚠️ THE LAST TWELVE MONTHS, not every programme ever.
  ///
  /// This selected the whole table with no bound. `programs` is a LEDGER — it
  /// grows with every gathering and never shrinks — and PostgREST truncates a
  /// request at 1000 rows WITHOUT SAYING SO. Eight circles holding a weekly
  /// programme cross 1000 in about two and a half years, at which point the
  /// heatmap and every `programsByDay` consumer would have started silently
  /// losing the OLDEST rows with no error anywhere.
  ///
  /// Twelve months is not an arbitrary cap: it is exactly what the heatmap
  /// draws and the longest period any Rudad reports on. Anything older is
  /// reached through the scoped queries below, which filter by circle or
  /// pocket first.
  @override
  Future<List<Program>> build() async {
    final since = DateTime.now().subtract(const Duration(days: 365));

    final data = await supabase
        .from('programs')
        .select('*, profiles(full_name)')
        .gte('held_on', since.toIso8601String().split('T').first)
        .order('held_on', ascending: false);
    return (data as List)
        .map((e) => Program.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Program>> forPocket(String pocketId) async {
    final data = await supabase
        .from('programs')
        .select('*, profiles(full_name)')
        .eq('pocket_id', pocketId)
        .order('held_on', ascending: false);
    return (data as List)
        .map((e) => Program.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Program>> forCircle(String circleId) async {
    final data = await supabase
        .from('programs')
        .select('*, profiles(full_name)')
        .eq('circle_id', circleId)
        .order('held_on', ascending: false);
    return (data as List)
        .map((e) => Program.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Programs held in one month, for the Rudad canvas pre-fill.
  Future<List<Program>> forPeriod({
    required int month,
    required int year,
    String? circleId,
    String? pocketId,
  }) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1);

    var q = supabase
        .from('programs')
        .select('*, profiles(full_name)')
        .gte('held_on', from.toIso8601String().split('T').first)
        .lt('held_on', to.toIso8601String().split('T').first);

    if (circleId != null) q = q.eq('circle_id', circleId);
    if (pocketId != null) q = q.eq('pocket_id', pocketId);

    final data = await q.order('held_on');
    return (data as List)
        .map((e) => Program.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Log a program.
  ///
  /// `logged_by` must be the caller's own id: `prog_insert` requires it AND
  /// that the circle/pocket is inside the caller's scope, so a forged
  /// attribution or a foreign scope is rejected by the database.
  ///
  /// BUILD_15 / rule 13: falls back to the offline queue, so logging a program
  /// with the radio off saves locally and replays on reconnect.
  ///
  /// ⚠️ `attendance` IS NOT WRITTEN. It is derived from the marked records plus
  /// `guest_count` and the BEFORE trigger in 99v §2 overwrites anything sent —
  /// so passing it would be a value that looks respected and is not. Both
  /// numbers move through the attendance screen instead.
  ///
  /// Both scope ids null is an organisation-wide programme (Nazim only).
  ///
  /// Returns the new id, or null when the row was QUEUED because the device is
  /// offline — Postgres assigns the id on replay, so there is nothing to return
  /// and nothing to announce or mark attendance against yet. Same contract as
  /// `PocketIcActions.logProgram`.
  Future<String?> logProgram({
    required String name,
    required DateTime heldOn,
    required String loggedBy,
    String? circleId,
    String? pocketId,
    String? notes,
  }) async {
    final row = {
      'name': name,
      'held_on': heldOn.toIso8601String().split('T').first,
      'logged_by': loggedBy,
      'circle_id': circleId,
      'pocket_id': pocketId,
      'notes': notes,
    };

    try {
      final saved =
          await supabase.from('programs').insert(row).select('id').single();
      ref.invalidateSelf();
      return saved['id'] as String;
    } on PostgrestException {
      rethrow;
    } catch (_) {
      await OfflineQueueService.enqueue(
          action: 'insert', table: 'programs', data: row);
      ref.invalidateSelf();
      return null;
    }
  }

  /// Save the ticked roster, whatever kind of entity it holds.
  ///
  /// Diffed rather than replaced: `after_attendance_insert` fires
  /// `recalculate_engagement()` per inserted row, so deleting and re-inserting
  /// an unchanged roster would rebuild every streak in the scope for nothing.
  ///
  /// Adds are queued when offline (rule 13) and replayed; removals are not —
  /// a delete needs the server to know which rows exist, and nothing is lost
  /// by making it wait.
  Future<void> saveProgramAttendance({
    required String programId,
    required String entityType,
    required Set<String> presentIds,
  }) async {
    final me = ref.read(currentProfileProvider).valueOrNull;
    if (me == null) return;

    final already = await ref.read(programMarksProvider(programId).future);
    final added = presentIds.difference(already);
    final removed = already.difference(presentIds);

    var sent = true;
    if (added.isNotEmpty) {
      sent = await OfflineQueueService.insertAllOrQueue('attendance_records', [
        for (final id in added)
          {
            'entity_type': entityType,
            'entity_id': id,
            'program_id': programId,
            'marked_by': me.id,
          },
      ]);
    }

    if (removed.isNotEmpty && sent) {
      await supabase
          .from('attendance_records')
          .delete()
          .eq('program_id', programId)
          .inFilter('entity_id', removed.toList());
    }

    ref.invalidate(programMarksProvider(programId));
    ref.invalidate(programByIdProvider(programId));
    ref.invalidateSelf();
  }

  /// How many people came who are not on the app.
  ///
  /// Separate from `updateProgram` because this is the only column on
  /// `programs` the attendance screen writes, and routing it through a
  /// free-form patch map is how `attendance` got typed over in the first place.
  Future<void> setGuestCount(String programId, int guests) async {
    await supabase
        .from('programs')
        .update({'guest_count': guests}).eq('id', programId);
    ref.invalidateSelf();
  }

  Future<void> updateProgram(String id, Map<String, dynamic> patch) async {
    await supabase.from('programs').update(patch).eq('id', id);
    ref.invalidateSelf();
  }

  Future<void> deleteProgram(String id) async {
    await supabase.from('programs').delete().eq('id', id);
    ref.invalidateSelf();
  }
}

/// Programmes the Nazim holds for the whole Jamiyat.
///
/// Both scope columns NULL — the third case `programs_one_source` allows since
/// 99v §1. Before that a CHECK required circle XOR pocket, so the Nazim could
/// not log a gathering at all.
@riverpod
Future<List<Program>> orgPrograms(OrgProgramsRef ref) async {
  final data = await supabase
      .from('programs')
      .select('*, profiles(full_name)')
      .isFilter('circle_id', null)
      .isFilter('pocket_id', null)
      .order('held_on', ascending: false)
      // Ledger, not roster. An organisation holds far fewer of these than a
      // circle does, but the bound is what stops the silent 1000-row cap ever
      // being the thing that decides what is shown.
      .limit(kPageSize);
  return (data as List)
      .map((e) => Program.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// One programme, so a screen that was opened by id does not have to load
/// every programme in the organisation to find it.
@riverpod
Future<Program?> programById(ProgramByIdRef ref, String programId) async {
  final data = await supabase
      .from('programs')
      .select('*, profiles(full_name)')
      .eq('id', programId)
      .maybeSingle();
  return data == null ? null : Program.fromJson(data);
}

/// Somebody who can be ticked on the attendance screen.
///
/// The two kinds are not interchangeable and the difference is not cosmetic:
/// `attendance_records.entity_type` decides which table `entity_id` points at,
/// and marking a profile as an `org_member` writes a row that matches nobody.
typedef MarkTarget = ({
  String id,
  String name,
  String entityType,
  String subtitle,
});

/// Who can be marked present at this programme.
///
/// ⚠️ THE ROSTER FOLLOWS THE PROGRAMME'S SCOPE, and this is the whole reason
/// attendance only ever worked on pockets. The old provider was hardcoded to
/// `entity_type = 'org_member'` — correct for a pocket, wrong for a circle
/// (whose members are app profiles) and impossible for an organisation-wide
/// gathering. A Circle In-Charge was left typing a headcount instead.
///
/// Roster, not ledger: bounded by how many people are in the scope, so it
/// loads whole rather than paging.
@riverpod
Future<List<MarkTarget>> programRoster(
    ProgramRosterRef ref, String programId) async {
  final program = await ref.watch(programByIdProvider(programId).future);
  if (program == null) return const [];

  if (program.isPocketProgram) {
    final data = await supabase
        .from('org_members_view')
        .select('*')
        .eq('pocket_id', program.pocketId!)
        .order('full_name');
    return [
      for (final r in (data as List).cast<Map<String, dynamic>>())
        (
          id: r['id'] as String,
          name: r['full_name'] as String? ?? 'Unnamed',
          entityType: 'org_member',
          subtitle: _history(
              (r['streak'] as num?)?.toInt() ?? 0, r['last_attended']),
        ),
    ];
  }

  // Circle and organisation-wide programmes are attended by app profiles.
  var q = supabase.from('profiles').select('*').neq('role', 'nazim');
  if (program.isCircleProgram) q = q.eq('circle_id', program.circleId!);

  final data = await q.eq('is_active', true).order('full_name');
  return [
    for (final r in (data as List).cast<Map<String, dynamic>>())
      (
        id: r['id'] as String,
        name: r['full_name'] as String? ?? 'Unnamed',
        entityType: 'profile',
        subtitle: r['phone'] as String? ?? 'Member',
      ),
  ];
}

/// "3 in a row · last 14/8", or "never attended".
///
/// ⚠️ IN A ROW, NOT DAYS. `recalculate_engagement()` counts consecutive
/// ATTENDANCE RECORDS, so a member who comes weekly for a year sits near 52,
/// not 365. The old attendance screen said "day streak" and was wrong by a
/// factor of seven.
String _history(int streak, Object? lastAttended) {
  final last = lastAttended == null
      ? null
      : DateTime.tryParse(lastAttended as String);
  return [
    if (streak > 0) '$streak in a row',
    if (last != null) 'last ${last.day}/${last.month}' else 'never attended',
  ].join('  ·  ');
}

/// Who is already marked present, whatever kind of entity they are.
@riverpod
Future<Set<String>> programMarks(
    ProgramMarksRef ref, String programId) async {
  final data = await supabase
      .from('attendance_records')
      .select('entity_id')
      .eq('program_id', programId);
  return {
    for (final r in (data as List).cast<Map<String, dynamic>>())
      r['entity_id'] as String,
  };
}

/// Who answered the wall post announcing this programme, and how.
///
/// The point of the whole RSVP feature: ten people said they were coming, and
/// the In-Charge needs to know which five actually did. Comes back pre-ticked
/// on the attendance screen so the work is UNticking the no-shows rather than
/// remembering who had promised.
@riverpod
Future<Map<String, String>> programRsvps(
    ProgramRsvpsRef ref, String programId) async {
  final data = await supabase
      .from('program_rsvps')
      .select('user_id, response')
      .eq('program_id', programId);
  return {
    for (final r in (data as List).cast<Map<String, dynamic>>())
      r['user_id'] as String: r['response'] as String,
  };
}

/// Programs for one pocket. RLS still applies on top — asking for a pocket you
/// cannot see simply returns nothing.
@riverpod
Future<List<Program>> pocketPrograms(
        PocketProgramsRef ref, String pocketId) =>
    ref.read(programsNotifierProvider.notifier).forPocket(pocketId);

/// Programs for one circle.
@riverpod
Future<List<Program>> circlePrograms(
        CircleProgramsRef ref, String circleId) =>
    ref.read(programsNotifierProvider.notifier).forCircle(circleId);

/// Programs grouped by the day they were held, for the activity heatmap.
///
/// [scope] filters to 'circle' or 'pocket' programs; null means everything the
/// caller may see.
@riverpod
Future<Map<DateTime, List<Program>>> programsByDay(
  ProgramsByDayRef ref, {
  String? scope,
}) async {
  final all = await ref.watch(programsNotifierProvider.future);

  final filtered = switch (scope) {
    'circle' => all.where((p) => p.isCircleProgram),
    'pocket' => all.where((p) => p.isPocketProgram),
    _ => all,
  };

  final byDay = <DateTime, List<Program>>{};
  for (final p in filtered) {
    // Normalise to midnight so every program on a date lands in one bucket.
    final key = DateTime(p.heldOn.year, p.heldOn.month, p.heldOn.day);
    byDay.putIfAbsent(key, () => []).add(p);
  }
  return byDay;
}
