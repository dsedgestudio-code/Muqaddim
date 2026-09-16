import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/problem_report_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';

/// What everyone else reported, and what the Nazim did about it.
///
/// ⚠️ THE OTHER HALF OF `report_problem_screen.dart`, AND WITHOUT IT THAT
/// SCREEN IS A SUGGESTION BOX WITH NO BACK. `problem_reports` and the
/// `allProblemReports` provider both existed with nothing rendering them —
/// reports would have landed, notified the Nazim, and then been readable only
/// in the database. Answering a report is what makes the next one worth
/// filing.
class ProblemReportsScreen extends ConsumerWidget {
  const ProblemReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allProblemReportsProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Reported problems',
        subtitle: 'What people ran into',
      ),
      body: async.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState(
          message: 'Could not load the reports.',
          onRetry: () => ref.invalidate(allProblemReportsProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.reports,
              title: 'Nothing reported',
              subtitle: 'When somebody reports a problem it appears here.',
            );
          }

          // Open first, and separated rather than merely sorted: an answered
          // report is history, and history below a heading does not compete
          // with the three things still waiting.
          final open = all.where((r) => r.status == 'open').toList();
          final answered = all.where((r) => r.status != 'open').toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(allProblemReportsProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: spaceXL),
              children: [
                if (open.isNotEmpty) ...[
                  SectionHeader(
                      title: 'Waiting on you (${open.length})'),
                  for (final r in open) _ReportCard(report: r),
                ],
                if (answered.isNotEmpty) ...[
                  const SectionHeader(title: 'Answered'),
                  for (final r in answered) _ReportCard(report: r),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ReportCard extends ConsumerWidget {
  final ProblemReport report;

  const _ReportCard({required this.report});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ⚠️ THE ROLE COMES FROM THE REPORT, NOT FROM A JOIN — it is the role the
    // person held when they hit the problem, which is the one that explains
    // what they could see. See `ProblemReportActions.file`.
    final who = [
      report.reporterName ?? 'Someone',
      if (report.roleLabel.isNotEmpty) '· ${report.roleLabel}',
    ].join(' ');

    return AppCard(
      title: report.message,
      titleMaxLines: 4,
      subtitle: '$who — ${report.contextLabel}',
      isAlert: report.status == 'open',
      trailing: StatusBadge(
        status: report.badgeStatus,
        customLabel: report.statusLabel,
      ),
      onTap: () => _answer(context, ref),
    );
  }

  Future<void> _answer(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<({String status, String? note})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _AnswerSheet(report: report),
    );
    if (result == null || !context.mounted) return;

    try {
      await ref
          .read(problemReportActionsProvider.notifier)
          .resolve(report.id, result.status, note: result.note);
      if (!context.mounted) return;
      AppFeedback.showSuccess(context, message: 'Answered.');
    } catch (e) {
      if (!context.mounted) return;
      AppFeedback.showError(context, message: 'Could not save that answer.');
    }
  }
}

class _AnswerSheet extends StatefulWidget {
  final ProblemReport report;

  const _AnswerSheet({required this.report});

  @override
  State<_AnswerSheet> createState() => _AnswerSheetState();
}

class _AnswerSheetState extends State<_AnswerSheet> {
  late final _note = TextEditingController(text: widget.report.nazimNote ?? '');
  late String _status = widget.report.status;

  /// ⚠️ "NOT CHANGING" IS AN ANSWER AND IS OFFERED AS ONE. Leaving a report
  /// open because the decision was no is how a reporter learns that filing
  /// achieves nothing; the note field is where the reason goes.
  static const _options = [
    (value: 'seen', label: 'Seen — looking at it'),
    (value: 'resolved', label: 'Fixed'),
    (value: 'wont_fix', label: 'Not changing'),
  ];

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.of(context).viewInsets.bottom + spaceLarge,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.report.message, style: AppTextStyles.headlineMedium),
          const SizedBox(height: spaceSmall),
          Text(
            widget.report.contextLabel,
            style:
                AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
          ),
          const SizedBox(height: spaceLarge),
          RadioGroup<String>(
            groupValue: _status,
            onChanged: (v) => setState(() => _status = v ?? _status),
            child: Column(
              children: [
                for (final o in _options)
                  RadioListTile<String>(
                    value: o.value,
                    title: Text(o.label),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          const SizedBox(height: spaceSmall),
          TextField(
            controller: _note,
            maxLines: 3,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'A note back to them (optional)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: spaceStandard),
          PrimaryButton(
            label: 'Save answer',
            onPressed: () {
              final n = _note.text.trim();
              Navigator.of(context)
                  .pop((status: _status, note: n.isEmpty ? null : n));
            },
          ),
        ],
      ),
    );
  }
}
