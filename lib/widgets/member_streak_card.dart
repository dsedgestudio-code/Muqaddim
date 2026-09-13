import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'icon_medallion.dart';
import 'milestone_badge.dart';

// ⚠️ THIS WIDGET WAS UNREACHABLE FOR MONTHS. It was declared in
// `member_dashboard.dart` and rendered by nothing but a design-preview
// golden: the dashboard had replaced it with a single combined progress
// card and left the class behind, complete, polished and documented, with
// no path to it from the running app. Owner instruction, 2026-09-05: wire
// it up rather than delete it — so it lives here, and the Honours screen
// renders it.
/// The member's progress card — streak, and the next rung.
///
/// Uses the design system rather than a hand-built Container: this was one of
/// the raw `BoxDecoration` + `circular(16)` + hand-rolled shadow cards that
/// made the member area look unfinished next to the revamped screens.
class MemberStreakCard extends StatelessWidget {
  final int streak;
  final int longest;

  const MemberStreakCard(
      {required this.streak, required this.longest, super.key});

  @override
  Widget build(BuildContext context) {
    final next = Milestone.next(streak);
    final alive = streak > 0;

    // Progress towards the NEXT tier, measured from the previous one — so the
    // bar restarts at each rung instead of creeping imperceptibly from 0/50.
    final prev = Milestone.reached(streak)?.programmes ?? 0;
    final span = (next?.programmes ?? prev) - prev;
    final fraction = span <= 0 ? 1.0 : ((streak - prev) / span).clamp(0.0, 1.0);

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceStandard, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
          boxShadow: context.shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconMedallion(
                  icon: Icons.local_fire_department_rounded,
                  tone: alive ? MedallionTone.solid : MedallionTone.ghost,
                  color: alive ? colorStreak : null,
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alive
                            ? '$streak in a row'
                            : 'No streak yet',
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        // The unit is stated every time. The whole reason this
                        // ladder was wrong is that nobody could tell whether
                        // "7" meant days or gatherings.
                        alive
                            ? 'Consecutive gatherings attended'
                            : 'Attend a gathering to begin one',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (next != null) ...[
              const SizedBox(height: spaceStandard),
              ClipRRect(
                borderRadius: BorderRadius.circular(radiusSmall),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    // stretch, not the default centre — a childless ColoredBox
                    // under loose vertical constraints collapses to nothing.
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: (fraction * 1000).round(),
                        child: ColoredBox(color: context.accent),
                      ),
                      Expanded(
                        flex: 1000 - (fraction * 1000).round(),
                        // insetSurface, NOT hairline. In dark mode hairline is
                        // a saturated blue, so an EMPTY bar rendered as a solid
                        // band and a brand-new member's zero progress looked
                        // like a completed one. A track has to read as a
                        // groove, which means darker than the card it sits in.
                        child: ColoredBox(color: context.insetSurface),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: spaceSmall),
              Text(
                '${next.programmes - streak} more to ${next.label}',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ] else ...[
              const SizedBox(height: spaceMedium),
              Text(
                'Every tier earned. Personal best: $longest in a row.',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ],

            // The FULL ladder is deliberately not repeated here. The old card
            // rendered it only once a tier was already reached — so the one
            // member who most needed to see what was ahead saw nothing — but
            // the fix for that is on the Badges screen, which has always shown
            // every tier unconditionally and is one cockpit tile away. Four
            // large tiles on the dashboard pushed the cockpit below the fold
            // to repeat what the line above already says in eight words.
            if (alive && longest > streak) ...[
              const SizedBox(height: spaceMedium),
              Text(
                'Personal best: $longest in a row.',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
