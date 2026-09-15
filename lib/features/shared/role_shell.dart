import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/member_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/nudge_provider.dart';
import '../../widgets/achievement_banner.dart';
import '../../widgets/achievement_overlay.dart';
import '../../widgets/acting_banner.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/nudge_banner.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/shimmer_list.dart';

/// The frame every role dashboard sits in: role-aware bottom nav, plus the
/// achievement queue rendered above everything.
///
/// The queue lives here rather than in each dashboard so CLAUDE.md rule 8 holds
/// by construction — there is exactly one place that can show a celebration, so
/// two cannot overlap no matter which screen triggers them. Major achievements
/// take the full-screen overlay, minor ones the top banner.
/// ⚠️ THE APP BAR AND THE FAB USED TO LIVE HERE and deliberately do not any
/// more. Every tab screen passed its own through, which is why all 29 of them
/// had to know their role's tab index and tab switcher just to draw a title.
/// The tabs are Navigators now, so each screen owns its own Scaffold and this
/// one carries only what is genuinely shared: the nav, the offline banner, the
/// nudge banner and the achievement queue.
class RoleShell extends ConsumerWidget {
  final Profile profile;
  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  final Widget body;

  const RoleShell({
    required this.profile,
    required this.currentIndex,
    required this.onTabSelected,
    required this.body,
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
      // Which of these are still owed a celebration is the DATABASE's answer
      // now, not this device's — see `uncelebrated`.
      _celebrateNew(earned, notifier);
    });

