# BUILD_04 — Shared Widgets

Build all shared widgets before any screens. Every screen uses these.
No Supabase calls inside widgets — data comes from providers via props or Consumer.

Visual reference files for all widgets: `design_refs/` folder in project root.
Open the relevant ref image before building each widget.

---

## lib/widgets/geometric_pattern_overlay.dart

Used on: hero cards (8%), empty states (40-50%), utility screens (20-25%), onboarding (25-35%).
Hidden (0%) on data-heavy list screens (finance lists, members list, loans list).

```dart
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class GeometricPatternOverlay extends StatelessWidget {
  final double opacity;
  final PatternVariant variant;

  const GeometricPatternOverlay({
    required this.opacity,
    this.variant = PatternVariant.geo,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (opacity == 0) return const SizedBox.shrink();
    return Opacity(
      opacity: opacity,
      child: SvgPicture.asset(
        variant.assetPath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      ),
    );
  }
}

enum PatternVariant {
  geo('assets/illustrations/pattern_geo.svg'),
  hero('assets/illustrations/pattern_hero.svg'),
  radiate('assets/illustrations/pattern_radiate.svg');

  final String assetPath;
  const PatternVariant(this.assetPath);
}
```

---

## lib/widgets/hero_card.dart

Reference: `design_ref_01.jpg` (centre screen), `design_ref_11.jpg` (top section).
Appears at the top of every dashboard. Full-width. Navy gradient background. Pattern at 8%.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:hijri/hijri_calendar_ar.dart';
import '../app/theme.dart';
import 'geometric_pattern_overlay.dart';
import 'stat_counter.dart';

class HeroCard extends StatelessWidget {
  final String greeting;         // "Assalamu Alaikum,"
  final String name;
  final String stat1Label;
  final int stat1Value;
  final String stat2Label;
  final int stat2Value;
  // Optional third stat
  final String? stat3Label;
  final int? stat3Value;

