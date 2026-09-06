import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../widgets/status_badge.dart';
import 'auth_provider.dart';

part 'problem_report_provider.g.dart';

/// One problem somebody reported.
class ProblemReport {
  final String id;
  final String reportedBy;
  final String? reporterName;
  final String? reportedRole;
  final String message;
  final String? context;
  final String status;
  final String? nazimNote;
  final DateTime createdAt;

  const ProblemReport({
    required this.id,
    required this.reportedBy,
    this.reporterName,
    this.reportedRole,
    required this.message,
    this.context,
    required this.status,
    this.nazimNote,
    required this.createdAt,
  });

  factory ProblemReport.fromJson(Map<String, dynamic> j) => ProblemReport(
        id: j['id'] as String,
        reportedBy: j['reported_by'] as String? ?? '',
        reporterName: (j['profiles'] as Map?)?['full_name'] as String?,
        reportedRole: j['reported_role'] as String?,
        message: j['message'] as String? ?? '',
        context: j['context'] as String?,
        status: j['status'] as String? ?? 'open',
        nazimNote: j['nazim_note'] as String?,
        createdAt: DateTime.parse(j['created_at'] as String),
      );

  String get contextLabel => context == null ? 'No location given' : 'In $context';

  /// The reporter's role, spelled the way people spell it.
  ///
  /// ⚠️ NEVER RENDER `reportedRole` DIRECTLY. It is the raw database value —
  /// `roofka`, `nazim`, `member` — and the review screen was printing it
  /// verbatim, so a report from a Rufqa read "· roofka" to the Nazim. The
  /// stored values are not being renamed (the role value, `roofka_id` and
  /// `is_finance_roofka()` are referenced in some 360 places across policies,
  /// views and RPCs, and no user ever sees any of them); this is the one place
  /// the value crosses into something a person reads, so this is where it gets
  /// a label.
  String get roleLabel => switch (reportedRole) {
        'nazim' => 'Nazim',
        'roofka' => 'Rufqa',
        'member' => 'Member',
        null => '',
        // An unrecognised role is shown as itself rather than swallowed: a
        // role added later should look odd here, not invisible.
        final r => r,
      };

  String get statusLabel => switch (status) {
        'seen' => 'Seen',
        'resolved' => 'Fixed',
        'wont_fix' => 'Not changing',
        _ => 'Open',
      };

  /// ⚠️ `wont_fix` MAPS TO `seen`, NOT `rejected`. A decision not to change
  /// something is a real answer and a legitimate outcome; a red REJECTED pill
  /// would tell the reporter their report failed, which is a different thing
  /// from being answered. The label already says "Not changing" — the colour
  /// does not need to say it twice, and louder.
  BadgeStatus get badgeStatus => switch (status) {
        'resolved' => BadgeStatus.approved,
        'seen' => BadgeStatus.seen,
        'wont_fix' => BadgeStatus.seen,
        _ => BadgeStatus.pending,
      };
}

/// The reports THIS person filed.
///
/// `pr_select_own` narrows it server-side, but the filter is written here too:
/// a query that is correct only because a policy narrows it is one role change
/// away from being wrong — and the Nazim, who can read every report, calls
/// into this same table.
@riverpod
Future<List<ProblemReport>> myProblemReports(MyProblemReportsRef ref) async {
  final me = ref.watch(currentProfileProvider).valueOrNull?.id;
  if (me == null) return const [];

  final data = await supabase
      .from('problem_reports')
      .select('*')
      .eq('reported_by', me)
      .order('created_at', ascending: false)
      .limit(50);
  return (data as List)
      .map((e) => ProblemReport.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Every report, for the Nazim's review screen.
///
/// Open ones first, then by age. A resolved report is history; an open one is
/// somebody waiting.
@riverpod
Future<List<ProblemReport>> allProblemReports(AllProblemReportsRef ref) async {
  final data = await supabase
      .from('problem_reports')
      .select('*, profiles(full_name)')
      .order('status')
      .order('created_at', ascending: false)
      .limit(200);
  return (data as List)
      .map((e) => ProblemReport.fromJson(e as Map<String, dynamic>))
      .toList();
}

@riverpod
class ProblemReportActions extends _$ProblemReportActions {
  @override
  void build() {}

  /// File a report.
  ///
  /// ⚠️ THE ROLE IS COPIED IN, NOT LEFT TO A JOIN. What matters to whoever
  /// reads this is what the person could SEE when they hit the problem, and
  /// roles change hands — the handover grace period in 99 exists because they
  /// do. A join would report today's role against last month's complaint.
  Future<void> file({required String message, String? context}) async {
    final profile = ref.read(currentProfileProvider).valueOrNull;
    if (profile == null) return;

    await supabase.from('problem_reports').insert({
      'reported_by': profile.id,
      'reported_role': profile.role,
      'message': message,
      'context': context,
    });
    ref.invalidate(myProblemReportsProvider);
  }

  /// The Nazim's answer. Status, and optionally a note back to the reporter.
  Future<void> resolve(String id, String status, {String? note}) async {
    await supabase.from('problem_reports').update({
      'status': status,
      if (note != null) 'nazim_note': note,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
    ref.invalidate(allProblemReportsProvider);
    ref.invalidate(myProblemReportsProvider);
  }
}
