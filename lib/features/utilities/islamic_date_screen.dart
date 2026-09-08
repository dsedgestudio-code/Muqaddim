import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/islamic_calendar.dart';
import '../../widgets/geometric_pattern_overlay.dart';

/// Today's Hijri date, and the month around it.
///
/// ⚠️ OFFLINE (rule 14). `hijri` is a lookup over the Umm al-Qura tables — no
/// network call, and no permission either, which makes this the one utility
/// that can never fail to load.
class IslamicDateScreen extends StatefulWidget {
  const IslamicDateScreen({super.key});

  @override
  State<IslamicDateScreen> createState() => _IslamicDateScreenState();
}

class _IslamicDateScreenState extends State<IslamicDateScreen> {
  final _today = HijriCalendar.now();
  late int _year = _today.hYear;
  late int _month = _today.hMonth;

  /// The Eid greeting shows once a day, so the gate is decided on first build
  /// and not re-read — otherwise a rebuild mid-fade would re-arm it.
  late final bool _showGreeting = _claimGreetingForToday();

  /// True at most once per calendar day.
  ///
  /// The spec asks for the greeting on first open of the day; without a stored
  /// marker it would replay on every visit and become something to dismiss
  /// rather than something to enjoy.
  bool _claimGreetingForToday() {
    if (seasonToday().isEid == false) return false;

    final box = Hive.box('settings');
    final today = DateTime.now().toIso8601String().split('T').first;
    if (box.get('eid_greeting_shown') == today) return false;

    box.put('eid_greeting_shown', today);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final season = seasonToday();
    final gregorianToday = DateTime.now();
    final cells = hijriMonthGrid(_year, _month);
    final monthCal = HijriCalendar()
      ..hYear = _year
      ..hMonth = _month
      ..hDay = 1;

    return Scaffold(
      appBar: const AppHeader(title: 'Islamic Date'),
      body: Stack(
        children: [
          const Positioned.fill(
            child: GeometricPatternOverlay(
              opacity: 0.22,
              variant: PatternVariant.geo,
              color: colorAccent,
            ),
          ),
          ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              _TodayCard(today: _today, gregorian: gregorianToday, season: season),
              const SizedBox(height: spaceLarge),
              _MonthHeader(
                label: '${monthCal.getLongMonthName()} $_year AH',
                arabic: hijriMonthArabic[_month] ?? '',
                onPrevious: () => setState(() {
                  final (y, m) = previousHijriMonth(_year, _month);
                  _year = y;
                  _month = m;
                }),
                onNext: () => setState(() {
                  final (y, m) = nextHijriMonth(_year, _month);
                  _year = y;
                  _month = m;
                }),
              ),
              _MonthGrid(
                cells: cells,
                todayHijriDay:
                    (_year == _today.hYear && _month == _today.hMonth)
                        ? _today.hDay
                        : null,
              ),
            ],
          ),

          // Eid only. Ramadan lasts a month and gets the card treatment above;
          // a full-screen overlay every day for thirty days would be an
          // obstacle, not a greeting.
          if (_showGreeting)
            Positioned.fill(child: _EidGreeting(season: season)),
        ],
      ),
    );
  }
}

/// The large date, with Ramadan and Eid changing its colour and its icon.
class _TodayCard extends StatelessWidget {
  final HijriCalendar today;
  final DateTime gregorian;
  final IslamicSeason season;

  const _TodayCard({
    required this.today,
    required this.gregorian,
    required this.season,
  });

