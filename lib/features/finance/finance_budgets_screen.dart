import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../core/money.dart';
import '../../models/budget.dart';
import '../../providers/budget_provider.dart';
import '../../widgets/budget_bar.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/progress_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// Budgets as Finance sees them — "budget per circle, actual spent, remaining".
///
/// Read-only, and that is the whole point of the screen existing separately
/// from the Nazim's: Finance is accountable for the books and needs to see
/// every ceiling, but the ceilings are the Nazim's to set. RLS agrees —
/// `budget_select` lets Finance read everything and no policy lets anyone
/// write.
///
/// Grouped by scope so a reader can answer "are the circles overspending?"
/// without reading twenty rows in mixed order.
class FinanceBudgetsScreen extends ConsumerStatefulWidget {
  const FinanceBudgetsScreen({super.key});

  @override
  ConsumerState<FinanceBudgetsScreen> createState() =>
      _FinanceBudgetsScreenState();
}

class _FinanceBudgetsScreenState extends ConsumerState<FinanceBudgetsScreen> {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(budgetsForMonthProvider(_year, _month));
    final rows = async.valueOrNull ?? const <BudgetStatus>[];

    return Scaffold(
      appBar: AppHeader(
        title: 'Budgets',
        actions: [
          CsvExportButton(
            isLoading: _exporting,
            hasData: rows.isNotEmpty,
            onExport: () => _export(rows),
          ),
        ],
      ),
      body: Column(
        children: [
          MonthChips(
            selected: _month,
            onSelected: (m) => setState(() => _month = m),
          ),
          Expanded(
            child: async.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(e,
                  () => ref.invalidate(budgetsForMonthProvider(_year, _month))),
              data: (budgets) {
                if (budgets.isEmpty) {
                  return const EmptyState(
                    illustration: EmptyStateArt.donations,
                    title: 'No budgets this month',
                    subtitle: 'The Nazim sets ceilings per circle and pocket. '
                        'Until then nothing here constrains spending.',
                  );
                }

                final over = budgets.where((b) => b.isOver).toList();
                final totalBudget =
                    budgets.fold<double>(0, (t, b) => t + b.budget);
                final totalSpent =
                    budgets.fold<double>(0, (t, b) => t + b.spent);

                return ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    _Totals(budget: totalBudget, spent: totalSpent),

                    if (over.isNotEmpty)
                      SectionHeader(
                        title: 'Over budget  ·  ${over.length}',
                        isAlert: true,
                      ),
                    for (final b in over) _row(b),

                    for (final scope in BudgetScope.values)
                      ...() {
                        final group = budgets
                            .where((b) => b.scope == scope && !b.isOver)
                            .toList();
                        if (group.isEmpty) return <Widget>[];
                        return [
                          SectionHeader(
                              title: '${scope.label}  ·  ${group.length}'),
                          for (final b in group) _row(b),
                        ];
                      }(),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BudgetStatus b) => Padding(
        padding:
            const EdgeInsets.fromLTRB(spaceScreen, 0, spaceScreen, spaceMedium),
        child: BudgetBar(status: b),
      );

  Future<void> _export(List<BudgetStatus> rows) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('budgets-$_year-$_month'),
        rows: [
          ['Scope', 'Name', 'Month', 'Budget', 'Spent', 'Remaining', 'Used %',
            'Over'],
          for (final b in rows)
            [
              b.scope.label,
              b.scopeName,
              '${b.month}/${b.year}',
              b.budget,
              b.spent,
              b.remaining,
              b.usedPct,
              b.isOver ? 'YES' : '',
            ],
        ],
        shareText: 'Muqaddim budgets — ${MonthChips.nameOf(_month)} $_year',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

/// Every ceiling added up against every rupee spent under one.
///
/// ⚠️ This is NOT the branch's total spend. Scopes with no budget set
/// contribute nothing here, so this figure answers "how are the budgeted
/// scopes doing" and never "what did we spend". The Expenses tab is the
/// authority on the latter, and the label says so.
class _Totals extends StatelessWidget {
  final double budget;
  final double spent;

  const _Totals({required this.budget, required this.spent});

  @override
  Widget build(BuildContext context) {
    final over = spent > budget;
    return Container(
      margin: const EdgeInsets.all(spaceScreen),
      padding: const EdgeInsets.all(spaceStandard),
      decoration: BoxDecoration(
        color: context.insetSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The ring leads, the figures support it. A budget is a fraction
          // before it is two amounts: "83% of the ceiling" is the sentence
          // someone acts on, and two aligned PKR figures made the reader do
          // that division themselves every time.
          //
          // Passed UNCAPPED. `_RingPainter` already clamps the arc, so a ring
          // at 140% fills once and stops rather than wrapping round to look
          // like 40% — while the number in the middle still reads 140%, which
          // is the only figure worth showing at that point. Clamping here
          // instead would have made a scope 40% over look 60% under.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ProgressRing(
                value: budget <= 0 ? 0 : spent / budget,
                color: over ? colorRed : context.accent,
                size: 88,
              ),
              const SizedBox(width: spaceStandard),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Spent against the ceiling',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary)),
                    Text(pkr(spent),
                        style: AppTextStyles.headlineLarge.copyWith(
                            color: over ? colorRed : context.textPrimary)),
                    const SizedBox(height: spaceSmall),
                    Text(
                      over
                          ? '${pkr(spent - budget)} over ${pkr(budget)}'
                          : '${pkr(budget - spent)} left of ${pkr(budget)}',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: spaceSmall),
          Text(
            'Scopes without a budget are not counted here — see Expenses for '
            'the branch total.',
            style:
                AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
          ),
        ],
      ),
    );
  }
}
