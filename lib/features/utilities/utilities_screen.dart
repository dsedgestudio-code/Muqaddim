import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/islamic_calendar.dart';
import '../../widgets/app_card.dart';
import '../../widgets/geometric_pattern_overlay.dart';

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
      appBar: const AppHeader(title: 'Utilities'),
      body: Stack(
        children: [
          // Utility screens carry the pattern at 20–25% (rule 7).
          const Positioned.fill(
            child: GeometricPatternOverlay(
              opacity: 0.22,
              variant: PatternVariant.geo,
              color: colorAccent,
            ),
          ),
          ListView(
            padding: const EdgeInsets.symmetric(vertical: spaceStandard),
            children: [
              if (season != IslamicSeason.none)
                _SeasonBanner(season: season),

              const Padding(
                padding: EdgeInsets.fromLTRB(
                    spaceScreen, spaceSmall, spaceScreen, spaceStandard),
                child: Text(
                  'These work with no internet connection.',
                  style: AppTextStyles.labelSmall,
                ),
              ),

              AppCard(
                title: 'Prayer Times',
                subtitle: 'Today\'s five prayers and the countdown to the next',
                leading: const Icon(Icons.mosque_outlined, color: colorPrimary),
                trailing:
                    const Icon(Icons.chevron_right, color: colorTextSecondary),
                onTap: () => context.go('${Routes.utilities}/prayer'),
              ),
              AppCard(
                title: 'Qibla',
                subtitle: 'The direction of the Kaaba from where you are',
                leading:
                    const Icon(Icons.explore_outlined, color: colorPrimary),
                trailing:
                    const Icon(Icons.chevron_right, color: colorTextSecondary),
                onTap: () => context.go('${Routes.utilities}/qibla'),
              ),
              AppCard(
                title: 'Islamic Date',
                subtitle: 'Today\'s Hijri date and the month calendar',
                leading: const Icon(Icons.calendar_month_outlined,
                    color: colorPrimary),
                trailing:
                    const Icon(Icons.chevron_right, color: colorTextSecondary),
                onTap: () => context.go('${Routes.utilities}/date'),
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
          color: colorSkyLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorAccentLight),
        ),
        child: Row(
          children: [
            const Icon(Icons.nightlight_round, color: colorPrimary, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                season.greeting,
                style: AppTextStyles.bodyLarge.copyWith(color: colorNavy),
              ),
            ),
          ],
        ),
      );
}