  @override
  Widget build(BuildContext context) {
    final special = season != IslamicSeason.none;

    return Container(
      margin: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, 0),
      decoration: BoxDecoration(
        // ⚠️ THE GRADIENT, NOT A FLAT `colorNavy`. Two reasons, and the second
        // only appeared with the Midnight Blue rebuild:
        //
        //  * it matches the prayer screen's banner, so the two utility screens
        //    read as one place rather than two;
        //  * flat `colorNavy` (#03045E) against the new dark ground (#02060E)
        //    is a card you cannot see the edge of. `headerGradient` is
        //    theme-aware and resolves correctly in both.
        gradient: context.headerGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: shadowCard,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: const GeometricPatternOverlay(
                opacity: 0.22,
                variant: PatternVariant.hero,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(spaceLarge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (special) ...[
                  Row(
                    children: [
                      Icon(
                        season == IslamicSeason.ramadan
                            ? Icons.nightlight_round
                            : Icons.celebration_outlined,
                        color: colorAccentLight,
                        size: 18,
                      ),
                      const SizedBox(width: spaceSmall),
                      Text(season.greeting,
                          style: AppTextStyles.labelLarge
                              .copyWith(color: colorAccentLight)),
                    ],
                  ),
                  const SizedBox(height: spaceMedium),
                ],
                // ⚠️ EXPLICIT WHITE. `AppTextStyles.displayLarge` carries
                // `color: colorTextPrimary`, which IS `colorNavy` — the exact
                // colour this card was painted. The largest element on the
                // Islamic date screen was navy on navy: a 1:1 contrast ratio,
                // invisible, and it read as a layout bug rather than a colour
                // one because the number simply was not there.
                Text('${today.hDay}',
                    style:
                        AppTextStyles.displayLarge.copyWith(color: colorWhite)),
                Text(
                  today.getLongMonthName(),
                  style: AppTextStyles.headlineLarge
                      .copyWith(color: colorAccentLight),
                ),
                Text(
                  hijriMonthArabic[today.hMonth] ?? '',
                  // The Arabic name is the month's own name, so it is set
                  // right-to-left rather than dropped into a left-to-right run.
                  textDirection: TextDirection.rtl,
                  style: AppTextStyles.headlineMedium
                      .copyWith(color: colorWhite),
                ),
                const SizedBox(height: spaceSmall),
                Text('${today.hYear} AH',
                    style:
                        AppTextStyles.bodyLarge.copyWith(color: colorWhite)),
                const SizedBox(height: spaceStandard),
                Text(
                  DateFormat('EEEE, d MMMM y').format(gregorian),
                  style: AppTextStyles.labelSmall
                      .copyWith(color: colorAccentLight),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final String label;
  final String arabic;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _MonthHeader({
    required this.label,
    required this.arabic,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: spaceSmall),
        child: Row(
          children: [
            IconButton(
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous month',
            ),
            Expanded(
              child: Column(
                children: [
                  Text(label,
                      style: AppTextStyles.headlineMedium
                          .copyWith(color: context.textPrimary)),
                  Text(arabic,
                      textDirection: TextDirection.rtl,
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                ],
              ),
            ),
            IconButton(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Next month',
            ),
          ],
        ),
      );
}

class _MonthGrid extends StatelessWidget {
  final List<HijriCell> cells;

  /// Highlighted when the grid is showing the current Hijri month.
  final int? todayHijriDay;

  const _MonthGrid({required this.cells, required this.todayHijriDay});

  /// Monday-first, matching `DateTime.weekday` and the grid offset in
  /// [hijriMonthGrid].
  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
        child: Column(
          children: [
            Row(
              children: [
                for (final d in _weekdays)
                  Expanded(
                    child: Center(
                      child: Text(d, style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: spaceSmall),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 1,
              ),
              itemCount: cells.length,
              itemBuilder: (_, i) {
                final cell = cells[i];
                if (cell.day == null) return const SizedBox.shrink();

                final isToday = cell.day == todayHijriDay;
                // A Friday deserves marking; it is the congregational day.
                final isFriday = cell.gregorian?.weekday == DateTime.friday;

                return Center(
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isToday ? colorAccent : null,
                      shape: BoxShape.circle,
                      border: isFriday && !isToday
                          ? Border.all(color: colorAccentLight)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${cell.day}',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: isToday
                            ? colorWhite
                            : Theme.of(context).colorScheme.onSurface,
                        fontWeight: isToday ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
}

/// Fades in, holds for two seconds, fades out. No button — the spec is
/// explicit that it should not need dismissing.
class _EidGreeting extends StatefulWidget {
  final IslamicSeason season;

  const _EidGreeting({required this.season});

  @override
  State<_EidGreeting> createState() => _EidGreetingState();
}

class _EidGreetingState extends State<_EidGreeting> {
  double _opacity = 0;

  @override
  void initState() {
    super.initState();
    // Fade in on the frame after mount — starting at 1 would skip the fade.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _opacity = 1);
    });
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        // Never blocks a tap: the greeting is decoration over a working screen,
        // and two seconds of a dead calendar would feel like a freeze.
        child: AnimatedOpacity(
          opacity: _opacity,
          duration: const Duration(milliseconds: 600),
          onEnd: () {
            if (!mounted || _opacity == 0) return;
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) setState(() => _opacity = 0);
            });
          },
          child: ColoredBox(
            color: colorNavy.withValues(alpha: 0.92),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.celebration,
                      size: 72, color: colorAccentLight),
                  const SizedBox(height: spaceLarge),
                  Text(widget.season.greeting,
                      style: AppTextStyles.displayLarge),
                  const SizedBox(height: spaceSmall),
                  Text(widget.season.subtitle,
                      style: AppTextStyles.bodyLarge
                          .copyWith(color: colorAccentLight)),
                ],
              ),
            ),
          ),
        ),
      );
}
