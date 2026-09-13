import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/money.dart';
import '../../core/storage.dart';
import '../../providers/month_close_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';

/// The monthly financial statements Finance has filed. `106`.
///
/// ── WHY THIS SCREEN EXISTS ────────────────────────────────────────────────
///
/// The statement was generated and shared, which meant it reached the Nazim
/// only if somebody remembered to forward it, and existed afterwards only in
/// whatever chat it was sent to. `month_closes` had carried
/// `report_pdf_url` since `99e` with nothing ever writing it.
///
/// Now closing a month files it, and this is where it lands — the same shape
/// as `nazim_rudad_screen`: a list, a way in, and an acknowledgement.
///
/// ⚠️ READ-ONLY, INCLUDING THE ABSENCE OF A "FILE IT" BUTTON. Only Finance may
/// write to this bucket (`106` §1), so offering the Nazim a way to generate a
/// missing statement would be a button that always fails. A month closed
/// before `106` shows as unfiled and says who can fix it.
class NazimStatementsScreen extends ConsumerWidget {
  const NazimStatementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(closedMonthsProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Monthly statements',
        subtitle: 'Filed by Finance when a month is closed',
      ),
      body: async.when(
        loading: () => const ShimmerList(itemHeight: 88),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(closedMonthsProvider)),
        data: (months) {
          if (months.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.donations,
              title: 'No month closed yet',
              subtitle:
                  'Finance files a statement when they close a month. It will '
                  'appear here for you to read.',
            );
          }

          final unread =
              months.where((m) => m.reportPath != null && m.seenAt == null);

          return ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              if (unread.isNotEmpty)
                SectionHeader(
                  title: 'Waiting on you  ·  ${unread.length}',
                  isAlert: true,
                ),
              for (final m in months)
                _StatementRow(
                  year: m.year,
                  month: m.month,
                  balance: m.closingBalance,
                  path: m.reportPath,
                  seenAt: m.seenAt,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StatementRow extends ConsumerWidget {
  final int year;
  final int month;
  final double balance;
  final String? path;
  final DateTime? seenAt;

  const _StatementRow({
    required this.year,
    required this.month,
    required this.balance,
    required this.path,
    required this.seenAt,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filed = path != null;

    return AppCard(
      title: '${MonthChips.nameOf(month)} $year',
      subtitle: filed
          ? 'Closing balance ${pkr(balance)}'
          : 'Closed, but no statement was filed. Finance can file it from '
              'the statement screen.',
      isAlert: filed && seenAt == null,
      leading: Icon(
        filed ? Icons.picture_as_pdf_outlined : Icons.description_outlined,
        color: filed ? context.accent : context.textSecondary,
      ),
      // A month nobody has read yet is the only thing on this screen that
      // wants attention. Once read it goes quiet rather than growing a second
      // badge — the absence of the alert IS the state.
      trailing: !filed
          ? null
          : seenAt == null
              ? const StatusBadge(
                  status: BadgeStatus.pending, customLabel: 'Unread')
              : const Icon(Icons.check_rounded, color: colorSuccess, size: 20),
      onTap: filed ? () => _open(context, ref) : null,
    );
  }

  /// Open the PDF, and record that it was read.
  ///
  /// The acknowledgement follows the open rather than being its own button:
  /// "seen" should mean somebody looked at it, not that they tapped a control
  /// next to it. It is also fire-and-forget — failing to record the
  /// acknowledgement must not stop the Nazim reading the document.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    AppFeedback.tap();
    try {
      // Signed at the moment of asking. The bucket is private, so there is no
      // durable link to store — see `signedFinanceReportUrl`.
      final url = await signedFinanceReportUrl(path!);
      final ok =
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        AppFeedback.showError(context,
            message: 'Nothing on this device can open that file.');
        return;
      }
      await ref
          .read(monthCloseActionsProvider.notifier)
          .acknowledge(year, month);
    } catch (_) {
      if (context.mounted) {
        AppFeedback.showError(context,
            message: 'Could not open that statement. Try again in a moment.');
      }
    }
  }
}
