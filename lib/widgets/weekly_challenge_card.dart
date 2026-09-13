import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../providers/weekly_challenge_provider.dart';
import 'icon_medallion.dart';

/// This week's challenge, and how far along the reader is.
///
/// ⚠️ RENDERS NOTHING WHEN THERE IS NO CHALLENGE, AND THAT IS THE COMMON CASE.
/// Most weeks may not have one. A card saying "no challenge this week" would
/// occupy the top of every member's dashboard to report the absence of a
/// feature, which is worse than the silence it replaces.
///
/// ── WHY IT SITS ABOVE THE PROGRESS BAND AND NOT INSIDE IT ─────────────────
/// The member dashboard deliberately collapsed its progress band into ONE card
/// because two cards of equal weight read as two competing scores. This is not
/// a third score: it is an instruction from the Nazim with a deadline, it
/// appears only while one is live, and it disappears again. It reads as
/// something to do, which is why it goes above the things being measured.
class WeeklyChallengeCard extends ConsumerWidget {
  const WeeklyChallengeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(currentWeeklyChallengeProvider).valueOrNull;
    // Also nothing while loading: a shimmer for a card that usually is not
    // there flashes an empty slot onto every dashboard open.
    if (c == null) return const SizedBox.shrink();

    final done = c.isComplete;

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
                  icon: done
                      ? Icons.check_circle_rounded
                      : Icons.flag_circle_rounded,
                  tone: done ? MedallionTone.solid : MedallionTone.ghost,
                  color: done ? colorSuccess : null,
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'This week, from the Nazim',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (c.description != null && c.description!.trim().isNotEmpty) ...[
              const SizedBox(height: spaceMedium),
              Text(
                c.description!,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: context.textSecondary),
              ),
            ],

            const SizedBox(height: spaceStandard),
            ClipRRect(
              borderRadius: BorderRadius.circular(radiusSmall),
              child: SizedBox(
                height: 8,
                child: Row(
                  // stretch, not centre — a childless ColoredBox under loose
                  // vertical constraints collapses to nothing.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: (c.fraction * 1000).round(),
                      child: ColoredBox(
                          color: done ? colorSuccess : context.accent),
                    ),
                    Expanded(
                      flex: 1000 - (c.fraction * 1000).round(),
                      // insetSurface, NOT hairline — in dark mode hairline is a
                      // saturated blue, so an empty bar reads as a full one.
                      child: ColoredBox(color: context.insetSurface),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: spaceSmall),
            Text(
              // ⚠️ THE UNIT IS STATED. The same mistake the streak ladder made
              // for months was a bare number nobody could interpret — "7" that
              // turned out to mean gatherings, not days.
              done
                  ? 'Done — ${c.progress} of ${c.target} gatherings attended.'
                  : '${c.progress} of ${c.target} gatherings attended. '
                      '${c.remaining} to go.',
              style: AppTextStyles.labelSmall.copyWith(
                color: done ? colorSuccess : context.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
