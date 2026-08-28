import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../providers/circle_ledger_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/shimmer_list.dart';
import 'year_strip.dart';

/// Where the money comes from and where it goes — by CIRCLE, and by CATEGORY.
///
/// Two views of one question, so they share a screen. "By circle" answers who
/// carries the org; "by category" answers what the org spends on. Splitting
/// them across two destinations would mean two navigations to compare a
/// circle's spend against the category it went to.
///
/// The circle axis is the org's real shape — pockets belong to circles, so a
/// pocket's spend rolls up to its parent and the pocket is never the unit of
/// account. Both tabs read views the backend has always had and the app had
/// never once selected from.
///
/// Dense on purpose. The dashboard is the calm surface; this is a working
/// screen, and a Finance Roufka comparing eight circles wants them all in one
/// screenful, not one per card.
class FinanceBreakdownScreen extends ConsumerStatefulWidget {
  const FinanceBreakdownScreen({super.key});

  @override
  ConsumerState<FinanceBreakdownScreen> createState() =>
      _FinanceBreakdownScreenState();
}

class _FinanceBreakdownScreenState extends ConsumerState<FinanceBreakdownScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;

  /// Null month = the whole year. A year view is what answers "which circle
  /// carries this org"; a single month is too small a sample to say.
  bool _wholeYear = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(
        title: 'Breakdown',
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'By circle'),
            Tab(text: 'By category'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceMedium, spaceScreen, 0),
            child: Row(
              children: [
                Expanded(
                  child: YearStepper(
                    year: _year,
                    onChanged: (y) => setState(() => _year = y),
                  ),
                ),
              ],
            ),
          ),
          // The year toggle only applies to the circle view. Category totals
          // come from a month-keyed view and a year mode there would need a
          // second query for no question anyone asked.
          AnimatedBuilder(
            animation: _tabs,
            builder: (context, _) => _tabs.index == 0
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: spaceScreen, vertical: spaceSmall),
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(MonthChips.nameOf(_month)),
                        ),
                        const ButtonSegment(
                            value: true, label: Text('Whole year')),
                      ],
                      selected: {_wholeYear},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) =>
                          setState(() => _wholeYear = s.first),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          // The year, above the tabs, because it scopes BOTH of them — and
          // because it doubles as the month picker. Tapping a bar selects that
          // month, which is a better scrubber than the chip row for the one
          // question the strip raises: "why was August like that".
          _YearStrip(
            year: _year,
            selected: (_tabs.index == 0 && _wholeYear) ? null : _month,
            onSelect: (m) => setState(() {
              _month = m;
              _wholeYear = false;
            }),
          ),
          AnimatedBuilder(
            animation: _tabs,
            builder: (context, _) => (_tabs.index == 1 || !_wholeYear)
                ? MonthChips(
                    selected: _month,
                    onSelected: (m) => setState(() => _month = m),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _CircleTab(
                    year: _year, month: _wholeYear ? null : _month),
                _CategoryTab(year: _year, month: _month),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// By circle
// ═══════════════════════════════════════════════════════════════════════════

class _CircleTab extends ConsumerWidget {
  final int year;
  final int? month;

  const _CircleTab({required this.year, required this.month});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(circleLedgerProvider(year, month));

    return async.when(
      loading: () => const ShimmerList(itemHeight: 96),
      error: (e, _) => ErrorState.fromError(
          e, () => ref.invalidate(circleLedgerProvider(year, month))),
      data: (rows) {
        if (rows.isEmpty) {
          return const EmptyState(
            illustration: EmptyStateArt.donations,
            title: 'Nothing logged yet',
            subtitle:
                'Once Aanat, Fund or expenses are logged against a circle, '
                'the contribution picture builds itself here.',
          );
        }

        // The scale every bar is drawn against. One shared maximum, so bar
        // length is comparable BETWEEN circles — a per-row max would make the
        // smallest circle look as full as the largest.
        final peak = rows
            .map((r) => r.totalIn > r.totalOut ? r.totalIn : r.totalOut)
            .fold<double>(0, (a, b) => a > b ? a : b);

        return ListView(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, spaceSmall, spaceScreen, spaceXL),
          children: [
            for (final r in rows) _CircleRow(row: r, peak: peak),
            const SizedBox(height: spaceMedium),
            Text(
              'Zakat and Markaz are held and remitted centrally, so they sit '
              'under Org-level along with Bazm, Nazim and direct spend. Every '
              'row together equals the month on the dashboard.',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary),
            ),
          ],
        );
      },
    );
  }
}

class _CircleRow extends StatelessWidget {
  final CircleLedgerRow row;
  final double peak;

  const _CircleRow({required this.row, required this.peak});

