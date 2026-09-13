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
        leading: Icon(icon, color: alert ? colorRed : colorPrimary),
        trailing: trailing ??
            const Icon(Icons.chevron_right, color: colorTextSecondary),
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
        // Only while there is a season to decline. Most of the year this is a
        // switch that changes nothing, and a preference with no visible effect
        // is one people flip to find out what it does.
        if (seasonToday() != IslamicSeason.none)
          MoreTile(
            icon: Icons.brightness_4_outlined,
            label: seasonToday() == IslamicSeason.ramadan
                ? 'Ramadan theme'
                : 'Eid theme',
            subtitle: ref.watch(seasonalThemeSettingProvider)
                ? 'On — the app wears its seasonal colours.'
                : 'Off — the ordinary colours.',
            onTap: () => ref
                .read(seasonalThemeSettingProvider.notifier)
                .setOn(!ref.read(seasonalThemeSettingProvider)),
            trailing: Switch(
              value: ref.watch(seasonalThemeSettingProvider),
              onChanged: (v) =>
                  ref.read(seasonalThemeSettingProvider.notifier).setOn(v),
            ),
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
