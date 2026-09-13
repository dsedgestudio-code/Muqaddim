import 'package:flutter/material.dart';
import '../app/theme.dart';

/// Attendance streak, shown as a flame and a count.
///
/// CLAUDE.md rule 21: Necki points are private and never displayed. Streaks
/// are not points — they are safe to show, and the leaderboard shows rank and
/// streak only. This widget must never be extended to render points.
class StreakBadge extends StatelessWidget {
  final int streak;

  /// Larger treatment for a profile header vs an inline list row.
  final bool isLarge;

  const StreakBadge({required this.streak, this.isLarge = false, super.key});

  @override
  Widget build(BuildContext context) {
    // A zero streak is not an achievement — show nothing rather than a cold
    // "0 days" next to everyone who has just joined.
    if (streak <= 0) return const SizedBox.shrink();

    // Warm accent for a live streak; the milestone tiers get stronger colour.
    final color = switch (streak) {
      >= 100 => colorRed,
      >= 30 => context.accent,
      _ => context.highlight,
    };

    return Semantics(
      label: '$streak day attendance streak',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isLarge ? spaceMedium : spaceSmall,
          vertical: isLarge ? spaceSmall : spaceMicro,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_fire_department_rounded,
              size: isLarge ? 20 : 14,
              color: color,
            ),
            const SizedBox(width: spaceMicro),
            Text(
              '$streak',
              style: (isLarge
                      ? AppTextStyles.headlineMedium
                      : AppTextStyles.labelSmall)
                  .copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