  const HeroCard({
    required this.greeting,
    required this.name,
    required this.stat1Label,
    required this.stat1Value,
    required this.stat2Label,
    required this.stat2Value,
    this.stat3Label,
    this.stat3Value,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final hijri = HijriCalendarAR.now();
    final hijriDate = '${hijri.hDay} ${hijri.longMonthName} ${hijri.hYear}';
    final today = DateTime.now();

    return Container(
      margin: const EdgeInsets.all(spaceStandard),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [colorNavy, colorPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colorNavy.withOpacity(0.3),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Geometric pattern at 8% opacity
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: const GeometricPatternOverlay(
                opacity: 0.08,
                variant: PatternVariant.hero,
              ),
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(spaceStandard),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(greeting, style: AppTextStyles.heroGreeting),
                          Text(name, style: AppTextStyles.heroName),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(hijriDate,
                          style: AppTextStyles.labelSmall.copyWith(color: colorAccentLight)),
                        Text(
                          '${today.day}/${today.month}/${today.year}',
                          style: AppTextStyles.bodyMedium.copyWith(color: colorWhite.withOpacity(0.7)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: spaceStandard),
                Row(
                  children: [
                    _StatBox(label: stat1Label, value: stat1Value),
                    const SizedBox(width: spaceSmall),
                    _StatBox(label: stat2Label, value: stat2Value),
                    if (stat3Label != null) ...[
                      const SizedBox(width: spaceSmall),
                      _StatBox(label: stat3Label!, value: stat3Value ?? 0),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    )
    .animate()
    .slideY(begin: -0.15, end: 0, duration: 400.ms, curve: Curves.easeOutCubic)
    .fadeIn(duration: 400.ms);
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final int value;
  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(spaceSmall),
        decoration: BoxDecoration(
          color: colorWhite.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatCounter(value: value, style: AppTextStyles.numberLarge),
            const SizedBox(height: spaceMicro),
            Text(label, style: AppTextStyles.labelSmall.copyWith(color: colorAccentLight)),
          ],
        ),
      ),
    );
  }
}
```

---

## lib/widgets/stat_counter.dart

Count-up animation for numbers on hero cards and dashboards.

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';

class StatCounter extends StatelessWidget {
  final int value;
  final TextStyle style;
  final Duration duration;

  const StatCounter({
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 800),
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOut,
      builder: (context, val, _) => Text(val.toInt().toString(), style: style),
    );
  }
}
```

---

## lib/widgets/cockpit_grid.dart

Used on Nazim dashboard. Grid of stat/action cards.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app/theme.dart';
import 'cockpit_card.dart';

class CockpitGrid extends StatelessWidget {
  final List<CockpitCardData> cards;
  final int crossAxisCount;  // 2 for 4 cards, 3 for 6 cards

  const CockpitGrid({
    required this.cards,
    this.crossAxisCount = 2,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: spaceSmall,
        mainAxisSpacing: spaceSmall,
        childAspectRatio: 1.1,
      ),
      itemCount: cards.length,
      itemBuilder: (ctx, i) => CockpitCard(data: cards[i])
        .animate(delay: (i * 80).ms)
        .fadeIn(duration: 300.ms)
        .slideY(begin: 0.1, end: 0, duration: 300.ms, curve: Curves.easeOut),
    );
  }
}

class CockpitCardData {
  final String label;
  final int? value;
  final String? subtitle;
  final IconData icon;
  final Color? iconColor;
  final VoidCallback? onTap;
  final bool isAlert;  // red highlight if true

  const CockpitCardData({
    required this.label,
    this.value,
    this.subtitle,
    required this.icon,
    this.iconColor,
    this.onTap,
    this.isAlert = false,
  });
}
```

---

## lib/widgets/cockpit_card.dart

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';
import 'cockpit_grid.dart';
import 'stat_counter.dart';

class CockpitCard extends StatelessWidget {
  final CockpitCardData data;
  const CockpitCard({required this.data, super.key});

  @override
  Widget build(BuildContext context) {
    final borderColor = data.isAlert ? colorRed : colorBorder;
    final bgColor = data.isAlert
      ? colorRed.withOpacity(0.05)
      : Theme.of(context).cardTheme.color;

    return GestureDetector(
      onTap: data.onTap,
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(data.icon,
              color: data.isAlert ? colorRed : (data.iconColor ?? colorPrimary),
              size: 24),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (data.value != null)
                  StatCounter(
                    value: data.value!,
                    style: AppTextStyles.displayMedium.copyWith(
                      color: data.isAlert ? colorRed : colorTextPrimary),
                  ),
                if (data.subtitle != null)
                  Text(data.subtitle!, style: AppTextStyles.bodyMedium),
                Text(data.label, style: AppTextStyles.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

---

## lib/widgets/empty_state.dart

Every empty list uses this. Always with an SVG illustration — never just an icon.
Reference: `design_ref_09.jpg` for geometric pattern usage in empty states.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../app/theme.dart';
import 'geometric_pattern_overlay.dart';

class EmptyState extends StatelessWidget {
  final String illustration;   // path to SVG in assets/illustrations/
  final String title;
  final String? subtitle;
  final Widget? action;        // optional CTA button

  const EmptyState({
    required this.illustration,
    required this.title,
    this.subtitle,
    this.action,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Geometric pattern at 40% opacity behind illustration
          const SizedBox(
            width: 280,
            height: 280,
            child: GeometricPatternOverlay(opacity: 0.40),
          ),
          Padding(
            padding: const EdgeInsets.all(spaceXL),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(illustration, width: 160, height: 160),
                const SizedBox(height: spaceLarge),
                Text(title,
                  style: AppTextStyles.headlineMedium,
                  textAlign: TextAlign.center),
                if (subtitle != null) ...[
                  const SizedBox(height: spaceSmall),
                  Text(subtitle!,
                    style: AppTextStyles.bodyMedium,
                    textAlign: TextAlign.center),
                ],
                if (action != null) ...[
                  const SizedBox(height: spaceLarge),
                  action!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## lib/widgets/error_state.dart

Shown when Supabase returns an error or network fails.

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorState({
    required this.message,
    required this.onRetry,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(spaceXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 48, color: colorTextSecondary),
            const SizedBox(height: spaceLarge),
            Text('Something went wrong', style: AppTextStyles.headlineMedium),
            const SizedBox(height: spaceSmall),
            Text(message,
              style: AppTextStyles.bodyMedium,
              textAlign: TextAlign.center),
            const SizedBox(height: spaceLarge),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
```

---

## lib/widgets/shimmer_list.dart

Loading skeleton — used instead of spinners on list screens.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app/theme.dart';

class ShimmerList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const ShimmerList({
    this.itemCount = 5,
    this.itemHeight = 80,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: spaceSmall),
      itemBuilder: (ctx, i) => _ShimmerItem(height: itemHeight)
        .animate(delay: (i * 50).ms)
        .shimmer(duration: 1200.ms, color: colorAccentLight.withOpacity(0.3)),
    );
  }
}

class _ShimmerItem extends StatelessWidget {
  final double height;
  const _ShimmerItem({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
      decoration: BoxDecoration(
        color: colorSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorBorder),
      ),
    );
  }
}
```

---

## lib/widgets/primary_button.dart

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  const PrimaryButton({
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        child: isLoading
          ? const SizedBox(
              width: 20, height: 20,
              child: CircularProgressIndicator(color: colorWhite, strokeWidth: 2))
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: spaceSmall)],
                Text(label),
              ],
            ),
      ),
    );
  }
}
```

