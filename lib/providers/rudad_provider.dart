import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../features/rudad/rudad_canvas.dart';
import '../features/rudad/rudad_field.dart';
import '../models/rudad_report.dart';
import '../widgets/month_chips.dart';
import 'auth_provider.dart';

part 'rudad_provider.g.dart';

/// Rudad: drafts, autofill, submission and the Bazm rollup.
///
/// ⚠️ NOTHING HERE SUBMITS ON ITS OWN. Autofill and aggregation produce DRAFT
/// values the in-charge reviews and edits before filing. A Rudad goes upward to
/// the Nazim and to Markaz; a figure nobody checked is worse than a blank box,
/// because it arrives carrying the authority of having been printed. The
/// program matcher below is a heuristic and WILL sometimes guess wrong, which
/// is exactly why a person signs it off.

/// What the app filled in, and which fields it filled.
///
/// The ids matter as much as the values: the canvas tints an autofilled box so
/// the reviewer can see at a glance what came from the database rather than
/// from them.
class RudadAutofill {
  final Map<String, String> values;
  final Set<String> filledIds;

  const RudadAutofill({required this.values, required this.filledIds});

  static const empty = RudadAutofill(values: {}, filledIds: {});
}

/// The report for one scope and period, draft or submitted.
@riverpod
Future<RudadReport?> rudadForPeriod(
  RudadForPeriodRef ref, {
  required String reportType,
  required String? entityId,
  required int year,
  required int month,
}) async {
  var q = supabase
      .from('rudad_reports')
      .select('*, profiles(full_name), circles(name), pockets(name)')
      .eq('report_type', reportType)
      .eq('year', year)
      .eq('month', month);

  // A Bazm summary has neither a circle nor a pocket, so it is keyed by type
  // and period alone.
  if (reportType == 'circle' && entityId != null) {
    q = q.eq('circle_id', entityId);
  } else if (reportType == 'pocket' && entityId != null) {
    q = q.eq('pocket_id', entityId);
  }

  final data = await q.maybeSingle();
  return data == null ? null : RudadReport.fromJson(data);
}

