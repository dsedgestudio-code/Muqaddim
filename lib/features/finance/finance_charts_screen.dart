import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../providers/budget_provider.dart';
import '../../providers/circle_ledger_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/budget_bar.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import 'year_strip.dart';

/// Finance, drawn — BUILD_18 items 25 and 46.
///
/// ── WHY A PAGE OF CHARTS AT ALL ───────────────────────────────────────────
///
/// Every finance figure in this app is already reachable. What is not reachable
/// is the SHAPE: whether the year is trending up or down, whether one month
/// carried the rest, and whether spending is running ahead of what came in.
/// Those are questions a column of numbers answers badly however well it is
/// laid out — the reader has to hold twelve figures in their head and do the
/// comparison themselves.
///
/// ── AND WHY OVERSPEND LIVES HERE ──────────────────────────────────────────
///
/// Item 25 asks for a credit-and-debit view that makes going over budget
/// visible. Overspending is the one finance fact that is invisible from a
/// balance: a branch can be comfortably in credit and still have broken three
/// ceilings, because a ceiling is a promise about a category and the balance
/// only knows the total. So the running balance and the broken ceilings sit on
/// one page, in that order — how much is left, then what was overspent to
/// leave it there.
///
/// ── NO CHART LIBRARY ──────────────────────────────────────────────────────
///
/// `fl_chart` was removed in an earlier pass for being declared and imported by
/// nothing. Everything here is composed from what the app already draws: the
/// existing [YearStrip] paired bars, the existing [BudgetBar], and one small
/// CustomPaint for the running line. Re-adding a charting dependency to draw a
/// single polyline would be a megabyte for forty lines of painter.
class FinanceChartsScreen extends ConsumerStatefulWidget {
  const FinanceChartsScreen({super.key});

  @override
  ConsumerState<FinanceChartsScreen> createState() =>
      _FinanceChartsScreenState();
}

class _FinanceChartsScreenState extends ConsumerState<FinanceChartsScreen> {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;

  @override
  Widget build(BuildContext context) {
    final flowAsync = ref.watch(yearFlowProvider(_year));
    final budgetsAsync = ref.watch(budgetsForMonthProvider(_year, _month));
    final categoriesAsync = ref.watch(categoryTotalsProvider(_year, _month));

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(title: 'Charts', subtitle: '$_year at a glance'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          // ── 1. In against out, month by month ────────────────────────────
          const SectionHeader(title: 'In and out'),
          flowAsync.when(
            loading: () => const SizedBox(height: 132 + spaceLarge),
            error: (_, __) => const _Unavailable(),
            data: (months) => Padding(
              padding: const EdgeInsets.only(bottom: spaceMedium),
              child: YearStrip(
                months: months,
                selected: _month,
                onSelect: (m) => setState(() => _month = m),
              ),
            ),
          ),

          // ── 2. Where the balance actually stands ─────────────────────────
          //
          // The same twelve months, accumulated. The paired bars above answer
          // "was this month heavy"; this answers "are we ahead or behind", and
          // neither can be read off the other — a run of small deficits looks
          // like nothing on the bars and is a slope here.
          const SectionHeader(title: 'Running balance'),
          flowAsync.when(
            loading: () => const SizedBox(height: 140),
            error: (_, __) => const _Unavailable(),
            data: (months) => _RunningBalance(months: months),
          ),

          // ── 3. Ceilings, and the ones that broke ─────────────────────────
          SectionHeader(
              title: 'Budgets  ·  ${MonthChips.nameOf(_month)} $_year'),
          budgetsAsync.when(
            loading: () => const ShimmerList(itemCount: 3, itemHeight: 64),
            error: (_, __) => const _Unavailable(),
            data: (budgets) {
              if (budgets.isEmpty) {
                return const _Note('No budgets set for this month.');
              }
              // Over first, then tight, then the rest. Sorted by scope name,
              // the one row worth looking at is buried among the fifteen that
              // are fine.
              final sorted = [...budgets]..sort((a, b) {
                  if (a.isOver != b.isOver) return a.isOver ? -1 : 1;
                  return b.usedPct.compareTo(a.usedPct);
                });
              final over = sorted.where((b) => b.isOver).length;
              return Column(
                children: [
                  _Note(over == 0
                      ? 'Every ceiling held this month.'
                      : '$over ceiling${over == 1 ? '' : 's'} broken this '
                          'month.'),
                  for (final b in sorted.take(8))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: spaceScreen, vertical: spaceMicro),
                      child: BudgetBar(status: b),
                    ),
                ],
              );
            },
          ),

