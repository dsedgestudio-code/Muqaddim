import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../models/program.dart';
import '../../providers/announcements_provider.dart';
import '../../providers/pocket_ic_provider.dart';
import '../../widgets/announcement_banner.dart';
import '../../widgets/app_card.dart';
import '../../widgets/entity_avatar_picker.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/quick_actions_row.dart';
import '../../widgets/prayer_check_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/streak_badge.dart';
import '../shared/incoming_transfers.dart';
import '../shared/role_shell.dart';
import '../../core/plural.dart';
import '../../widgets/notifications_tile.dart';

/// The Pocket In-Charge's cockpit.
///
/// Features:
/// - Hero Header with pocket members & programs count
/// - 2x2 Cockpit Grid (Log Program, Take Attendance, Submit Rudad, Pocket Wall)
/// - Attendance Leaderboard with streaks
/// - Recent Programs feed with one-tap attendance drilldown
/// - Missed program follow-up alert section
class PocketDashboard extends ConsumerWidget {
  const PocketDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final summaryAsync = ref.watch(pocketSummaryProvider);
    final pocket = ref.watch(myPocketProvider).valueOrNull;
    final leaders =
        ref.watch(pocketStreakLeadersProvider).valueOrNull ?? const [];
    final absent =
        ref.watch(absentFromLastProgramProvider).valueOrNull ?? const [];
    final announcement = ref.watch(latestAnnouncementProvider).valueOrNull;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(pocketSummaryProvider);
          await ref.read(pocketSummaryProvider.future);
        },
        child: summaryAsync.when(
          loading: () => const ShimmerList(itemCount: 5, itemHeight: 90),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(
                e, () => ref.invalidate(pocketSummaryProvider)),
          ]),
          data: (s) {
            if (pocket == null) {
              return const EmptyState(
                illustration: EmptyStateArt.members,
                title: 'No pocket assigned',
                subtitle:
                    'The Nazim assigns a pocket to its In-Charge. Once assigned, everything appears here.',
              );
            }

            return ListView(
              padding:
                  const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
              children: [
                // 1. Hero Card
                DashboardHeader(
                  profileId: profile.id,
                  name: profile.fullName,
                  subtitle: 'Pocket In-Charge  ·  '
                      '${plural(s.memberCount, 'member')}  ·  '
                      '${plural(s.programsThisMonth, 'programme')} this month',
                ),

                // BUILD_09's quick actions row — same widget, same reason.
                //
                // "Mark attendance" points at the programmes list rather than
                // straight at an attendance screen: attendance belongs to a
                // PROGRAMME, and there is no way to know which one is meant
                // until one is picked.
                const SizedBox(height: spaceSmall),
                // The pocket's own face — and, for its In-Charge, the only place
                // to set it. See `PocketIdentityCard` below.
                const SizedBox(height: spaceSmall),
                const PocketIdentityCard(),

                QuickActionsRow(actions: [
                  QuickAction(
                    icon: Icons.add_circle_outline,
                    label: 'Log program',
                    onTap: () => context.go('${Routes.pocket}/programs'),
                  ),
                  QuickAction(
                    icon: Icons.how_to_reg_outlined,
                    label: 'Attendance',
                    onTap: () => context.go('${Routes.pocket}/programs'),
                  ),
                  QuickAction(
                    icon: Icons.description_outlined,
                    label: 'Submit Rudad',
                    onTap: () => context.go('${Routes.pocket}/rudad'),
                  ),
                  QuickAction(
                    icon: Icons.forum_outlined,
                    label: 'Wall',
                    onTap: () => context.push('${Routes.pocket}/wall'),
                  ),
                ]),

                if (announcement != null) ...[
                  const SizedBox(height: spaceSmall),
                  AnnouncementBanner(announcement: announcement),
                ],

                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceSmall, spaceScreen, 0),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: context.pillTint.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(radiusPill),
                      border: Border.all(color: context.hairline),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.location_on_rounded,
                            size: 14, color: context.accent),
                        const SizedBox(width: 6),
                        Text(
                          '${pocket.name}  ·  ${pocket.circleName}',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: context.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ⚠️ ABOVE EVERYTHING ELSE, AND ON THE DASHBOARD RATHER THAN
                // IN A SCREEN OF ITS OWN. Pockets have no join requests — rule
                // 18, no self-join — so there is no requests screen for this
                // to live on the way the circle's does. The owner's call was a
                // card here, and that is right for a second reason: another
                // In-Charge is waiting on this answer, and a pocket In-Charge
                // has no habit of opening a screen that is empty every other
                // day of the year.
                //
                // Draws nothing at all when nobody is being sent.
                const IncomingTransfers(withHeader: false),

                // 2. Cockpit Grid (2x2)
                // The same day asks the same of everyone. Holding a responsibility
                // does not change what five prayers are, so this card is identical
                // on every role's dashboard.
                const PrayerCheckCard(),

                const SectionHeader(title: 'Quick Cockpit'),
                CockpitGrid(
                  crossAxisCount: 2,
                  cards: [
                    notificationsCard(context, ref),
                    CockpitCardData(
                      label: 'Log Program',
                      subtitle: 'Record gathering',
                      icon: Icons.add_circle_rounded,
                      statusBadge: 'Log now',
                      statusColor: context.accent,
                      onTap: () => context.go('${Routes.pocket}/programs'),
                    ),
                    CockpitCardData(
                      label: 'Attendance',
                      subtitle: '${s.programsThisMonth} logged',
                      icon: Icons.checklist_rtl_rounded,
                      statusBadge: 'Checklist',
                      onTap: () => context.go('${Routes.pocket}/programs'),
                    ),
                    CockpitCardData(
                      label: 'Submit Rudad',
                      subtitle: 'Monthly report',
                      icon: Icons.description_rounded,
                      statusBadge: 'Monthly',
                      onTap: () => context.go('${Routes.pocket}/rudad'),
                    ),
                    CockpitCardData(
                      label: 'Pocket Wall',
                      subtitle: 'Announcements',
                      icon: Icons.forum_rounded,
                      statusBadge: 'Feed',
                      onTap: () => context.push('${Routes.pocket}/wall'),
                    ),
                  ],
                ),

                // 3. Recent Programs
                SectionHeader(
                  title: "Recent Programs",
                  actionLabel: 'See all',
                  onAction: () => context.go('${Routes.pocket}/programs'),
                ),
                if (!s.hasLoggedAnything)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: Text(
                      'No programs logged yet this month. Tap "Log Program" after holding one.',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                    ),
                  )
                else
                  for (final p in _recent(ref))
                    AppCard(
                      title: p.name,
                      subtitle:
                          '${p.heldOn.day}/${p.heldOn.month}/${p.heldOn.year}  ·  Attendance',
                      // The noun agrees with the DENOMINATOR — "0/1 member",
                      // not "0/1 members" — because it is the roster being
                      // counted, not the turnout.
                      trailingText:
                          '${p.attendance}/${plural(s.memberCount, 'member')}',
                      accentStripeColor: context.accent,
                      onTap: () =>
                          context.push('${Routes.pocket}/attendance/${p.id}'),
                    ),

                // 4. Attendance Leaders
                if (leaders.isNotEmpty) ...[
                  const SectionHeader(title: 'Attendance Leaders'),
                  for (var i = 0; i < leaders.length.clamp(0, 3); i++)
                    AppCard(
                      title: leaders[i].fullName,
                      subtitle: 'Consistent Member  ·  Rank ${i + 1}',
                      trailing: StreakBadge(streak: leaders[i].streak),
                      accentStripeColor: colorSuccess,
                    ),
                ],

                // 5. Follow-up Needed (Absent)
                if (absent.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Missed Last Program  ·  ${absent.length}',
                    isAlert: true,
                  ),
                  for (final m in absent.take(3))
                    AppCard(
                      title: m.fullName,
                      subtitle: m.phone?.isNotEmpty == true
                          ? m.phone
                          : 'No phone recorded',
                      isAlert: true,
                      accentStripeColor: colorRed,
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  static List<Program> _recent(WidgetRef ref) {
    final all = ref.watch(myPocketProgramsProvider).valueOrNull ?? const [];
    return all.take(3).toList();
  }
}


/// The pocket's own face, and the one place its In-Charge can change it.
///
/// The circle side's twin — see `CircleIdentityCard` in `circle_dashboard.dart`
/// for the reasoning, which is identical: the picture belongs to the entity,
/// only that entity's own In-Charge may set it (not the Nazim), and the control
/// lives where that person already is.
///
/// ⚠️ `canEdit` CHECKS SCOPE, NOT ROLE. `myPocket` already resolves to the
/// caller's OWN pocket, so the role flag is the only remaining condition here —
/// but `set_pocket_avatar()` re-checks both server-side, and if this ever
/// starts rendering some other pocket it must gain the id comparison the
/// circle card makes.
class PocketIdentityCard extends ConsumerWidget {
  const PocketIdentityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    final pocket = ref.watch(myPocketProvider).valueOrNull;
    if (pocket == null) return const SizedBox.shrink();

    final canEdit = profile?.isPocketIncharge ?? false;

    return AppCard(
      title: pocket.name,
      subtitle: canEdit
          ? (pocket.avatarUrl == null
              ? 'Tap the tile to give your pocket a picture.'
              : 'This is how your pocket appears on the board.')
          : 'Your pocket.',
      leading: EntityAvatarPicker(
        avatarUrl: pocket.avatarUrl,
        name: pocket.name,
        canEdit: canEdit,
        size: MedallionSize.medium,
        onChanged: (file) => ref
            .read(pocketAvatarActionsProvider.notifier)
            .setPocketAvatar(file, previousUrl: pocket.avatarUrl),
      ),
    );
  }
}
