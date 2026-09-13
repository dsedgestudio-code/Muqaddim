import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/adhan_alarm.dart';
import '../../core/app_feedback.dart';
import '../../core/islamic_calendar.dart';
import '../../core/prayer_location.dart';
import '../../core/prayer_schedule.dart';
import '../../providers/adhan_settings_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/geometric_pattern_overlay.dart';

/// Today's five prayers, the countdown to the next, and the adhan switches.
///
/// ── THE SHAPE COMES FROM design_ref_11 ────────────────────────────────────
///
/// Dual date first (Hijri above Gregorian, because the Hijri one is why
/// somebody opened this screen), then the five prayers as a row with the next
/// one lit, then the countdown as the largest thing on the page. Rendered in
/// this app's navy → ocean → cyan rather than the reference's green: the
/// layout is borrowed, the identity is not.
///
/// ⚠️ OFFLINE, ALWAYS (rule 14). `adhan` computes from coordinates and a date;
/// nothing here touches the network, so it is identical in airplane mode.
///
/// The arithmetic lives in `core/prayer_schedule.dart` — in particular the
/// rollover that makes "next" mean tomorrow's Fajr once Isha has passed, which
/// is the case a naive version gets wrong precisely when somebody needs it.
///
/// ⚠️ THE SWITCHES NOW DO SOMETHING. They used to write `adhan_<prayer>` into a
/// Hive box that nothing read — no scheduler existed in the project — so the
/// reminders were turned on and silence followed, with no error to explain it.
/// They go through `AdhanSettings` now, which schedules a real OS alarm and
/// keys every preference to the ACCOUNT rather than the device.
class PrayerTimesScreen extends ConsumerStatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  ConsumerState<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends ConsumerState<PrayerTimesScreen> {
  /// Drives the countdown. One second is the smallest unit shown, so ticking
  /// faster would repaint for nothing.
  Timer? _tick;
  DateTime _now = DateTime.now();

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

  /// Turn one prayer's adhan on or off.
  ///
  /// ⚠️ PERMISSION IS ASKED HERE, ON THE FIRST SWITCH — not at launch. A
  /// notification prompt before somebody has seen what it is for is the one
  /// most often refused, and a refusal here is permanent-ish.
  ///
  /// A refusal is treated as a real answer and the switch does NOT turn on:
  /// scheduling succeeds either way and simply never shows anything, so a
  /// switch left on after a refusal is a switch that lies.
  Future<void> _setReminder(String prayer, bool on) async {
    if (on) {
      final granted = await AdhanAlarm.requestPermission();
      if (!granted) {
        if (mounted) {
          AppFeedback.showError(
            context,
            // The reason comes from `AdhanAlarm`, not from here — web and
            // iOS are unavailable for entirely different reasons and this
            // branch used to tell both of them they were in a browser.
            message: AdhanAlarm.unavailableBecause ??
                'Muqaddim needs permission to show notifications before it '
                    'can call the adhan.',
          );
        }
        return;
      }
    }
    await ref.read(adhanSettingsProvider.notifier).setPrayer(prayer, on);
  }