---

## lib/widgets/status_badge.dart

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';

enum BadgeStatus { active, overdue, returned, pending, approved, rejected }

class StatusBadge extends StatelessWidget {
  final BadgeStatus status;
  final String? customLabel;

  const StatusBadge({required this.status, this.customLabel, super.key});

  @override
  Widget build(BuildContext context) {
    final (label, color, bg) = switch (status) {
      BadgeStatus.active   => ('Active',   colorPrimary, colorAccentLight),
      BadgeStatus.overdue  => ('Overdue',  colorRed,     colorRed.withOpacity(0.1)),
      BadgeStatus.returned => ('Returned', colorTextSecondary, colorSurface),
      BadgeStatus.pending  => ('Pending',  colorAccent,  colorSkyLight),
      BadgeStatus.approved => ('Approved', colorPrimary, colorAccentLight),
      BadgeStatus.rejected => ('Rejected', colorRed,     colorRed.withOpacity(0.1)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: spaceSmall, vertical: spaceMicro),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(customLabel ?? label,
        style: AppTextStyles.labelSmall.copyWith(color: color)),
    );
  }
}
```

---

## lib/widgets/success_animation.dart

Shows Lottie checkmark overlay on form submission. 1.2 seconds then calls `onComplete`.

```dart
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../app/theme.dart';

class SuccessAnimation extends StatefulWidget {
  final VoidCallback onComplete;
  const SuccessAnimation({required this.onComplete, super.key});

  @override
  State<SuccessAnimation> createState() => _SuccessAnimationState();
}

