import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/prayer_location.dart';
import '../../core/prayer_schedule.dart';
import '../../widgets/geometric_pattern_overlay.dart';

/// Today's five prayers, with a live countdown to the next.
///
/// ⚠️ OFFLINE, ALWAYS (rule 14). `adhan` computes from coordinates and a date;
/// nothing here touches the network, so this is identical in airplane mode.
///
/// The arithmetic lives in core/prayer_schedule.dart — in particular the
/// rollover that makes "next" mean tomorrow's Fajr once Isha has passed, which
/// is the case the naive version gets wrong precisely when someone needs it.
class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  /// Drives the countdown. One second is the smallest unit shown, so ticking
  /// faster would repaint for nothing.
  Timer? _tick;
  DateTime _now = DateTime.now();

  /// Which prayers the user wants reminding of. Keyed by prayer name in the
  /// `settings` box, so the choice survives a restart.
  late final Box _settings = Hive.box('settings');

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    // A periodic timer outliving its State calls setState on a dead widget
    // every second until the app closes.
    _tick?.cancel();
    super.dispose();
  }

  bool _reminderOn(String prayer) =>
      _settings.get('adhan_$prayer', defaultValue: false) as bool;

  Future<void> _setReminder(String prayer, bool on) async {
    await _settings.put('adhan_$prayer', on);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final today = prayerTimesFor(defaultLatitude, defaultLongitude,
        date: _now);
    final tomorrow = prayerTimesFor(
      defaultLatitude,
      defaultLongitude,
      date: _now.add(const Duration(days: 1)),
    );

    final next = nextPrayerAfter(today, tomorrow, _now);
    final current = currentPrayer(today, _now);
    final slots = slotsOf(today);
    final hijri = HijriCalendar.fromDate(_now);

    return Scaffold(
      appBar: const AppHeader(title: 'Prayer Times'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          _CountdownHero(
            name: next.slot.name,
            countdown: formatCountdown(next.until),
            at: DateFormat.jm().format(atPrayerZone(next.slot.time)),
            isTomorrow: next.isTomorrow,
            hijri: '${hijri.hDay} ${hijri.getLongMonthName()} ${hijri.hYear} AH',
            gregorian: DateFormat('EEEE, d MMMM y').format(_now),
          ),

          const SizedBox(height: spaceLarge),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              itemCount: slots.length,
              separatorBuilder: (_, __) => const SizedBox(width: spaceSmall),
              itemBuilder: (_, i) => _PrayerChip(
                slot: slots[i],
                isCurrent: current?.prayer == slots[i].prayer,
                isNext: !next.isTomorrow && next.slot.prayer == slots[i].prayer,
              ),
            ),
          ),

          const SizedBox(height: spaceLarge),
          for (final slot in slots)
            _PrayerRow(
              slot: slot,
              isCurrent: current?.prayer == slot.prayer,
              hasPassed: slot.time.isBefore(_now),
              reminderOn: _reminderOn(slot.name),
              onReminderChanged: (on) => _setReminder(slot.name, on),
            ),

          const Padding(
            padding: EdgeInsets.fromLTRB(
                spaceScreen, spaceStandard, spaceScreen, 0),
            child: Text(
              // Honest about what the switch does today. It stores the choice;
              // the alarm itself needs a local-notification scheduler, which is
              // not among BUILD_00's approved packages.
              'Reminders are saved on this device. Times are calculated for '
              'Karachi using the Karachi method, Hanafi.',
              style: AppTextStyles.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// The countdown, on navy with the pattern behind it.
class _CountdownHero extends StatelessWidget {
  final String name;
  final String countdown;
  final String at;
  final bool isTomorrow;
  final String hijri;
  final String gregorian;

  const _CountdownHero({
    required this.name,
    required this.countdown,
    required this.at,
    required this.isTomorrow,
    required this.hijri,
    required this.gregorian,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
        decoration: BoxDecoration(
          color: colorNavy,
          borderRadius: BorderRadius.circular(16),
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
                  Text(
                    isTomorrow ? 'Next: $name (tomorrow)' : 'Next: $name',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: colorAccentLight),
                  ),
                  const SizedBox(height: spaceSmall),
                  // Tabular figures would be ideal; without them the colon
                  // still holds position because every field is padded to two
                  // digits, so the text does not jitter each second.
                  Text(countdown, style: AppTextStyles.displayLarge),
                  const SizedBox(height: spaceMicro),
                  Text('at $at',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: colorAccentLight)),
                  const SizedBox(height: spaceStandard),
                  Text(hijri,
                      style: AppTextStyles.bodyLarge
                          .copyWith(color: colorWhite)),
                  Text(gregorian,
                      style: AppTextStyles.labelSmall
                          .copyWith(color: colorAccentLight)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _PrayerChip extends StatelessWidget {
  final PrayerSlot slot;
  final bool isCurrent;
  final bool isNext;

  const _PrayerChip({
    required this.slot,
    required this.isCurrent,
    required this.isNext,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = isCurrent || isNext;

    return Container(
      width: 92,
      padding: const EdgeInsets.symmetric(vertical: spaceMedium),
      decoration: BoxDecoration(
        color: highlight ? colorAccent : colorSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: highlight ? colorAccent : colorBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_iconFor(slot.prayer),
              size: 20, color: highlight ? colorWhite : colorPrimary),
          const SizedBox(height: spaceMicro),
          Text(
            slot.name,
            style: AppTextStyles.labelSmall
                .copyWith(color: highlight ? colorWhite : colorTextSecondary),
          ),
          Text(
            DateFormat.jm().format(atPrayerZone(slot.time)),
            style: AppTextStyles.bodyMedium
                .copyWith(color: highlight ? colorWhite : colorNavy),
          ),
        ],
      ),
    );
  }

  /// Roughly where the sun is: dawn, high, afternoon, dusk, night.
  static IconData _iconFor(Prayer p) => switch (p) {
        Prayer.fajr => Icons.wb_twilight,
        Prayer.dhuhr => Icons.wb_sunny_outlined,
        Prayer.asr => Icons.wb_cloudy_outlined,
        Prayer.maghrib => Icons.nights_stay_outlined,
        Prayer.isha => Icons.dark_mode_outlined,
        _ => Icons.access_time,
      };
}

class _PrayerRow extends StatelessWidget {
  final PrayerSlot slot;
  final bool isCurrent;
  final bool hasPassed;
  final bool reminderOn;
  final ValueChanged<bool> onReminderChanged;

  const _PrayerRow({
    required this.slot,
    required this.isCurrent,
    required this.hasPassed,
    required this.reminderOn,
    required this.onReminderChanged,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceStandard, vertical: spaceSmall),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isCurrent ? colorAccent : Theme.of(context).dividerColor,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                slot.name,
                style: AppTextStyles.bodyLarge.copyWith(
                  color: isCurrent ? colorAccent : onSurface,
                  // A prayer already prayed is dimmed rather than hidden — the
                  // day's full shape is what the list is for.
                  fontWeight: isCurrent ? FontWeight.w600 : null,
                ),
              ),
            ),
            Text(
              DateFormat.jm().format(atPrayerZone(slot.time)),
              style: AppTextStyles.labelLarge.copyWith(
                color: hasPassed && !isCurrent ? colorTextSecondary : onSurface,
              ),
            ),
            const SizedBox(width: spaceSmall),
            Switch(
              value: reminderOn,
              onChanged: onReminderChanged,
              // Named for screen readers: five identical switches in a column
              // are otherwise indistinguishable.
              thumbIcon: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.selected)
                    ? const Icon(Icons.notifications_active, size: 14)
                    : const Icon(Icons.notifications_off_outlined, size: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
