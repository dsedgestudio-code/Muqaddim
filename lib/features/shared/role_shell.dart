import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../app/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/member_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/nudge_provider.dart';
import '../../widgets/achievement_banner.dart';
import '../../widgets/achievement_overlay.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/nudge_banner.dart';
import '../../widgets/offline_banner.dart';

/// The frame every role dashboard sits in: role-aware bottom nav, plus the
/// achievement queue rendered above everything.
///
/// The queue lives here rather than in each dashboard so CLAUDE.md rule 8 holds
/// by construction — there is exactly one place that can show a celebration, so
/// two cannot overlap no matter which screen triggers them. Major achievements
/// take the full-screen overlay, minor ones the top banner.
class RoleShell extends ConsumerWidget {
  final Profile profile;
  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;

  const RoleShell({
    required this.profile,
    required this.currentIndex,
    required this.onTabSelected,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(achievementQueueNotifierProvider);
    final current = queue.isEmpty ? null : queue.first;
    final notifier = ref.read(achievementQueueNotifierProvider.notifier);

    // Awards are made server-side by `recalculate_engagement()`, so the client
    // never knows it earned something — it only sees a longer list next time it
    // asks. This is what turns that into a celebration, and it lives here
    // rather than on the member dashboard because staff attend programs too:
    // a Circle In-Charge has an engagement row like anyone else.
    ref.listen(myAchievementsProvider, (_, next) {
      final earned = next.valueOrNull;
      if (earned == null || earned.isEmpty) return;
      _celebrateNew(earned, notifier);
    });

    return Stack(
      children: [
        Scaffold(
          // The nav is a floating capsule now, so the body runs UNDER it and
          // the page reads as one surface. Scroll views pad past it with
          // .
          extendBody: true,
          appBar: appBar,
          body: body,
          floatingActionButton: floatingActionButton,
          bottomNavigationBar: AppBottomNav(
            profile: profile,
            currentIndex: currentIndex,
            onTap: onTabSelected,
            badges: _badgesFor(profile, ref.watch(rudadBadgeCountProvider)),
          ),
        ),

        // Offline connectivity banner — slides in from the bottom when the
        // network is down and hides when it returns. Every role sees this.
        //
        // Sits ABOVE the nav capsule rather than behind it: the capsule now
        // floats clear of the bottom edge, and a banner at `bottom: 0` would
        // have been half-hidden underneath it.
        const Positioned(
          bottom: navCapsuleHeight,
          left: 0,
          right: 0,
          child: OfflineBanner(),
        ),

        // Nazim nudge — a dismissable banner for in-charges. Only shown if
        // the current user has unread nudges.
        if (profile.isCircleIncharge ||
            profile.isPocketIncharge ||
            profile.isBazmIncharge)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 0,
            right: 0,
            child: _NudgeBannerSlot(ref: ref),
          ),

        // Minor achievement — banner from the top.
        if (current != null && !current.isMajor)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 0,
            right: 0,
            child: AchievementBanner(
              key: ValueKey(current.id),
              achievement: current,
              onDismissed: notifier.dequeue,
            ),
          ),

        // Major achievement — full screen, above the nav bar too.
        if (current != null && current.isMajor)
          Positioned.fill(
            child: AchievementOverlay(
              key: ValueKey(current.id),
              achievement: current,
              onDismissed: notifier.dequeue,
            ),
          ),
      ],
    );
  }
}

/// Where the Rudad badge goes, per role.
///
/// The tab set differs by role, so the index does too — and the Nazim has no
/// Rudad tab at all: they receive reports through More rather than filing one,
/// so their badge sits on More.
///
/// Computed here rather than passed in by every screen: a badge that only
/// appears on some screens is worse than none, because its absence stops
/// meaning anything.
Map<int, int> _badgesFor(Profile profile, int rudadCount) {
  if (rudadCount == 0) return const {};

  if (profile.isCircleIncharge ||
      profile.isBazmIncharge ||
      profile.isPocketIncharge) {
    return {3: rudadCount};
  }
  if (profile.isNazim) return {4: rudadCount};

  // Finance, Library and members never file or receive a Rudad, so a
  // notification of that kind should not reach them at all — and if one
  // somehow does, it has no tab to sit on.
  return const {};
}

/// Queue anything earned since the last time this device looked.
///
/// The seen-set is persisted in the `engagement` Hive box, which main.dart
/// opens before runApp — so a badge is celebrated once, not on every rebuild
/// and not again after a restart.
///
/// ⚠️ A FRESH DEVICE IS NOT A PARADE. Signing in somewhere new returns every
/// badge ever earned at once. With no stored set and more than one badge
/// present, they are marked seen silently: eleven overlays in a row is not a
/// celebration, it is a modal the user has to fight through. A member earning
/// their genuine first badge has exactly one, so that case still plays.
void _celebrateNew(
  List<EarnedAchievement> earned,
  AchievementQueueNotifier notifier,
) {
  if (!Hive.isBoxOpen('engagement')) return;
  final box = Hive.box('engagement');

  final stored = box.get('seen_achievements');
  final seen = (stored as List?)?.cast<String>().toSet();
  final allIds = earned.map((e) => e.achievement.id).toList();

  if (seen == null) {
    if (earned.length > 1) {
      box.put('seen_achievements', allIds);
      return;
    }
  } else {
    final fresh =
        earned.where((e) => !seen.contains(e.achievement.id)).toList();
    if (fresh.isEmpty) return;
    // Oldest first, so a member who earned three at once sees them in the
    // order they were actually reached.
    notifier.enqueueAll(fresh.reversed.map((e) => e.achievement));
    box.put('seen_achievements', allIds);
    return;
  }

  notifier.enqueueAll(earned.reversed.map((e) => e.achievement));
  box.put('seen_achievements', allIds);
}

/// Convenience for dashboards that only need the signed-in profile.
///
/// Returns null while the profile is still loading, so callers can show a
/// skeleton rather than assuming a value that is not there yet.
Profile? watchProfile(WidgetRef ref) =>
    ref.watch(currentProfileProvider).valueOrNull;

/// Shows the first unread Nazim nudge, if any.
///
/// Separated into its own widget so the nudge provider is only watched when
/// the profile is an in-charge — a member dashboard never subscribes.
class _NudgeBannerSlot extends StatelessWidget {
  final WidgetRef ref;

  const _NudgeBannerSlot({required this.ref});

  @override
  Widget build(BuildContext context) {
    final nudges = ref.watch(myNudgesProvider).valueOrNull;
    if (nudges == null || nudges.isEmpty) return const SizedBox.shrink();

    final first = nudges.first;
    return NudgeBanner(
      key: ValueKey(first.id),
      nudge: first,
    );
  }
}
