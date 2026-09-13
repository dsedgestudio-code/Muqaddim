import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../core/money.dart';
import '../models/budget.dart';

/// Budget, spent, remaining — the three numbers the Finance spec asks for,
/// as one bar.
///
/// A bar rather than a ring: a ceiling is a length you fill, and it can be
/// EXCEEDED. A ring has nowhere to put 120% — it just closes and looks like
/// 100, which is the one reading that must never be ambiguous here. The bar
/// keeps going and turns red.
class BudgetBar extends StatelessWidget {
  final BudgetStatus status;

  /// Shown above the bar. Off for a screen that already names the scope.
  final bool showScopeName;

  final VoidCallback? onTap;

  const BudgetBar({
    required this.status,
    this.showScopeName = true,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final colour = status.isOver
        ? colorRed
        : status.isTight
            ? colorWarning
            : colorSuccess;

    // One sentence instead of five fragments. Without this a screen reader
    // read "Programmes", "Over", "PKR 8,000", "PKR 9,500", "PKR 1,500" as
    // unrelated items and left the listener to assemble the meaning. The
    // figures are still on screen for everyone else; this is the spoken form.
    return Semantics(
      container: true,
      label: [
        showScopeName ? status.scopeName : 'Budget',
        status.isOver
            ? 'over budget by ${pkr(status.remaining.abs())}'
            : '${status.usedPct} percent used, '
                '${pkr(status.remaining)} left',
        'of ${pkr(status.budget)}',
      ].join(', '),
      child: Material(
      color: context.cardSurface,
      borderRadius: BorderRadius.circular(radiusCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(radiusCard),
        onTap: onTap == null
            ? null
            : () {
                AppFeedback.tap();
                onTap!();
              },
        child: Container(
          padding: const EdgeInsets.all(spaceStandard),
          decoration: BoxDecoration(
            // The fill belongs here as well as on the Material above — a
            // BoxDecoration paints shadow first, fill second, so an unfilled
            // box draws its own shadow across the surface behind it. See the
            // same note in progress_card.dart.
            color: context.cardSurface,
            borderRadius: BorderRadius.circular(radiusCard),
            border: Border.all(
              color: status.isOver
                  ? colorRed.withValues(alpha: 0.4)
                  : context.hairline,
            ),
            boxShadow: context.shadowCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (showScopeName)
                    Expanded(
                      child: Text(
                        status.scopeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.textPrimary),
                      ),
                    )
                  else
                    Expanded(
                      child: Text('Budget',
                          style: AppTextStyles.headlineMedium
                              .copyWith(color: context.textPrimary)),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: spaceSmall, vertical: 2),
                    decoration: BoxDecoration(
                      color: colour.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(radiusPill),
                    ),
                    child: Text(
                      status.isOver ? 'Over' : '${status.usedPct}%',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: colour,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: spaceMedium),

              // ⚠️ THE BAR IS DECORATION TO A SCREEN READER, AND THAT IS FINE
              // — the "Over"/"N%" pill above and the figures below already
              // state the meaning in words, so colour is never carrying it
              // alone. What was missing is that those parts were announced as
              // four unrelated fragments. `ExcludeSemantics` drops the bar and
              // the card is labelled as one sentence, further down.
              ExcludeSemantics(
                child: ClipRRect(
                borderRadius: BorderRadius.circular(radiusPill),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: (status.usedPct / 100).clamp(0.0, 1.0)),
                  duration: 700.ms,
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 10,
                    backgroundColor: context.insetSurface,
                    valueColor: AlwaysStoppedAnimation(colour),
                  ),
                ),
                ),
              ),
              const SizedBox(height: spaceMedium),

              Row(
                children: [
                  _Figure(label: 'Budget', value: pkr(status.budget)),
                  _Figure(label: 'Spent', value: pkr(status.spent)),
                  _Figure(
                    label: status.isOver ? 'Over by' : 'Left',
                    value: pkr(status.remaining.abs()),
                    colour: status.isOver ? colorRed : null,
                  ),
                ],
              ),

              if (status.note != null && status.note!.isNotEmpty) ...[
                const SizedBox(height: spaceSmall),
                Text(status.note!,
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary)),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final String value;
  final Color? colour;

  const _Figure({required this.label, required this.value, this.colour});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary)),
            const SizedBox(height: 1),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelLarge
                  .copyWith(color: colour ?? context.textPrimary),
            ),
          ],
        ),
      );
}

/// The "no ceiling set" state.
///
/// Distinct from a zero budget on purpose: zero means the Nazim decided this
/// scope spends nothing, unset means nobody has decided anything. Showing an
/// empty bar for both would hide a decision that has not been made.
class BudgetUnset extends StatelessWidget {
  final String scopeName;

  /// Shown only to the Nazim, who is the only one who can set one.
  final VoidCallback? onSet;

  const BudgetUnset({required this.scopeName, this.onSet, super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: context.insetSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        child: Row(
          children: [
            Icon(Icons.savings_outlined, color: context.textSecondary),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                'No budget set for $scopeName this month.',
                style:
                    AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
              ),
            ),
            if (onSet != null)
              TextButton(onPressed: onSet, child: const Text('Set')),
          ],
        ),
      );
}
