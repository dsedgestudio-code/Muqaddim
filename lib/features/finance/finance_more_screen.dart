import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/finance_report.dart';
import '../../core/money.dart';
import '../../providers/finance_provider.dart';
import '../../providers/month_close_provider.dart';
import '../../providers/zakat_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../shared/more_scaffold.dart';

/// Finance's fifth surface: Zakat, Markaz, past reports, the opening balance,
/// and the handover briefing.
class FinanceMoreScreen extends ConsumerStatefulWidget {
  const FinanceMoreScreen({super.key});

  @override
  ConsumerState<FinanceMoreScreen> createState() => _FinanceMoreScreenState();
}

class _FinanceMoreScreenState extends ConsumerState<FinanceMoreScreen> {
  bool _sharing = false;

  /// Which closed month is being rebuilt, so only its own row shows a spinner.
  (int, int)? _resending;

  @override
  Widget build(BuildContext context) {
    final year = DateTime.now().year;
    final opening = ref.watch(openingBalanceForProvider(year)).valueOrNull;
    final closed = ref.watch(closedMonthsProvider).valueOrNull ?? const [];
    final zakat = ref.watch(zakatBalanceProvider(year)).valueOrNull;

    return MoreScaffold(
      sections: [
        MoreSection('Ledgers', [
          MoreTile(
            icon: Icons.volunteer_activism_outlined,
            label: 'Zakat',
            subtitle: zakat == null
                ? 'Received and submitted.'
                : zakat.hasOutstanding
                    ? '${pkr(zakat.outstanding)} not yet sent to Markaz.'
                    : 'Settled — nothing outstanding.',
            alert: zakat?.hasOutstanding ?? false,
            onTap: () => context.push('${Routes.finance}/zakat'),
          ),
          MoreTile(
            icon: Icons.account_balance_outlined,
            label: 'Markaz',
            subtitle: 'Every submission ever made.',
            onTap: () => context.push('${Routes.finance}/markaz'),
          ),

          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budgets',
            subtitle: 'Ceiling, spent and remaining per circle and pocket.',
            onTap: () => context.push('${Routes.finance}/budgets'),
          ),

          MoreTile(
            icon: Icons.insights_outlined,
            label: 'Charts',
            subtitle: 'The year in and out, the running balance, and the '
                'ceilings that broke.',
            onTap: () => context.push('${Routes.finance}/charts'),
          ),
        ]),
        MoreSection('Closed months  ·  ${closed.length}', [
          if (closed.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              child: Text(
                'None yet. Closing a month locks its entries and produces the '
                'report for the Nazim.',
                style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
              ),
            )
          else
            for (final m in closed)
              AppCard(
                title: '${MonthChips.nameOf(m.month)} ${m.year}',
                subtitle: 'Closed ${m.closedAt.day}/${m.closedAt.month}/'
                    '${m.closedAt.year}  ·  ${pkr(m.closingBalance)}',
                leading: Icon(Icons.lock_outline, color: context.textSecondary),
                // ⚠️ THE ROW SAYS IT IS WORKING — SUGGESTIONS S6.2.
                //
                // Rebuilding a statement parses fonts and lays out a PDF: two
                // to four seconds on the phones this runs on. The row went
                // INERT while that happened (`onTap: null`) and showed nothing
                // at all, so the only feedback was a share sheet appearing
                // several seconds after a tap that had looked ignored — and
                // the natural response to that is to tap again.
                //
                // Scoped to the row being rebuilt, not all of them: `_sharing`
                // blocks every row, but only one is actually doing anything
                // and greying the rest would suggest they had failed.
                trailing: _resending == (m.year, m.month)
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.download_outlined,
                        color: context.textSecondary),
                // Reports are regenerated on demand rather than stored — there
                // is no Storage bucket, and the figures are frozen by the lock
                // anyway, so a rebuild is identical to what was sent.
                onTap: _sharing ? null : () => _resend(m.year, m.month),
              ),
        ]),
        MoreSection('Handover', [
          _HandoverCard(
            balance: ref.watch(carryForwardProvider).valueOrNull?.currentBalance,
            zakatOutstanding: zakat?.outstanding ?? 0,
            closedCount: closed.length,
          ),
        ]),
        MoreSection('Daily', [
          MoreTile(
            icon: Icons.search,
            label: 'Search',
            subtitle: 'Members, programmes and whatever else your role covers.',
            onTap: () => context.push(Routes.search),
          ),
        ]),
      ],
      admin: [
        // Set once a year, and setting it wrong moves every carry-forward
        // figure after it — which is exactly the shape of thing that should not
        // sit one row away from something you tap every day.
        MoreTile(
          icon: Icons.savings_outlined,
          label: 'Opening balance',
          subtitle: opening == null
              ? 'Not set for $year — the carry-forward starts from zero.'
              : '${pkr(opening)} for $year.',
          alert: opening == null,
          onTap: () => _setOpening(year, opening),
        ),
      ],
    );
  }

  Future<void> _resend(int year, int month) async {
    setState(() {
      _sharing = true;
      _resending = (year, month);
    });
    try {
      final data =
          await ref.read(monthlyReportDataProvider(year, month).future);
      await shareMonthlyReport(data);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not build that report.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) {
        setState(() {
          _sharing = false;
          _resending = null;
        });
      }
    }
  }

  Future<void> _setOpening(int year, double? current) async {
    final result = await showModalBottomSheet<({double amount, String? note})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _OpeningSheet(year: year, current: current),
    );
    if (result == null || !mounted) return;

    try {
      await ref.read(monthCloseActionsProvider.notifier).setOpeningBalance(
            year: year,
            amount: result.amount,
            description: result.note,
          );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save the opening balance.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

/// What an incoming Finance Rufqa needs to know on day one.
///
/// Built from live figures rather than a stored note, so it cannot be
/// out of date. The outgoing person's own note belongs on top of this, not
/// instead of it.
class _HandoverCard extends StatelessWidget {
  final double? balance;
  final double zakatOutstanding;
  final int closedCount;

  const _HandoverCard({
    required this.balance,
    required this.zakatOutstanding,
    required this.closedCount,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final zakatClear = zakatOutstanding <= 0;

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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Briefing', style: AppTextStyles.headlineMedium.copyWith(
                  color: onSurface,
                )),
            const SizedBox(height: spaceSmall),
            Text(
              'What the next Finance Rufqa inherits. Everything here is live — '
              'it is never a stale note.',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceMedium),
            _line(context, 'Current balance',
                balance == null ? '—' : pkr(balance)),
            _line(
              context,
              'Zakat outstanding',
              zakatClear ? '${pkr(0)}  ✓' : pkr(zakatOutstanding),
              alert: !zakatClear,
            ),
            _line(context, 'Months closed', '$closedCount'),
            if (!zakatClear) ...[
              const SizedBox(height: spaceSmall),
              Text(
                'Zakat must reach zero before a handover. It is money held for '
                'others, and it cannot be left as someone else\'s problem.',
                style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, String label, String value,
          {bool alert = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: spaceMicro),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary))),
            Text(
              value,
              style: AppTextStyles.bodyLarge.copyWith(
                color: alert
                    ? colorRed
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      );
}


/// Opening balance entry — Finance spec, "Opening Balance Entry".
///
/// One row per year: the funds carried in from the previous system or from the
/// outgoing Finance Rufqa. Everything the carry-forward balance is built on
/// starts here, which is why the More screen flags it red until it is set.
class _OpeningSheet extends StatefulWidget {
  final int year;
  final double? current;

  const _OpeningSheet({required this.year, this.current});

  @override
  State<_OpeningSheet> createState() => _OpeningSheetState();
}

class _OpeningSheetState extends State<_OpeningSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: widget.current == null ? '' : amountOnly(widget.current).replaceAll(',', ''));
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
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
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Opening balance ${widget.year}',
                style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceSmall),
            Text(
              'Funds carried in from the previous system or handover. Every '
              'carry-forward figure for the year is measured from this.',
              style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Amount (PKR)',
                prefixIcon: Icon(Icons.savings_outlined, size: 18),
              ),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null || n < 0) return 'Enter an amount, 0 or more';
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Where it came from (optional)',
                hintText: 'e.g. Remaining funds from the previous Rufqa',
              ),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Save',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                final note = _note.text.trim();
                Navigator.of(context).pop((
                  amount: double.parse(_amount.text.trim()),
                  note: note.isEmpty ? null : note,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}
