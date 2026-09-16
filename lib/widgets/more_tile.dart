import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/router.dart';
import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../core/offline_queue_service.dart';
import '../core/islamic_calendar.dart';
import '../core/session_service.dart';
import '../providers/connectivity_provider.dart';
import '../providers/settings_provider.dart';
import 'app_card.dart';
import 'section_header.dart';

/// One row on a More screen.
///
/// ⚠️ Six private `_Tile` classes used to exist, one per More screen, all
/// identical. This is that class, once.
class MoreTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  /// Draws the icon in [colorRed]. For rows that are a problem to be dealt
  /// with — overdue loans, an outstanding Zakat balance, a missing opening
  /// balance — not for rows that are merely important.
  final bool alert;

  const MoreTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.alert = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) => AppCard(
        title: label,
        subtitle: subtitle,
        leading: Icon(icon, color: alert ? colorRed : context.accent),
        trailing:
            trailing ?? Icon(Icons.chevron_right, color: context.textSecondary),
        onTap: onTap,
      );
}

/// The "App" block every More screen ends with.
///
/// Utilities, appearance, unsynced work, sign out. Built once so a change lands
/// in all seven roles — three of the four items here did not exist on any
/// screen before: the dark mode switch (BUILD_00), the pending-sync count
/// (BUILD_15) and the offline sign-out warning (BUILD_15).
class MoreAppSection extends ConsumerWidget {
  /// Utilities are hidden for nobody, but the member More screen words the
  /// entry differently, so it can opt out and place its own.
  final bool showUtilities;

  const MoreAppSection({this.showUtilities = true, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(themeModeSettingProvider) == ThemeMode.dark;
    final isOnline = ref.watch(isOnlineProvider);
    final pending = OfflineQueueService.pendingCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'App'),
        if (showUtilities)
          MoreTile(
            icon: Icons.mosque_outlined,
            label: 'Utilities',
            subtitle: 'Prayer times, Qibla, Islamic date.',
            onTap: () => context.push(Routes.utilities),
          ),
        MoreTile(
          icon: isDark ? Icons.dark_mode : Icons.light_mode_outlined,
          label: 'Dark mode',
          subtitle: isDark ? 'On.' : 'Off.',
          onTap: () =>
              ref.read(themeModeSettingProvider.notifier).setDark(!isDark),
          trailing: Switch(
            value: isDark,
            onChanged: (v) =>
                ref.read(themeModeSettingProvider.notifier).setDark(v),
          ),
        ),
        // ⚠️ ALWAYS HERE NOW, WHERE THE OLD SWITCH APPEARED ONLY IN SEASON.
        //
        // That switch was hidden for eleven months a year, on the sound
        // reasoning that a preference with no visible effect is one people
        // flip to find out what it does. The reasoning was right about a
        // BOOLEAN and wrong about the feature: with three seasons built, the
        // thing somebody actually wants in September is to go and look at the
        // burgundy. A picker has a visible effect on any day of the year.
        MoreTile(
          icon: Icons.palette_outlined,
          label: 'Seasonal theme',
          subtitle: _themeSubtitle(ref.watch(themeSeasonSettingProvider)),
          onTap: () => pickSeasonTheme(context, ref),
          trailing: const Icon(Icons.chevron_right, size: 20),
        ),
        if (pending > 0)
          MoreTile(
            icon: Icons.cloud_upload_outlined,
            label: 'Waiting to sync',
            subtitle: '$pending change${pending == 1 ? '' : 's'} saved on this '
                'device. ${isOnline ? 'Tap to send now.' : 'Sends when you are back online.'}',
            trailing: const Icon(Icons.circle, size: 10, color: colorWarning),
            onTap: () async {
              if (!isOnline) {
                AppFeedback.showInfo(context,
                    message: 'Still offline — these send themselves later.');
                return;
              }
              await OfflineQueueService.syncPending();
              if (!context.mounted) return;
              final left = OfflineQueueService.pendingCount;
              AppFeedback.showSuccess(context,
                  message: left == 0
                      ? 'Everything is synced.'
                      : '$left still waiting — will retry.');
            },
          ),
        MoreTile(
          icon: Icons.logout,
          label: 'Sign out',
          trailing: const SizedBox.shrink(),
          onTap: () => SessionService.signOut(context, isOnline: isOnline),
        ),
      ],
    );
  }
}