class _SuccessAnimationState extends State<SuccessAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onComplete();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: colorWhite.withOpacity(0.9),
      alignment: Alignment.center,
      child: Lottie.asset(
        'assets/lottie/success_check.json',
        controller: _controller,
        width: 160,
        onLoaded: (comp) {
          _controller.duration = comp.duration;
          _controller.forward();
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
```

---

## lib/widgets/app_bottom_nav.dart

Role-aware bottom nav. Tabs differ per role.

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/profile.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Profile profile;

  const AppBottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.profile,
    super.key,
  });

  List<BottomNavigationBarItem> get _items {
    if (profile.isNazim) return _nazimTabs;
    if (profile.isCircleIncharge) return _circleIcTabs;
    if (profile.isBazmIncharge) return _bazmIcTabs;
    if (profile.isPocketIncharge) return _pocketIcTabs;
    if (profile.isFinanceRoofka) return _financeTabs;
    if (profile.isLibraryRoofka) return _libraryTabs;
    return _memberTabs;
  }

  static const _nazimTabs = [
    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
    BottomNavigationBarItem(icon: Icon(Icons.groups), label: 'Circles'),
    BottomNavigationBarItem(icon: Icon(Icons.location_city), label: 'Bazm'),
    BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Members'),
    BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
  ];

  static const _circleIcTabs = [
    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
    BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Members'),
    BottomNavigationBarItem(icon: Icon(Icons.event), label: 'Programs'),
    BottomNavigationBarItem(icon: Icon(Icons.article), label: 'Rudad'),
    BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
  ];

  static const _bazmIcTabs = [
    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
    BottomNavigationBarItem(icon: Icon(Icons.location_city), label: 'Pockets'),
    BottomNavigationBarItem(icon: Icon(Icons.receipt_long), label: 'Expenses'),
    BottomNavigationBarItem(icon: Icon(Icons.article), label: 'Rudad'),
    BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
  ];

  static const _pocketIcTabs = [
    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
    BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Members'),
    BottomNavigationBarItem(icon: Icon(Icons.event), label: 'Programs'),
    BottomNavigationBarItem(icon: Icon(Icons.article), label: 'Rudad'),
    BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
  ];

  static const _financeTabs = [
    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
    BottomNavigationBarItem(icon: Icon(Icons.volunteer_activism), label: 'Donations'),
    BottomNavigationBarItem(icon: Icon(Icons.receipt), label: 'Expenses'),
    BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
  ];

  static const _libraryTabs = [
    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Home'),
    BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: 'Books'),
    BottomNavigationBarItem(icon: Icon(Icons.swap_horiz), label: 'Loans'),
    BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
  ];

  static const _memberTabs = [
    BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
    BottomNavigationBarItem(icon: Icon(Icons.emoji_events), label: 'Badges'),
    BottomNavigationBarItem(icon: Icon(Icons.forum), label: 'Wall'),
    BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      items: _items,
    );
  }
}
```

---

## lib/widgets/daily_hadith_card.dart

Reference: `design_ref_10.jpg`. Navy gradient background. Arabic text large and centred.

```dart
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/theme.dart';

class DailyHadithCard extends StatefulWidget {
  const DailyHadithCard({super.key});
  @override
  State<DailyHadithCard> createState() => _DailyHadithCardState();
}

class _DailyHadithCardState extends State<DailyHadithCard> {
  Map<String, dynamic>? _hadith;

  @override
  void initState() {
    super.initState();
    _loadHadith();
  }

  Future<void> _loadHadith() async {
    // Load from local asset — no network call
    final raw = await rootBundle.loadString('assets/content/hadiths.json');
    final list = json.decode(raw) as List;
    // Pick based on day of year for consistency
    final dayOfYear = DateTime.now().difference(DateTime(DateTime.now().year, 1, 1)).inDays;
    setState(() => _hadith = list[dayOfYear % list.length] as Map<String, dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    if (_hadith == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
      padding: const EdgeInsets.all(spaceStandard),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [colorNavy, Color(0xFF0D2B7A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Today\'s Hadith',
            style: AppTextStyles.labelLarge.copyWith(color: colorAccentLight)),
          Divider(color: colorWhite.withOpacity(0.2), height: spaceLarge),
          Text(
            _hadith!['arabic'] as String? ?? '',
            style: AppTextStyles.headlineLarge.copyWith(color: colorWhite),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: spaceMedium),
          Text(
            _hadith!['english'] as String? ?? '',
            style: AppTextStyles.bodyMedium.copyWith(color: colorWhite.withOpacity(0.8)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: spaceSmall),
          Text(
            '— ${_hadith!['source'] ?? ''} · ${_hadith!['reference'] ?? ''}',
            style: AppTextStyles.labelSmall.copyWith(color: colorAccentLight),
            textAlign: TextAlign.right,
          ),
        ],
      ),
    );
  }
}
```

---

## lib/widgets/csv_export_button.dart

Placed in AppBar `actions`. Triggers CSV export for the current screen's data.

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';

class CsvExportButton extends StatelessWidget {
  final VoidCallback onExport;
  final bool isLoading;

  const CsvExportButton({required this.onExport, this.isLoading = false, super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: isLoading
        ? const SizedBox(
            width: 20, height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: colorPrimary))
        : const Icon(Icons.download_outlined),
      tooltip: 'Export CSV',
      onPressed: isLoading ? null : onExport,
    );
  }
}
```

---

## lib/widgets/achievement_banner.dart

Slides in from top. 3 seconds. Slides out. No dismiss button. One at a time via queue.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app/theme.dart';
import '../models/achievement.dart';

class AchievementBanner extends StatelessWidget {
  final Achievement achievement;
  const AchievementBanner({required this.achievement, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
      padding: const EdgeInsets.symmetric(horizontal: spaceStandard, vertical: spaceSmall),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [colorNavy, colorPrimary]),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: colorNavy.withOpacity(0.3), blurRadius: 8)],
      ),
      child: Row(
        children: [
          const Icon(Icons.emoji_events, color: colorAccentLight, size: 24),
          const SizedBox(width: spaceSmall),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Achievement Unlocked!',
                  style: AppTextStyles.labelSmall.copyWith(color: colorAccentLight)),
                Text(achievement.name,
                  style: AppTextStyles.labelLarge.copyWith(color: colorWhite)),
              ],
            ),
          ),
        ],
      ),
    )
    .animate()
    .slideY(begin: -1, end: 0, duration: 350.ms, curve: Curves.easeOut);
  }
}
```

---

## lib/widgets/section_header.dart

```dart
import 'package:flutter/material.dart';
import '../app/theme.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isAlert;

  const SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    this.isAlert = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceScreen, spaceLarge, spaceScreen, spaceSmall),
      child: Row(
        children: [
          Text(title,
            style: AppTextStyles.labelLarge.copyWith(
              color: isAlert ? colorRed : colorTextSecondary,
              letterSpacing: 0.5,
            )),
          const Spacer(),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(actionLabel!,
                style: AppTextStyles.labelSmall.copyWith(color: colorPrimary)),
            ),
        ],
      ),
    );
  }
}
```

---

## Acceptance Criteria

- [ ] All widget files created in `lib/widgets/`
- [ ] `HeroCard` renders with geometric pattern at exactly 8% opacity
- [ ] `EmptyState` renders with SVG + geometric pattern at 40% opacity
- [ ] `ErrorState` renders with retry button
- [ ] `ShimmerList` renders loading skeletons (no spinner)
- [ ] `AppBottomNav` shows correct tabs per role (verify all 7 role types)
- [ ] `SuccessAnimation` calls `onComplete` after 1.2s
- [ ] `AchievementBanner` slides in from top (not bottom)
- [ ] No hardcoded colour values in any widget file
- [ ] `dart analyze` runs with zero errors