  @override
  Widget build(BuildContext context) {
    final today = prayerTimesFor(OrgLocation.latitude, OrgLocation.longitude, date: _now);
    final tomorrow = prayerTimesFor(OrgLocation.latitude, OrgLocation.longitude,
        date: _now.add(const Duration(days: 1)));

    final next = nextPrayerAfter(today, tomorrow, _now);
    final current = currentPrayer(today, _now);
    final slots = slotsOf(today);
    final prefs = ref.watch(adhanSettingsProvider);
    final ramadan = ref.watch(ramadanAlarmSettingsProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(title: 'Prayer times'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          _Banner(now: _now, next: next),
          const SizedBox(height: spaceLarge),

          // The five, as a row. The next one is lit — which is the only state
          // worth spending colour on, and the reason this is a row rather than
          // a list: at a glance it says where in the day you are.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Row(
              children: [
                for (final s in slots)
                  Expanded(
                    child: _PrayerPip(
                      slot: s,
                      isNext: s.prayer == next.slot.prayer && !next.isTomorrow,
                      isCurrent: s.prayer == current?.prayer,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: spaceXL),
          _SectionLabel(
            label: 'Call the adhan',
            trailing: prefs.anyOn ? '${prefs.count} of 5 on' : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Text(
              AdhanAlarm.unavailableBecause ??
                  'The adhan plays at the times above, even with Muqaddim '
                      'closed. Your choices are yours alone — another person '
                      'signing in on this phone has their own.',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary),
            ),
          ),
          const SizedBox(height: spaceSmall),

          for (final s in slots)
            _ReminderRow(
              slot: s,
              on: prefs.isOn(s.name),
              enabled: AdhanAlarm.isSupported,
              onChanged: (v) => _setReminder(s.name, v),
            ),

          // ⚠️ THE SCREEN SAYS WHETHER IT WORKED. Reported from production:
          // every switch on, "hear it now" ringing, and the adhan never
          // sounding — with nothing anywhere able to explain it, because each
          // scheduling failure went to a `debugPrint` that a release build
          // does not print. Switches that promise and never deliver are worse
          // than no switches.
          _ArmingReport(
            arming: ref.watch(adhanSettingsProvider.notifier).lastArming,
          ),

          // ⚠️ RAMADAN ONLY, AND BELOW THE ADHAN RATHER THAN MIXED INTO IT.
          // These are not prayers: sehri wakes somebody to EAT, and iftar is a
          // notification rather than a call to prayer — at Maghrib the mosque
          // is already saying it, and a phone a few seconds out of step is
          // worse than useless. They are silent for that reason, and separate
          // switches because somebody can want a sehri alarm and no adhan.
          if (AdhanAlarm.isSupported &&
              ref.watch(currentSeasonProvider) == IslamicSeason.ramadan) ...[
            const SizedBox(height: spaceLarge),
            const _SectionLabel(label: 'Ramadan'),
            _RamadanRow(
              title: 'Sehri',
              subtitle:
                  '${ramadan.sehriLeadMinutes} minutes before Fajr. Wakes you '
                  'to eat, not to pray — no adhan.',
              on: ramadan.sehri,
              onChanged: (v) =>
                  ref.read(ramadanAlarmSettingsProvider.notifier).set('sehri', v),
            ),
            _RamadanRow(
              title: 'Iftar',
              subtitle: 'A quiet notification at Maghrib.',
              on: ramadan.iftar,
              onChanged: (v) =>
                  ref.read(ramadanAlarmSettingsProvider.notifier).set('iftar', v),
            ),
            _RamadanRow(
              title: 'The last ten nights',
              subtitle: 'Once, on the evening the last ten begin.',
              on: ramadan.lastTen,
              onChanged: (v) => ref
                  .read(ramadanAlarmSettingsProvider.notifier)
                  .set('lastten', v),
            ),
            _ArmingReport(
              arming:
                  ref.watch(ramadanAlarmSettingsProvider.notifier).lastArming,
            ),
          ],

          if (AdhanAlarm.isSupported) ...[
            const SizedBox(height: spaceLarge),
            const _SectionLabel(label: 'Sound'),
            // RadioGroup owns the selection — `RadioListTile.groupValue` and
            // `onChanged` were deprecated after Flutter 3.32, and
            // `role_assignment_screen` already moved to this shape.
            RadioGroup<AdhanSound>(
              groupValue: prefs.sound,
              onChanged: (v) {
                if (v != null) {
                  ref.read(adhanSettingsProvider.notifier).setSound(v);
                }
              },
              child: Column(
                children: [
                  for (final sound in AdhanSound.values)
                    RadioListTile<AdhanSound>(
                      value: sound,
                      title: Text(sound.label,
                          style: AppTextStyles.bodyLarge
                              .copyWith(color: context.textPrimary)),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: spaceScreen),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceSmall, spaceScreen, 0),
              child: OutlinedButton.icon(
                // ⚠️ THIS BUTTON IS NOT A CONVENIENCE. The next prayer may be
                // hours away, so without it the only way to learn whether the
                // adhan works is to be surprised — or not — at Fajr. One tap
                // turns "I hope this is on" into "I know it is".
                onPressed: () => AdhanAlarm.preview(prefs.sound),
                icon: const Icon(Icons.volume_up_rounded, size: 18),
                label: const Text('Hear it now'),
              ),
            ),
          ],

          const SizedBox(height: spaceLarge),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Text(
              'Calculated for Karachi, Karachi method, Hanafi. Works with no '
              'signal.',
              style:
                  AppTextStyles.labelSmall.copyWith(color: context.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// The header: both dates, then the countdown as the largest thing on it.
class _Banner extends StatelessWidget {
  final DateTime now;
  final ({PrayerSlot slot, Duration until, bool isTomorrow}) next;

  const _Banner({required this.now, required this.next});

  @override
  Widget build(BuildContext context) {
    final hijri = HijriCalendar.fromDate(now);
    final season = seasonOf(hijri);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceLarge, spaceScreen, spaceXL),
      decoration: BoxDecoration(
        gradient: context.headerGradient,
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(spaceXL)),
        boxShadow: context.shadowFloat,
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: GeometricPatternOverlay(
                opacity: 0.08, variant: PatternVariant.hero),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Hijri first. It is the date somebody opens this screen for;
              // the Gregorian one is the translation, not the other way round.
              Text(
                '${hijri.hDay} ${hijriMonthArabic[hijri.hMonth] ?? ''} '
                '${hijri.hYear} AH',
                textAlign: TextAlign.center,
                style: AppTextStyles.headlineLarge.copyWith(color: context.onHeader),
              ),
              const SizedBox(height: 2),
              Text(
                DateFormat('EEEE, d MMMM y').format(now),
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.onHeader.withValues(alpha: 0.75)),
              ),

              if (season != IslamicSeason.none) ...[
                const SizedBox(height: spaceMedium),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: spaceMedium, vertical: spaceMicro),
                  decoration: BoxDecoration(
                    color: context.onHeader.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(radiusPill),
                  ),
                  child: Text(season.greeting,
                      style:
                          AppTextStyles.labelSmall.copyWith(color: context.onHeader)),
                ),
              ],

              const SizedBox(height: spaceLarge),
              Text(
                next.isTomorrow
                    ? 'Tomorrow — ${next.slot.name}'
                    : 'Until ${next.slot.name}',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.onHeader.withValues(alpha: 0.75)),
              ),
              const SizedBox(height: spaceMicro),
              // The largest thing on the page, because it is the one figure
              // that changes while you are looking at it.
              Text(
                formatCountdown(next.until),
                style: AppTextStyles.numberLarge.copyWith(
                  color: context.onHeader,
                  // Tabular, or every tick shifts the digits sideways.
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                DateFormat.jm().format(atPrayerZone(next.slot.time)),
                style:
                    AppTextStyles.bodyLarge.copyWith(color: context.accentSoft),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One prayer in the row. Lit when it is next.
class _PrayerPip extends StatelessWidget {
  final PrayerSlot slot;
  final bool isNext;
  final bool isCurrent;

  const _PrayerPip({
    required this.slot,
    required this.isNext,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;

    return Semantics(
      label: '${slot.name} at '
          '${DateFormat.jm().format(atPrayerZone(slot.time))}'
          '${isNext ? ', next' : ''}${isCurrent ? ', now' : ''}',
      child: ExcludeSemantics(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: spaceMedium),
          decoration: BoxDecoration(
            color: isNext
                ? accent.withValues(alpha: context.isDark ? 0.22 : 0.12)
                : context.cardSurface,
            borderRadius: BorderRadius.circular(radiusSmall),
            border: Border.all(
              color: isNext ? accent : context.hairline,
              width: isNext ? 1.4 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                slot.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSmall.copyWith(
                  color: isNext ? accent : context.textSecondary,
                  fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  DateFormat.jm().format(atPrayerZone(slot.time)),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: isNext ? context.textPrimary : context.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (isCurrent) ...[
                const SizedBox(height: spaceMicro),
                const DecoratedBox(
                  decoration: BoxDecoration(
                      color: colorSuccess, shape: BoxShape.circle),
                  child: SizedBox(width: 5, height: 5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One adhan switch.
class _ReminderRow extends StatelessWidget {
  final PrayerSlot slot;
  final bool on;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _ReminderRow({
    required this.slot,
    required this.on,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      value: on,
      onChanged: enabled ? onChanged : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      title: Text(slot.name,
          style: AppTextStyles.bodyLarge.copyWith(color: context.textPrimary)),
      subtitle: Text(
        DateFormat.jm().format(atPrayerZone(slot.time)),
        style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
      ),
    );
  }
}

/// A Ramadan reminder switch. Same shape as [_ReminderRow], but its subtitle
/// explains rather than showing a time — these are not prayers and the times
/// they derive from are already on this screen.
class _RamadanRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool on;
  final ValueChanged<bool> onChanged;

  const _RamadanRow({
    required this.title,
    required this.subtitle,
    required this.on,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
        value: on,
        onChanged: onChanged,
        contentPadding: const EdgeInsets.symmetric(horizontal: spaceScreen),
        title: Text(title,
            style:
                AppTextStyles.bodyLarge.copyWith(color: context.textPrimary)),
        subtitle: Text(subtitle,
            style: AppTextStyles.labelSmall
                .copyWith(color: context.textSecondary)),
      );
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final String? trailing;

  const _SectionLabel({required this.label, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, spaceMedium, spaceScreen, spaceSmall),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: AppTextStyles.overline
                      .copyWith(color: context.textSecondary)),
            ),
            if (trailing != null)
              Text(trailing!,
                  style:
                      AppTextStyles.labelSmall.copyWith(color: context.accent)),
          ],
        ),
      );
}

/// Whether the alarms are actually set, in words.
///
/// ── ⚠️ THIS EXISTS BECAUSE SILENCE MEANT TWO DIFFERENT THINGS ─────────────
/// A screen showing five switches and nothing else looks identical whether the
/// phone armed five alarms or refused all five. The owner had them on, heard
/// the preview ring, and never heard an adhan — and there was no way, from
/// inside the app, to tell which had happened.
///
/// ⚠️ IT SAYS NOTHING WHEN THINGS ARE FINE. A green "5 of 5 armed" on every
/// visit is noise that trains people to ignore the one time it turns red. It
/// speaks only when the phone did less than was asked.
class _ArmingReport extends StatelessWidget {
  final AdhanArming? arming;

  const _ArmingReport({required this.arming});

  @override
  Widget build(BuildContext context) {
    final a = arming;
    // Null means nothing has been armed yet this session — not a failure.
    if (a == null || (!a.failedCompletely && !a.partial && a.exact)) {
      return const SizedBox.shrink();
    }

    final (text, bad) = switch (a) {
      _ when a.failedCompletely => (
          'This phone refused to set the adhan. It is usually the '
              '"alarms & reminders" permission — open Settings → Apps → '
              'Muqaddim → Alarms & reminders and allow it, then come back and '
              'toggle one prayer off and on.',
          true,
        ),
      _ when a.partial => (
          'Only ${a.armed} of ${a.wanted} adhan alarms could be set. The rest '
              'were refused by the phone.',
          true,
        ),
      // Armed, but the phone would not grant exact alarms — so they ring
      // within a window rather than on the second. Worth saying, not worth
      // alarming about: late is not silent.
      _ => (
          'The adhan is set, but this phone will not allow exact alarms — it '
              'may call a few minutes late. Allowing "alarms & reminders" in '
              'Settings fixes that.',
          false,
        ),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceSmall, spaceScreen, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            bad ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 16,
            color: bad ? colorRed : context.textSecondary,
          ),
          const SizedBox(width: spaceSmall),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.labelSmall
                  .copyWith(color: bad ? colorRed : context.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