/// What the More screen says under "Seasonal theme".
///
/// Automatic reports what it is CURRENTLY showing, not the word "automatic" —
/// a setting that says "follows the month" leaves the reader to work out what
/// month it is, and this is the only line that can tell them why the app is
/// teal today.
String _themeSubtitle(ThemeSeasonChoice choice) {
  if (choice != ThemeSeasonChoice.automatic) {
    return '${choice.label} — chosen. ${choice.blurb}';
  }
  final now = seasonToday();
  return switch (now) {
    IslamicSeason.ramadan => 'Automatic — Ramadan, so teal and gold.',
    IslamicSeason.eidUlFitr => 'Automatic — Eid ul-Fitr, so sage green.',
    IslamicSeason.eidUlAdha => 'Automatic — Eid ul-Adha, so deep burgundy.',
    _ => 'Automatic — the usual colours until the next season.',
  };
}

/// The picker itself.
///
/// A sheet rather than a dialog: five options with a line of explanation each
/// is a list, and a list in an AlertDialog on a 320dp phone scrolls inside a
/// box inside a scrim.
///
/// ⚠️ `isScrollControlled` AND A SCROLL VIEW, BOTH. A modal sheet is capped at
/// 9/16 of the screen by default; five two-line tiles plus the heading and the
/// caveat come to roughly 500dp, which clears that cap on an ordinary phone
/// and yellow-stripes the bottom. The flag lifts the cap, the scroll view
/// covers the person running at 200% text scale, for whom no cap is enough.
Future<void> pickSeasonTheme(BuildContext context, WidgetRef ref) async {
  final current = ref.read(themeSeasonSettingProvider);

  await showModalBottomSheet<void>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: context.cardSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
    ),
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // `tight`, and no wrapping Padding: SectionHeader already carries
            // `spaceScreen` on both sides and most of `spaceSection` above,
            // which under a sheet's own drag handle stacked up into a hand's
            // width of empty cream before the first word.
            const SectionHeader(title: 'Seasonal theme', tight: true),
            // ⚠️ SAY WHAT THIS DOES NOT DO. Choosing a season changes the
            // COLOURS and nothing else — no greeting card, no fast tick, no
            // sehri times. Somebody picking "Ramadan" in September would
            // otherwise reasonably expect the month's features to arrive with
            // it, and be confused when they did not.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, 0, spaceScreen, spaceSmall),
              child: Text(
                'Changes the colours only. Fasting, prayer times and the '
                'greetings always follow the real month.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: context.textSecondary),
              ),
            ),
            RadioGroup<ThemeSeasonChoice>(
              groupValue: current,
              onChanged: (picked) {
                if (picked == null) return;
                AppFeedback.tap();
                ref.read(themeSeasonSettingProvider.notifier).choose(picked);
                Navigator.of(sheetContext).pop();
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final choice in ThemeSeasonChoice.values)
                    RadioListTile<ThemeSeasonChoice>(
                      value: choice,
                      // ⚠️ A COLOUR PICKER HAS TO SHOW THE COLOURS. Five rows
                      // of prose asking somebody to imagine "sage green" is a
                      // settings list, not a choice — and the one word each
                      // palette gets cannot carry a ground, an ink and a
                      // metal. The swatch is the row's actual content; the
                      // blurb is its caption.
                      secondary: _SeasonSwatch(choice: choice),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: spaceScreen, vertical: spaceMicro),
                      title: Text(choice.label,
                          style: AppTextStyles.bodyLarge
                              .copyWith(color: context.textPrimary)),
                      subtitle: Text(choice.blurb,
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: context.textSecondary)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: spaceStandard),
          ],
        ),
      ),
    ),
  );
}

/// The palette a row is offering, as one object.
///
/// Three stops, in the order the app uses them: [SeasonPalette.deep] for the
/// header a screen opens with, [SeasonPalette.accent] for the thing you press,
/// [SeasonPalette.highlight] for the metal on top. Ramadan's teal-into-gold is
/// legible at 40dp; so is Adha's burgundy. That is the whole argument for the
/// season being pickable at all.
class _SeasonSwatch extends StatelessWidget {
  const _SeasonSwatch({required this.choice});

  final ThemeSeasonChoice choice;

  @override
  Widget build(BuildContext context) {
    // ⚠️ AUTOMATIC BORROWS TODAY'S SEASON rather than showing a neutral chip.
    // A blank swatch beside "Automatic" reads as "no colour", which is what
    // Ordinary means — and those two rows are exactly the pair people confuse.
    final season = choice.pinned ?? seasonToday();
    final pal = SeasonPalette.resolve(
      season,
      Theme.of(context).brightness,
    );

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radiusSmall),
        border: Border.all(color: context.hairline),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [pal.deep, pal.accent, pal.highlight],
          stops: const [0, 0.55, 1],
        ),
      ),
    );
  }
}
