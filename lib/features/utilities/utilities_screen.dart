import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/islamic_calendar.dart';
import '../../widgets/app_card.dart';
import '../../widgets/geometric_pattern_overlay.dart';
import '../../widgets/icon_medallion.dart';

/// The three offline tools, reachable from every role's More tab.
///
/// ⚠️ EVERYTHING BEHIND THIS SCREEN WORKS IN AIRPLANE MODE (rule 14). Prayer
/// times come from `adhan`, the Hijri date from `hijri`, and the Qibla bearing
/// from the device's own compass and GPS — none of the three makes a network
/// call. That is the point of the section: a member with no signal, or no
/// credit, still has the things they need every day.
///
/// No role check. These are the only screens in the app every role shares, and
/// nothing here reads organisation data.
class UtilitiesScreen extends StatelessWidget {
  const UtilitiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final season = seasonToday();

    return Scaffold(
      backgroundColor: context.pageSurface,
      // The line that was a paragraph in the body belongs here: it qualifies
      // the whole screen, and as a body row it was the first thing read and
      // the least worth reading.
      appBar: const AppHeader(
        title: 'Utilities',
        subtitle: 'All three work with no connection',
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: GeometricPatternOverlay(
              // ⚠️ WAS 0.22 AT FULL SATURATION. Rule 7's "20–25%" was written
              // when this overlay still wrapped its SVG in an `Opacity` widget;
              // the opacity is folded into the tint now, so the same number
              // reads several times stronger and the pattern shouted over three
              // cards. Same correction `OnboardingScaffold` already carries.
              opacity: 0.10,
              variant: PatternVariant.geo,
              color: context.accent.withValues(alpha: 0.45),
            ),
          ),
          ListView(
            padding: const EdgeInsets.symmetric(vertical: spaceStandard),
            children: [
              if (season != IslamicSeason.none)
                _SeasonBanner(season: season),

              // Medallions, not bare Icons — every other list row in the app
              // frames its glyph, and `colorPrimary` on a bare icon is a
              // light-mode constant that dulls out on the dark canvas.
              AppCard(
                title: 'Prayer Times',
                subtitle: 'Today\'s five prayers and the countdown to the next',
                leading: const IconMedallion(
                    icon: Icons.mosque_rounded, tone: MedallionTone.wash),
                onTap: () => context.push('${Routes.utilities}/prayer'),
              ),
              AppCard(
                title: 'Qibla',
                subtitle: 'The direction of the Kaaba from where you are',
                leading: const IconMedallion(
                    icon: Icons.explore_rounded, tone: MedallionTone.wash),
                onTap: () => context.push('${Routes.utilities}/qibla'),
              ),
              AppCard(
                title: 'Islamic Date',
                subtitle: 'Today\'s Hijri date and the month calendar',
                leading: const IconMedallion(
                    icon: Icons.calendar_month_rounded,
                    tone: MedallionTone.wash),
                onTap: () => context.push('${Routes.utilities}/date'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A quiet line during Ramadan and Eid.
///
/// Not the full-screen greeting — that belongs on the Islamic Date screen and
/// shows once a day. A hub is somewhere people pass through, and an overlay
/// they have to wait out every time would be an obstacle, not a greeting.
class _SeasonBanner extends StatelessWidget {
  final IslamicSeason season;

  const _SeasonBanner({required this.season});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(
            spaceScreen, spaceSmall, spaceScreen, spaceSmall),
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          // Was colorSkyLight on colorAccentLight with colorNavy text — three
          // light-mode constants, so in dark mode this was a near-white band
          // across the top of the screen.
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.accent.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.nightlight_round, color: context.accent, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                season.greeting,
                style: AppTextStyles.bodyLarge
                    .copyWith(color: context.textPrimary),
              ),
            ),
          ],
        ),
      );
}
