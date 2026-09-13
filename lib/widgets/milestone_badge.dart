import 'package:flutter/material.dart';
import '../app/theme.dart';

/// Streak tiers, counted in PROGRAMMES ATTENDED IN A ROW.
///
/// ⚠️ THESE USED TO BE DAYS, AND THAT WAS A LIE THE WHOLE APP REPEATED.
///
/// `recalculate_engagement()` (99d) builds the streak by walking a member's
/// attendance records newest-first and incrementing ONCE PER RECORD while the
/// gap to the previous one is 14 days or less. So `streak` is a count of
/// consecutive programmes, never a count of days — a member who attends every
/// week for a year has a streak of about 52, not 365.
///
/// The old tiers were 7 / 30 / 100 "days" compared against that programme
/// count. "Hundred Days" therefore needed a hundred consecutive programmes —
/// roughly two years of weekly attendance — while claiming to be about three
/// months. The top tier was effectively unreachable and every label was wrong.
///
/// Worse, it was a SECOND ladder: `achievements` (99d §seed) already awards at
/// 1 / 3 / 10 / 25 / 50 programmes, server-side, with correct wording. A member
/// saw "Three in a Row" and "One Week" side by side with no way to know the two
/// were counting different things.
///
/// These tiers now mirror the achievement thresholds exactly, so the client
/// ladder and the server ladder are the same ladder shown twice.
///
/// ⚠️ THESE FOUR COLOURS DO NOT FOLLOW THE SEASON. A tier is a rank, and a
/// rank is read by its colour at a glance across the whole ladder — cyan below
/// blue below violet below red. Re-tinting the ladder in Ramadan would leave
/// four steps that no longer sort, for three weeks a year.
enum Milestone {
  three(3, 'Three in a Row', Icons.local_fire_department_rounded, colorAccent),
  ten(10, 'Ten Strong', Icons.whatshot_rounded, colorPrimary),
  twentyFive(25, 'Twenty-Five', Icons.military_tech_rounded, colorViolet),
  fifty(50, 'Fifty', Icons.workspace_premium_rounded, colorRed);

  /// Consecutive programmes attended, matching the `streak_*` achievement
  /// codes seeded in 99d.
  final int programmes;
  final String label;
  final IconData icon;
  final Color color;
  const Milestone(this.programmes, this.label, this.icon, this.color);

  /// The highest tier reached, or null below the first threshold.
  static Milestone? reached(int streak) {
    for (final m in values.reversed) {
      if (streak >= m.programmes) return m;
    }
    return null;
  }

  /// The next tier to aim for, or null once every tier is earned.
  ///
  /// This is what makes the ladder motivating rather than decorative: a member
  /// on 7 should be told they are 3 away from Ten Strong, not shown four discs
  /// and left to work it out.
  static Milestone? next(int streak) {
    for (final m in values) {
      if (streak < m.programmes) return m;
    }
    return null;
  }
}

/// A reached milestone, shown on the member profile and badges tab.
///
/// [locked] renders the tier greyed out so a member can see what is ahead —
/// showing nothing at all makes the progression invisible.
class MilestoneBadge extends StatelessWidget {
  final Milestone milestone;
  final bool locked;

  const MilestoneBadge({
    required this.milestone,
    this.locked = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final color = locked ? context.textSecondary : milestone.color;

    return Semantics(
      label: locked
          ? '${milestone.label} milestone, locked. '
              'Attend ${milestone.programmes} programmes in a row to earn it.'
          : '${milestone.label} milestone earned',
      child: Container(
        padding: const EdgeInsets.all(spaceMedium),
        decoration: BoxDecoration(
          color: color.withValues(alpha: locked ? 0.04 : 0.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: locked ? 0.15 : 0.35)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              locked ? Icons.lock_outline_rounded : milestone.icon,
              color: color,
              size: 28,
            ),
            const SizedBox(height: spaceSmall),
            Text(
              milestone.label,
              style: AppTextStyles.labelSmall.copyWith(color: color),
              textAlign: TextAlign.center,
            ),
            Text(
              '${milestone.programmes} in a row',
              style: AppTextStyles.labelSmall.copyWith(
                color: color.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