/// Every Rudad the caller may see, unfiltered.
///
/// RLS decides the rows: an in-charge sees their own, the Bazm In-Charge sees
/// every pocket report, the Nazim sees all of them. Read by the Nazim's
/// overdue-Rudad section, which needs the whole set to work out who has NOT
/// filed.
@riverpod
class RudadNotifier extends _$RudadNotifier {
  @override
  Future<List<RudadReport>> build() async {
    final data = await supabase
        .from('rudad_reports')
        .select('*, profiles(full_name), circles(name), pockets(name)')
        .order('year', ascending: false)
        .order('month', ascending: false);
    return (data as List)
        .map((e) => RudadReport.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

/// Every report the caller can see for a year. RLS decides which.
@riverpod
Future<List<RudadReport>> rudadYear(RudadYearRef ref, int year) async {
  final data = await supabase
      .from('rudad_reports')
      .select('*, profiles(full_name), circles(name), pockets(name)')
      .eq('year', year)
      .order('month');
  return (data as List)
      .map((e) => RudadReport.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Build the pre-filled values for a blank form.
///
/// Header fields, rank counts, programs held and their attendance, plus the
/// library stock on the circle form. Everything else starts empty for the
/// in-charge to fill.
@riverpod
Future<RudadAutofill> rudadAutofill(
  RudadAutofillRef ref, {
  required String reportType,
  required String? entityId,
  required int year,
  required int month,
}) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null) return RudadAutofill.empty;

  final values = <String, String>{};
  final filled = <String>{};

  void put(String id, Object? v) {
    if (v == null) return;
    final s = v.toString();
    if (s.isEmpty) return;
    values[id] = s;
    filled.add(id);
  }

  // ── Header ────────────────────────────────────────────────────────────────
  put('report_session', '${MonthChips.nameOf(month)} $year');
  put('incharge_name', profile.fullName);
  final now = DateTime.now();
  put('report_date', '${now.day}/${now.month}/${now.year}');

  final isCircle = reportType == 'circle';
  final scope = isCircle ? 'circle' : 'pocket';

  if (entityId != null) {
    if (isCircle) {
      final row = await supabase
          .from('circles')
          .select('name')
          .eq('id', entityId)
          .maybeSingle();
      put('circle_name', row?['name']);
    } else {
      final row = await supabase
          .from('pockets_view')
          .select('name, circle_name')
          .eq('id', entityId)
          .maybeSingle();
      put('rihaishi_ilaqa', row?['name']);
      put('area', row?['circle_name']);
    }

    // ── Rank counts ─────────────────────────────────────────────────────────
    // An RPC because the shape wanted is four numbers, and because
    // `org_members.rank` reaches the client only through the narrow column
    // grant in 99g.
    final counts = await supabase
        .rpc('rank_counts', params: {'p_scope': scope, 'p_id': entityId});

    final byRank = <String, int>{};
    for (final r in (counts as List).cast<Map<String, dynamic>>()) {
      byRank[r['rank'] as String] = (r['count'] as num).toInt();
    }

    if (isCircle) {
      put('rufaqa_count', byRank['rufaqa'] ?? 0);
      put('karkunan_count', byRank['karkunan'] ?? 0);
    } else {
      put('shaheen_count', byRank['shaheen'] ?? 0);
      put('member_count', byRank['member'] ?? 0);
    }
  }

  // ── Programs held, and who came ─────────────────────────────────────────
  if (entityId != null) {
    final from = DateTime(year, month, 1).toIso8601String().split('T').first;
    final to = DateTime(year, month + 1, 1).toIso8601String().split('T').first;

    final programs = await supabase
        .from('programs')
        .select('id, name')
        .eq(isCircle ? 'circle_id' : 'pocket_id', entityId)
        .gte('held_on', from)
        .lt('held_on', to);

    final rows = (programs as List).cast<Map<String, dynamic>>();
    if (rows.isNotEmpty) {
      // One query for the whole month's attendance rather than one per
      // program — a busy pocket would otherwise be a dozen round trips while
      // the canvas sits on a spinner.
      final ids = rows.map((p) => p['id'] as String).toList();
      final attendance = await supabase
          .from('attendance_records')
          .select('program_id')
          .inFilter('program_id', ids);

      final attByProgram = <String, int>{};
      for (final a in (attendance as List).cast<Map<String, dynamic>>()) {
        final pid = a['program_id'] as String;
        attByProgram[pid] = (attByProgram[pid] ?? 0) + 1;
      }

      final held = <String, int>{};
      final att = <String, int>{};
      for (final p in rows) {
        final key = matchProgramToRow(p['name'] as String);
        if (key == null) continue;
        held[key] = (held[key] ?? 0) + 1;
        att[key] = (att[key] ?? 0) + (attByProgram[p['id'] as String] ?? 0);
      }

      final template = rudadTemplates[reportType]!;
      for (final key in held.keys) {
        put('${key}_ho_yein', held[key]);
        // Circle rows carry three attendance columns and total in
        // `_haazri_total`; pocket rows have a single `_haazri`.
        final totalId = '${key}_haazri_total';
        put(template.byId(totalId) != null ? totalId : '${key}_haazri',
            att[key]);
      }
    }
  }

  // ── Library stock — circle form only ────────────────────────────────────
  if (isCircle) {
    final books = await supabase.from('books_availability').select('total_copies');
    final total = (books as List).fold<int>(
        0, (t, b) => t + (((b as Map)['total_copies'] as num?)?.toInt() ?? 0));
    put('library_kutub', total);
  }

  return RudadAutofill(values: values, filledIds: filled);
}

/// Guess which template row a program belongs to, from its name.
///
/// ⚠️ A HEURISTIC, AND IT WILL BE WRONG SOMETIMES. Programs are named freely by
/// whoever logs them, so this matches on substrings in both English and Urdu
/// and gives up rather than guessing wildly. An unmatched program simply does
/// not pre-fill — the in-charge enters it in one of the blank custom rows,
/// which is why those rows exist.
///
/// Never silently reassigns: returning null is the safe answer, and a wrong
/// pre-fill is worse than none because a reviewer may not question a number
/// that is already there.
String? matchProgramToRow(String name) {
  final n = name.toLowerCase();

  bool has(List<String> needles) => needles.any(n.contains);

  // Order matters: 'shaheen meeting' must be tested before the bare 'meeting'
  // that 'circle meeting' would otherwise swallow.
  if (has(['shaheen', 'شاہین'])) return 'shaheen_meeting';
  if (has(['dars', 'درس'])) return 'dars_quran';
  if (has(['rawabit', 'روابط'])) return 'rawabit_party';
  if (has(['circle meeting', 'سرکل'])) return 'circle_meeting';
  if (has(['member meeting', 'ممبر'])) return 'member_meeting';
  return null;
}

@riverpod
class RudadActions extends _$RudadActions {
  @override
  void build() {}

  /// Save without submitting. Idempotent on (type, scope, month, year), which
  /// the table's UNIQUE constraint guarantees.
  Future<void> saveDraft({
    required String reportType,
    required String? entityId,
    required int year,
    required int month,
    required Map<String, String> values,
    required int completeness,
    bool isYearly = false,
    bool isAutoAggregated = false,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    await supabase.from('rudad_reports').upsert({
      'report_type': reportType,
      if (reportType == 'circle') 'circle_id': entityId,
      if (reportType == 'pocket') 'pocket_id': entityId,
      'submitted_by': me,
      'year': year,
      'month': month,
      'status': 'draft',
      'canvas_data': values,
      'completeness_pct': completeness,
      'is_yearly': isYearly,
      'is_auto_aggregated': isAutoAggregated,
    }, onConflict: 'report_type,circle_id,pocket_id,month,year');

    _refresh(reportType, entityId, year, month);
  }

  /// File the report.
  ///
  /// Deliberately a separate call from [saveDraft], not a flag on it: filing a
  /// Rudad is an act, and `rudad_update_own` stops the author editing it
  /// afterwards. The confirmation lives in the UI, where the person can see
  /// what they are signing off.
  Future<void> submit({
    required String reportType,
    required String? entityId,
    required int year,
    required int month,
    required Map<String, String> values,
    required int completeness,
    bool isYearly = false,
    bool isAutoAggregated = false,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    await supabase.from('rudad_reports').upsert({
      'report_type': reportType,
      if (reportType == 'circle') 'circle_id': entityId,
      if (reportType == 'pocket') 'pocket_id': entityId,
      'submitted_by': me,
      'year': year,
      'month': month,
      'status': 'submitted',
      'canvas_data': values,
      'completeness_pct': completeness,
      'is_yearly': isYearly,
      'is_auto_aggregated': isAutoAggregated,
      'submitted_at': DateTime.now().toIso8601String(),
    }, onConflict: 'report_type,circle_id,pocket_id,month,year');

    _refresh(reportType, entityId, year, month);
  }

  /// The Nazim's private margin note on a filed report.
  ///
  /// Never shown to the submitter — no screen the in-charge can reach reads
  /// `nazim_annotation`. Passing null clears it.
  Future<void> annotate(String reportId, String? note) async {
    await supabase
        .from('rudad_reports')
        .update({'nazim_annotation': note}).eq('id', reportId);
    ref.invalidate(rudadNotifierProvider);
  }

  /// Acknowledge a yearly report, starting the 10-day countdown.
  ///
  /// An RPC because the flag and the deletion timestamp must be set together —
  /// half-acknowledged, a year either never deletes or deletes with no record
  /// of who allowed it. `acknowledge_yearly_rudad()` also writes the audit row.
  Future<void> acknowledgeYearly(String reportId, int year) async {
    await supabase
        .rpc('acknowledge_yearly_rudad', params: {'p_report_id': reportId});
    ref.invalidate(rudadYearProvider(year));
    ref.invalidate(rudadNotifierProvider);
  }

  void _refresh(String type, String? entityId, int year, int month) {
    ref.invalidate(rudadForPeriodProvider(
      reportType: type,
      entityId: entityId,
      year: year,
      month: month,
    ));
    ref.invalidate(rudadYearProvider(year));
  }
}

/// Every submitted pocket report for a month, for the Bazm rollup.
@riverpod
Future<List<RudadReport>> pocketReportsForMonth(
    PocketReportsForMonthRef ref, int year, int month) async {
  final data = await supabase
      .from('rudad_reports')
      .select('*, profiles(full_name), pockets(name)')
      .eq('report_type', 'pocket')
      .eq('year', year)
      .eq('month', month)
      .eq('status', 'submitted')
      .order('created_at');
  return (data as List)
      .map((e) => RudadReport.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Roll several reports into one set of starting values.
///
/// ⚠️ THE RESULT IS A DRAFT, NOT A SUBMISSION. It opens the pocket form
/// pre-filled for the Bazm In-Charge to read, correct and file. Nothing here
/// writes to the database.
///
/// Three rules, because not every figure adds up:
///   * counts and totals SUM — ten pockets with four Shaheen each is forty;
///   * averages AVERAGE — summing them would report an attendance figure
///     larger than the number of people who exist;
///   * free text is left EMPTY rather than concatenated, because ten pockets'
///     remarks glued together is not a remark, and the Bazm In-Charge is
///     writing their own view of the month anyway.
Map<String, String> aggregateReports(
  RudadTemplate template,
  List<RudadReport> reports,
) {
  if (reports.isEmpty) return {};

  final out = <String, String>{};

  for (final field in template.fields) {
    if (field.type == RudadFieldType.text ||
        field.type == RudadFieldType.multiline ||
        field.type == RudadFieldType.choice ||
        field.type == RudadFieldType.readonly) {
      continue;
    }

    final numbers = <int>[];
    for (final r in reports) {
      final raw = r.canvasData?[field.id];
      final n = int.tryParse((raw ?? '').toString().trim());
      if (n != null) numbers.add(n);
    }
    if (numbers.isEmpty) continue;

    // An average across pockets, not a sum: `ausat_haazri` is already a
    // per-programme mean in each report.
    final isAverage = field.id.startsWith('ausat_');
    final value = isAverage
        ? (numbers.reduce((a, b) => a + b) / numbers.length).round()
        : numbers.reduce((a, b) => a + b);

    out[field.id] = '$value';
  }

  // Computed fields are recalculated from the summed inputs rather than
  // summed themselves, so the totals on the rollup are internally consistent.
  return applyAutoCalc(template, out);
}