  @override
  Widget build(BuildContext context) {
    final name = row.circleName ?? 'Org-level';

    return Container(
      margin: const EdgeInsets.only(bottom: spaceSmall),
      padding: const EdgeInsets.all(spaceMedium),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconMedallion(
                icon: row.isOrgLevel
                    ? Icons.account_balance_rounded
                    : Icons.groups_rounded,
                tone: row.isOrgLevel
                    ? MedallionTone.ghost
                    : MedallionTone.wash,
                size: MedallionSize.small,
              ),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Text(name,
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: context.textPrimary)),
              ),
              Text(
                pkr(row.net),
                style: AppTextStyles.numberInline.copyWith(
                  color: row.isPositive ? context.accent : colorRed,
                ),
              ),
            ],
          ),
          const SizedBox(height: spaceMedium),

          // Two bars against one shared scale, in over out. Reading a circle
          // is then a glance: a long top bar and a short bottom one is a
          // circle that funds itself.
          _Bar(value: row.totalIn, peak: peak, color: colorInflow),
          const SizedBox(height: spaceMicro),
          _Bar(value: row.totalOut, peak: peak, color: colorOutflow),

          const SizedBox(height: spaceSmall),
          Wrap(
            spacing: spaceMedium,
            runSpacing: spaceMicro,
            children: [
              _Chip('In', row.totalIn, colorInflow),
              _Chip('Out', row.totalOut, colorOutflow),
              if (row.inAanat > 0) _Chip('Aanat', row.inAanat, null),
              if (row.inZaati > 0) _Chip('Zaati', row.inZaati, null),
              if (row.inFund > 0) _Chip('Fund', row.inFund, null),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double value;
  final double peak;
  final Color color;

  const _Bar({required this.value, required this.peak, required this.color});

  @override
  Widget build(BuildContext context) {
    // peak is 0 when a period has movement in neither direction; guard it
    // rather than dividing, which would make every bar NaN-wide and throw.
    final fraction = peak <= 0 ? 0.0 : (value / peak).clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(radiusSmall),
      child: SizedBox(
        height: 6,
        child: Row(
          // stretch, not the default centre — a childless ColoredBox under
          // loose vertical constraints collapses to zero height. See the same
          // note on the dashboard's flow bar.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: (fraction * 1000).round(),
              child: ColoredBox(color: color),
            ),
            Expanded(
              flex: 1000 - (fraction * 1000).round(),
              // insetSurface, not hairline — inside a card, dark mode's
              // hairline is saturated enough that an empty track reads as a
              // full bar. See the member streak card for the same fix.
              child: ColoredBox(color: context.insetSurface),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final double amount;
  final Color? dot;

  const _Chip(this.label, this.amount, this.dot);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: spaceMicro),
          ],
          Text('$label ',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary)),
          Text(amountOnly(amount), style: AppTextStyles.numberInline
                  .copyWith(color: context.textPrimary)),
        ],
      );
}

// ═══════════════════════════════════════════════════════════════════════════
// By category
// ═══════════════════════════════════════════════════════════════════════════

class _CategoryTab extends ConsumerWidget {
  final int year;
  final int month;

  const _CategoryTab({required this.year, required this.month});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(categoryTotalsProvider(year, month));

    return async.when(
      loading: () => const ShimmerList(itemHeight: 64),
      error: (e, _) => ErrorState.fromError(
          e, () => ref.invalidate(categoryTotalsProvider(year, month))),
      data: (rows) {
        if (rows.isEmpty) {
          return EmptyState(
            illustration: EmptyStateArt.reports,
            title: 'No spend in ${MonthChips.nameOf(month)}',
            subtitle: 'Categories appear here as expenses are logged.',
          );
        }

        final total = rows.fold<double>(0, (t, r) => t + r.total);
        final peak = rows.first.total;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, spaceSmall, spaceScreen, spaceXL),
          children: [
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: spaceMedium),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(r.category,
                              style: AppTextStyles.bodyMedium
                                  .copyWith(color: context.textPrimary)),
                        ),
                        Text(
                          // Share of the month, not just the figure. "Transport
                          // 12,400" means little; "31% of everything spent"
                          // is the sentence a Finance Roufka acts on.
                          '${(r.total / total * 100).round()}%',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: context.textSecondary),
                        ),
                        const SizedBox(width: spaceMedium),
                        Text(pkr(r.total),
                            style: AppTextStyles.numberInline
                                .copyWith(color: context.textPrimary)),
                      ],
                    ),
                    const SizedBox(height: spaceSmall),
                    _Bar(value: r.total, peak: peak, color: colorOutflow),
                  ],
                ),
              ),
            Divider(color: context.hairline),
            Padding(
              padding: const EdgeInsets.only(top: spaceSmall),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Total — ${MonthChips.nameOf(month)}',
                        style: AppTextStyles.bodyLarge
                            .copyWith(color: context.textPrimary)),
                  ),
                  Text(pkr(total),
                      style: AppTextStyles.numberMedium
                          .copyWith(color: colorOutflow)),
                ],
              ),
            ),
            const SizedBox(height: spaceMedium),
            Text(
              'A split expense is counted by its lines, not by its parent, so '
              'these add up to the month even when one receipt covered three '
              'categories.',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary),
            ),
          ],
        );
      },
    );
  }
}

/// The year strip, with its own loading state.
///
/// Separate so a slow year query cannot hold up the tab bodies — the two tabs
/// have their own providers and should render the moment they can.
class _YearStrip extends ConsumerWidget {
  final int year;
  final int? selected;
  final ValueChanged<int> onSelect;

  const _YearStrip({
    required this.year,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(yearFlowProvider(year));

    return async.when(
      // A fixed-height placeholder, not a spinner: the strip is 132pt tall and
      // letting it collapse would jump the tabs up and back down on every year
      // change.
      loading: () => const SizedBox(height: 132 + spaceLarge),
      error: (_, __) => const SizedBox(height: 132 + spaceLarge),
      data: (months) => Padding(
        padding: const EdgeInsets.only(top: spaceMedium),
        child: YearStrip(
          months: months,
          selected: selected,
          onSelect: onSelect,
        ),
      ),
    );
  }
}
