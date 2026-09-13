import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/finance_report.dart';
import '../../core/money.dart';
import '../../providers/finance_provider.dart';
import '../../providers/month_close_provider.dart';
import '../../widgets/lottie_player.dart';
import '../../widgets/app_header.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';

/// Closing the month: check, review, confirm.
///
/// Three steps rather than one button because closing is irreversible for
/// everyone except the Nazim. Once `month_closes` holds the period,
/// `guard_closed_month` refuses every write to it — including the Bazm
/// In-Charge's pending submissions, which is why one check blocks outright
/// while the rest only warn.
class MonthCloseScreen extends ConsumerStatefulWidget {
  const MonthCloseScreen({super.key});

  @override
  ConsumerState<MonthCloseScreen> createState() => _MonthCloseScreenState();
}

class _MonthCloseScreenState extends ConsumerState<MonthCloseScreen>
    with SingleTickerProviderStateMixin {
  late final int _year = DateTime.now().year;
  late final int _month = DateTime.now().month;

  bool _busy = false;
  bool _done = false;

  /// Drives the lock — S2.3.
  ///
  /// ⚠️ THE ASSET'S FORWARD DIRECTION IS UNLOCKING, so `reverse()` is what
  /// locks. The screen opens on a month that is still open, which is the
  /// animation's END, and closing runs it backwards to the shut padlock. Its
  /// `duration` is set by `LottiePlayer.onLoaded` once the composition is
  /// known — starting it before that would run against a zero duration and
  /// finish instantly.
  late final AnimationController _lock =
      AnimationController(vsync: this, value: 1);

  @override
  void dispose() {
    _lock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final checksAsync = ref.watch(preCloseChecksProvider(_year, _month));
    final summary = ref.watch(monthlySummaryProvider).valueOrNull;
    final report = ref.watch(monthlyReportDataProvider(_year, _month)).valueOrNull;

    return Stack(
      children: [
        Scaffold(
          appBar: AppHeader(
            title: 'Close ${MonthChips.nameOf(_month)} $_year',
          ),
          body: checksAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(
                e, () => ref.invalidate(preCloseChecksProvider(_year, _month))),
            data: (checks) => ListView(
              padding: const EdgeInsets.only(bottom: spaceXL),
              children: [
                // ⚠️ THE LOCK IS THE STATE, NOT A CELEBRATION — S2.3.
                //
                // Driven by a controller rather than played on mount, because
                // it represents where the month IS: open sits at one end,
                // closed at the other, and closing animates between them. A
                // fire-and-forget animation would replay the locking every
                // time the list scrolled it back into view.
                //
                // `_lock` starts at `value: 1` (open) and `_confirm` reverses
                // it once the database has agreed.
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: spaceStandard),
                    child: LottiePlayer(
                      asset: 'assets/lottie/premium_unlock.json',
                      size: 72,
                      controller: _lock,
                      fallbackIcon: Icons.lock_open_rounded,
                      fallbackColor: context.accent,
                    ),
                  ),
                ),
                const SectionHeader(title: 'Before closing'),
                for (final c in checks.checks) _CheckRow(check: c),

                if (!checks.canClose)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        spaceScreen, spaceSmall, spaceScreen, 0),
                    child: Text(
                      'This one has to be resolved first. Ask the Bazm '
                      'In-Charge to send the pending expenses to Finance, then '
                      'come back.',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                    ),
                  )
                else if (checks.warnings > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        spaceScreen, spaceSmall, spaceScreen, 0),
                    child: Text(
                      '${checks.warnings} thing${checks.warnings == 1 ? "" : "s"} '
                      'still open. You can close anyway — they stay open and '
                      'carry into next month.',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                    ),
                  ),

                // ── What is being locked ─────────────────────────────────
                if (summary != null && report != null) ...[
                  const SectionHeader(title: 'This month'),
                  _SummaryBlock(
                    rows: [
                      ('Opening balance', report.openingBalance),
                      ('Total inflow', summary.totalInflow),
                      ('Total outflow', summary.totalOutflow),
                    ],
                    closing: report.closingBalance,
                  ),
                  if (report.causesTotal > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          spaceScreen, spaceSmall, spaceScreen, 0),
                      child: Text(
                        '${pkr(report.causesTotal)} held for special causes is '
                        'not part of this balance.',
                        style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                      ),
                    ),
                ],

                const SizedBox(height: spaceLarge),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: PrimaryButton(
                    label: 'Close month',
                    isLoading: _busy,
                    onPressed: checks.canClose ? _confirm : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceSmall, spaceScreen, 0),
                  child: Text(
                    'Locks every entry for the month. Only the Nazim can '
                    'reopen it, and doing so is recorded.',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_done)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Month closed',
              onComplete: () {
                if (mounted) context.go(Routes.finance);
              },
            ),
          ),
      ],
    );
  }

  Future<void> _confirm() async {
    final report =
        ref.read(monthlyReportDataProvider(_year, _month)).valueOrNull;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Close ${MonthChips.nameOf(_month)} $_year?'),
        content: Text(
          report == null
              ? 'Every entry for this month will be locked.'
              : 'Closing balance ${pkr(report.closingBalance)}.\n\n'
                  'Every entry for this month will be locked. Next month opens '
                  'carrying this balance forward.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Close month'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      // The database computes and returns the closing balance — see
      // `close_month()`. The figure shown above is the client's own read of the
      // same views; if they ever differ, the stored one is right.
      await ref.read(monthCloseActionsProvider.notifier).close(_year, _month);

      // Shut the padlock, and only once the database has agreed — running it
      // on the tap would show the month locking and then, on a failure, sit
      // there locked while the entries were still editable.
      if (mounted) _lock.reverse();

      // Report AFTER the lock, so it reflects exactly what was frozen.
      final data = await ref
          .read(monthlyReportDataProvider(_year, _month).future);
      await shareMonthlyReport(data);

      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          isPendingPocketError(e)
              ? 'Pocket expenses are still with the Bazm In-Charge.'
              : e.toString().contains('already closed')
                  ? 'This month is already closed.'
                  : 'Could not close the month.',
        ),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _CheckRow extends StatelessWidget {
  final PreCloseCheck check;
  const _CheckRow({required this.check});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    // A failed blocking check is red; a failed warning is amber-ish grey. The
    // difference has to be visible before the button is pressed.
    final colour = check.passed
        ? context.highlight
        : (check.blocking ? colorRed : context.textSecondary);

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMedium),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            check.passed
                ? Icons.check_circle
                : (check.blocking ? Icons.block : Icons.error_outline),
            size: 20,
            color: colour,
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(check.label,
                    style: AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                Text(check.detail,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: check.blocking && !check.passed ? colorRed : null,
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryBlock extends StatelessWidget {
  final List<(String, double)> rows;
  final double closing;

  const _SummaryBlock({required this.rows, required this.closing});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: spaceMicro),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(r.$1, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                    ),
                    Text(pkr(r.$2),
                        style: AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                  ],
                ),
              ),
            const Divider(height: spaceLarge),
            Row(
              children: [
                Expanded(
                  child: Text('Closing balance',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                ),
                Text(pkr(closing),
                    style: AppTextStyles.numberMedium.copyWith(
                      color: closing >= 0 ? context.highlight : colorRed,
                    )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
