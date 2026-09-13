import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/money.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/month_chips.dart';

/// Twelve months of inflow against outflow — the year at a glance.
///
/// Nothing in the app could answer "which months were heavy" or "how is the
/// year going". The Finance spec says of the velocity card "Simple. No chart.
/// Just the number and direction", and that is right for a TREND INDICATOR:
/// a sparkline of this-week-vs-last is noise. A twelve-month calendar is a
/// different question, and the only one on this surface a chart answers
/// better than a figure.
///
/// FORM: paired bars, twelve slots, ONE axis. Inflow and outflow are the same
/// unit at the same scale, so they share it — a second y-axis would be the
/// single most common charting mistake and would let any two bars be made to
/// say anything.
///
/// COLOUR: `colorInflow` (ocean) and `colorOutflow` (coral), the app's existing
/// semantic pair, validated for colour-blind separation against both surfaces —
/// ΔE 17.0 protan on light, 20.9 on dark, against a target of 8. They are not
/// decorative and are not the cockpit's one-accent rule: here the colour IS the
/// encoding, which is the case that rule exempts.
///
/// A month with no activity keeps its slot. `finance_monthly_summary` omits
/// empty months entirely, so `yearFlow` fills them — a strip that silently
/// skipped March would put April where March should be and misread every
/// comparison after it.
class YearStrip extends StatelessWidget {
  final List<MonthFlow> months;

  /// Emphasised slot — the month the screen is currently showing.
  final int? selected;

  final ValueChanged<int>? onSelect;

  const YearStrip({
    required this.months,
    this.selected,
    this.onSelect,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // One shared scale across all twenty-four bars. Per-month scaling would
    // make a PKR 900 month look identical to a PKR 900,000 one, which is the
    // opposite of what the strip is for.
    final peak = months.fold<double>(
        0,
        (m, f) => [m, f.inflow, f.outflow]
            .reduce((a, b) => a > b ? a : b));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, 0, spaceScreen, spaceMedium),
          // Legend, always — two series must never be identified by colour
          // alone. Text keeps its own ink; the swatch beside it carries the
          // identity.
          child: Row(
            children: [
              const _Swatch(color: colorInflow, label: 'In'),
              const SizedBox(width: spaceStandard),
              const _Swatch(color: colorOutflow, label: 'Out'),
              const Spacer(),
              if (peak > 0)
                Text('peak ${amountOnly(peak)}',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textMuted)),
            ],
          ),
        ),
        SizedBox(
          height: 132,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final f in months)
                Expanded(
                  child: _MonthSlot(
                    flow: f,
                    peak: peak,
                    selected: f.month == selected,
                    onTap: onSelect == null
                        ? null
                        : () {
                            AppFeedback.tap();
                            onSelect!(f.month);
                          },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthSlot extends StatelessWidget {
  final MonthFlow flow;
  final double peak;
  final bool selected;
  final VoidCallback? onTap;

  const _MonthSlot({
    required this.flow,
    required this.peak,
    required this.selected,
    required this.onTap,
  });

  /// Bars are drawn against this, not against the slot height, so the month
  /// initial and the selection pill always have room.
  static const double _plot = 96;

  @override
  Widget build(BuildContext context) {
    double h(double v) => peak <= 0 ? 0 : (v / peak * _plot).clamp(0, _plot);

    return Semantics(
      // The strip is twenty-four coloured rectangles to a screen reader
      // otherwise. Colour is never the only channel.
      label: '${MonthChips.nameOf(flow.month)}: in ${pkr(flow.inflow)}, '
          'out ${pkr(flow.outflow)}',
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusSmall),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              height: _plot,
              // The baseline. Drawn per slot rather than once across the strip
              // so the segments abut into one continuous line without a Stack
              // guessing where the plot floor sits. Recessive by design — it
              // grounds the bars at zero and is not otherwise meant to be
              // read; without it twelve pairs appear to hang in the card.
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: context.hairline),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _Bar(height: h(flow.inflow), color: colorInflow),
                  // The 2px surface gap that keeps adjacent fills legible —
                  // without it a tall in-bar beside a tall out-bar reads as one
                  // two-tone block.
                  const SizedBox(width: 2),
                  _Bar(height: h(flow.outflow), color: colorOutflow),
                ],
              ),
            ),
            const SizedBox(height: spaceSmall),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: spaceMicro, vertical: 1),
              decoration: BoxDecoration(
                color: selected ? context.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(radiusSmall),
              ),
              child: Text(
                // One letter: twelve three-letter labels do not fit a phone,
                // and the strip is read as a shape with a scrubber, not as a
                // table of month names.
                MonthChips.nameOf(flow.month).substring(0, 1),
                style: AppTextStyles.labelSmall.copyWith(
                  color: selected ? context.onHeader : context.textMuted,
                  fontWeight: selected ? FontWeight.w600 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double height;
  final Color color;

  const _Bar({required this.height, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: 5,
        // A real zero still draws a 2px stub in the track colour, so an empty
        // month reads as "nothing here" rather than as a rendering failure —
        // the same reason the dashboard's flow bar keeps an empty state.
        height: height < 2 ? 2 : height,
        decoration: BoxDecoration(
          color: height < 2 ? context.hairline : color,
          // Rounded at the top only. The baseline is a real axis and a bar
          // that curves away from it stops being anchored to zero.
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      );
}

class _Swatch extends StatelessWidget {
  final Color color;
  final String label;

  const _Swatch({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: spaceMicro),
          Text(label,
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary)),
        ],
      );
}
