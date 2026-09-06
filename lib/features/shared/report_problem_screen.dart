import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/problem_report_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import 'role_shell.dart';

/// Report a problem. Available to every account, whatever their role.
///
/// ── WHY EVERY ROLE, NOT JUST THE ROUFKA ───────────────────────────────────
/// The person who runs into a problem is usually the one with the least power
/// to fix it. A report button only an In-Charge can press is a report button
/// for people who already have somebody's phone number — which is to say, not
/// a report button.
///
/// ── WHAT HAPPENS TO A REPORT ──────────────────────────────────────────────
/// It lands in `problem_reports`, and a trigger writes an
/// `in_app_notifications` row for every active Nazim (patch 137 §2). Since
/// patch 127 that table's own trigger fans out to their devices, so a report
/// reaches the Nazim's phone without this feature knowing anything about push.
///
/// ⚠️ THE REPORTER CAN SEE THEIR OWN REPORTS AND THEIR STATUS, and that is not
/// a nicety. Filing into silence teaches people to stop filing; the list below
/// is the difference between a report and a shrug.
class ReportProblemScreen extends ConsumerStatefulWidget {
  const ReportProblemScreen({super.key});

  @override
  ConsumerState<ReportProblemScreen> createState() =>
      _ReportProblemScreenState();
}

class _ReportProblemScreenState extends ConsumerState<ReportProblemScreen> {
  final _message = TextEditingController();
  final _context = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    _context.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    final mine = ref.watch(myProblemReportsProvider).valueOrNull ?? const [];

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Report a problem',
        subtitle: 'It goes to the Nazim',
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceLarge, spaceScreen, spaceSmall),
            child: Text(
              'Something wrong, missing, or confusing? Say what happened. You '
              'do not need to know why it happened.',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: TextField(
              controller: _message,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What happened?',
                alignLabelWithHint: true,
              ),
            ),
          ),
          const SizedBox(height: spaceMedium),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: TextField(
              controller: _context,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Where in the app? (optional)',
                // Free text rather than a screen picker on purpose: the useful
                // answer is "the leaderboard, on the pockets tab", and a list
                // of route names would have offered neither half of that.
                hintText: 'e.g. the leaderboard, on the pockets tab',
              ),
            ),
          ),
          const SizedBox(height: spaceLarge),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: PrimaryButton(
              label: 'Send to the Nazim',
              isLoading: _busy,
              onPressed: _busy ? null : _submit,
            ),
          ),

          if (mine.isNotEmpty) ...[
            const SectionHeader(title: 'What you have reported'),
            for (final r in mine)
              AppCard(
                title: r.message,
                titleMaxLines: 2,
                subtitle: r.nazimNote ?? r.contextLabel,
                trailing: StatusBadge(
                  status: r.badgeStatus,
                  customLabel: r.statusLabel,
                ),
              ),
          ],

          if (profile == null)
            const Padding(
              padding: EdgeInsets.all(spaceScreen),
              child: Text('Sign in to report a problem.'),
            ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final text = _message.text.trim();
    if (text.isEmpty) {
      AppFeedback.showError(context,
          message: 'Say what went wrong before sending.');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(problemReportActionsProvider.notifier).file(
            message: text,
            context: _context.text.trim().isEmpty ? null : _context.text.trim(),
          );
      if (!mounted) return;
      _message.clear();
      _context.clear();
      AppFeedback.showSuccess(context,
          message: 'Sent. The Nazim can see it now.');
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context,
          message: 'Could not send that. Try again in a moment.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