          // ── 4. What the money went on ────────────────────────────────────
          const SectionHeader(title: 'Where it went'),
          categoriesAsync.when(
            loading: () => const ShimmerList(itemCount: 4, itemHeight: 44),
            error: (_, __) => const _Unavailable(),
            data: (rows) {
              if (rows.isEmpty) {
                return const _Note('Nothing spent in this month yet.');
              }
              final sorted = [...rows]
                ..sort((a, b) => b.total.compareTo(a.total));
              final peak = sorted.first.total;
              return Column(
                children: [
                  for (final r in sorted.take(8))
                    _CategoryBar(
                      label: r.category,
                      value: r.total,
                      // Proportion of the LARGEST category, not of the total.
                      // Against the total, a spread of ten similar categories
                      // renders as ten identical slivers and says nothing.
                      fraction: peak <= 0 ? 0 : r.total / peak,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Cumulative net across the year, as one line.
///
/// ⚠️ THE ZERO LINE IS DRAWN. A balance chart without it is a shape with no
/// meaning — the whole question is which side of zero the line is on, and a
/// chart that only shows "going down" reads as a crisis whether the branch has
/// ten rupees or ten lakh.
class _RunningBalance extends StatelessWidget {
  final List<MonthFlow> months;

  const _RunningBalance({required this.months});

  @override
  Widget build(BuildContext context) {
    var running = 0.0;
    final series = <double>[];
    for (final m in months) {
      running += m.inflow - m.outflow;
      series.add(running);
    }

    if (series.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceSmall, spaceScreen, spaceMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Year to date: ${pkr(series.last)}',
            style: AppTextStyles.headlineMedium.copyWith(
                color: series.last < 0 ? colorOutflow : colorInflow),
          ),
          const SizedBox(height: spaceSmall),
          SizedBox(
            height: 96,
            child: CustomPaint(
              size: Size.infinite,
              painter: _BalancePainter(
                series: series,
                line: series.last < 0 ? colorOutflow : colorInflow,
                axis: context.textMuted,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(MonthChips.nameOf(1), style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
              Text(MonthChips.nameOf(12), style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalancePainter extends CustomPainter {
  final List<double> series;
  final Color line;
  final Color axis;

  const _BalancePainter({
    required this.series,
    required this.line,
    required this.axis,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // The scale always includes zero, so the axis is ON the canvas rather than
    // implied off the top or bottom of it.
    var lo = 0.0;
    var hi = 0.0;
    for (final v in series) {
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    // A flat year at exactly zero would divide by zero; a nominal range puts
    // the line on the axis rather than nowhere.
    final span = (hi - lo) == 0 ? 1.0 : (hi - lo);

    double y(double v) => size.height - ((v - lo) / span) * size.height;
    double x(int i) => series.length == 1
        ? size.width / 2
        : (i / (series.length - 1)) * size.width;

    canvas.drawLine(
      Offset(0, y(0)),
      Offset(size.width, y(0)),
      Paint()
        ..color = axis
        ..strokeWidth = 1,
    );

    final path = Path()..moveTo(x(0), y(series.first));
    for (var i = 1; i < series.length; i++) {
      path.lineTo(x(i), y(series[i]));
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // The last point is marked because it is the only one anybody looks up.
    canvas.drawCircle(
      Offset(x(series.length - 1), y(series.last)),
      4,
      Paint()..color = line,
    );
  }

  @override
  bool shouldRepaint(_BalancePainter old) =>
      old.series != series || old.line != line || old.axis != axis;
}

class _CategoryBar extends StatelessWidget {
  final String label;
  final double value;
  final double fraction;

  const _CategoryBar({
    required this.label,
    required this.value,
    required this.fraction,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMicro),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                ),
                Text(pkr(value), style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
              ],
            ),
            const SizedBox(height: spaceMicro),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fraction.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: context.insetSurface,
                valueColor: const AlwaysStoppedAnimation(colorOutflow),
              ),
            ),
          ],
        ),
      );
}

class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, 0, spaceScreen, spaceStandard),
        child: Text(text,
            style: AppTextStyles.bodyMedium
                .copyWith(color: context.textSecondary)),
      );
}

/// One section failing must not take the page down with it — each chart reads
/// a different provider, and a broken budget query says nothing about whether
/// the year strip can be drawn.
class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) =>
      const _Note('Could not load this one. Pull down to try again.');
}