    // ⚠️ ONLY THE SCAFFOLD BELOW BRINGS A MATERIAL, AND IT COVERS ONLY ITSELF.
    //
    // Every other child of this Stack is outside it, and a `Text` with no
    // Material ancestor inherits Flutter's unstyled-text fallback — a double
    // yellow underline under every word. Each overlay therefore carries its own
    // `Material`; see `achievement_banner.dart` for what it cost when two of
    // them did not, and `test/widgets/overlay_material_test.dart` for the guard
    // that now lists them.
    return Stack(
      children: [
        Scaffold(
          // The nav is a floating capsule now, so the body runs UNDER it and
          // the page reads as one surface. Scroll views pad past it with
          // navCapsuleHeight, and a tab screen's FAB clears it with
          // aboveNavCapsule.
          extendBody: true,
          // ⚠️ THE BANNER SITS ABOVE EVERYTHING, on every tab, and cannot be
          // dismissed. While a head holds a vacant seat this application is
          // indistinguishable from running your own halqa, and forgetting
          // which is the one failure the seat can produce. See ActingBanner.
          body: Column(
            children: [
              const ActingBanner(),
              Expanded(child: body),
            ],
          ),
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

/// Play the celebrations this person is still owed, then record that they were
/// played — server-side, because that is the only place the answer survives.
///
/// ⚠️ THIS USED TO KEEP A "SEEN" LIST IN A HIVE BOX, and BUILD_18 item 23 is
/// what it cost. First one key for the whole device, so two people sharing a
/// phone replayed each other's badges; then one key per user id, which reads
/// correctly and STILL failed on the device. There was no third local-storage
/// theory worth shipping, because the mistake was not in the list — it was in
/// keeping the list on the phone. A reinstall, cleared app data, a Hive write
/// that never flushed, or simply a second device all wipe it, and none of them
/// report anything: the parade just plays again.
///
/// `110` moved the answer next to the award, where it belongs, and the whole
/// seen-set went with it.
///
/// The marking is deliberately NOT awaited and NOT retried. If it fails —
/// offline, mid-flight sign-out — the worst case is one badge celebrated twice,
/// which is the failure this whole path is trying to avoid but is still far
/// better than blocking a celebration on a round trip, or swallowing it.
void _celebrateNew(
  List<EarnedAchievement> earned,
  AchievementQueueNotifier notifier,
) {
  final owed = uncelebrated(earned);
  if (owed.isEmpty) return;

  notifier.enqueueAll(owed.map((e) => e.achievement));
  markAchievementsCelebrated([for (final e in owed) e.achievement.id]);
}

/// The awards still owed a celebration, oldest first.
///
/// Pure, so it can be tested — the failure it guards against is invisible by
/// nature: nothing throws, nothing logs, a badge is simply shown twice or not
/// at all.
///
/// Oldest first because somebody who earned three at once should see them in
/// the order they actually reached them, and `myAchievements` comes back
/// newest first.
///
/// ⚠️ THE "FRESH DEVICE IS NOT A PARADE" RULE IS STILL ENFORCED, just not
/// here. It is `110`'s backfill: every award that existed before that patch
/// was stamped celebrated, once and permanently. So signing in on a new phone
/// returns a full shelf with `celebrated` already true and shows nothing,
/// while a member earning their genuine first badge still gets it.
List<EarnedAchievement> uncelebrated(List<EarnedAchievement> earned) =>
    earned.reversed.where((e) => !e.celebrated).toList();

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

/// The frame for a role's TABS, driven by `StatefulShellRoute.indexedStack`.
///
/// ── WHY THE TABS STOPPED BEING SEPARATE ROUTES ────────────────────────────
///
/// Every tab used to be its own top-level route, and every tab switch was a
/// `context.go` — a full route replacement. That meant switching tabs threw the
/// outgoing screen away, rebuilt the incoming one from nothing, and played a
/// page transition on the way. The owner described the result exactly: leaving
/// More felt "like a curtain", and the whole app felt like it was "getting
/// stuck" rather than taking its time.
///
/// None of that was a slow query. It was the navigator doing demolition work
/// four or five times a minute. An `indexedStack` keeps every tab alive in its
/// own Navigator, so a switch is an index change: no transition, no rebuild,
/// and each tab keeps its own scroll position and its own back stack.
///
/// ⚠️ DRILL-DOWNS ARE DELIBERATELY *NOT* IN A BRANCH. A route declared inside
/// a branch pushes onto that branch's navigator, so the nav capsule stays over
/// it — and none of those screens pad for the capsule, so their last row would
/// sit underneath it. Book detail, stock, requests and the rest stay top-level
/// siblings of the shell, which puts them on the root navigator and covers the
/// nav exactly as they did before.
class RoleTabShell extends ConsumerWidget {
  final StatefulNavigationShell shell;

  const RoleTabShell(this.shell, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    return RoleShell(
      profile: profile,
      currentIndex: shell.currentIndex,
      // Tapping the tab you are already on pops that branch back to its root,
      // which is what every phone does and what makes a deep stack escapable
      // without hunting for Back.
      onTabSelected: (i) =>
          shell.goBranch(i, initialLocation: i == shell.currentIndex),
      body: shell,
    );
  }
}

/// `endFloat`, raised by the height of the floating nav capsule.
///
/// ⚠️ NEEDED ONLY BECAUSE THE SCAFFOLDS ARE NESTED NOW. `RoleShell` owns the
/// one Scaffold that carries the capsule; a tab screen brings its own Scaffold
/// for its app bar and body. Flutter lifts a FAB above a bottom bar on the
/// SAME Scaffold — the inner one has no bottom bar, so without this its FAB
/// sits underneath the capsule. Thirteen screens have a FAB, so it is said
/// once here and named on each of them.
class _AboveNavCapsule extends StandardFabLocation
    with FabEndOffsetX, FabFloatOffsetY {
  const _AboveNavCapsule();

  @override
  double getOffsetY(ScaffoldPrelayoutGeometry geometry, double adjustment) =>
      super.getOffsetY(geometry, adjustment) - navCapsuleHeight;

  @override
  String toString() => 'FloatingActionButtonLocation.aboveNavCapsule';
}

const aboveNavCapsule = _AboveNavCapsule();
