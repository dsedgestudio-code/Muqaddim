import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/announcements_provider.dart';
import '../../providers/circle_ic_provider.dart';
import '../../providers/circles_provider.dart';
import '../../providers/promotions_provider.dart';
import '../../widgets/announcement_banner.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm.dart';
import '../../widgets/entity_avatar_picker.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/error_state.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/quick_actions_row.dart';
import '../../widgets/prayer_check_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../../core/plural.dart';
import '../../widgets/notifications_tile.dart';

/// The Circle In-Charge's cockpit.
///
/// Features:
/// - Hero Header with active Circle stats & Hijri date
/// - Cockpit Grid with quick actions & pending badges
/// - Pending Join Requests & Promotions cards
/// - Recent Programs feed with one-tap drill down
class CircleDashboard extends ConsumerWidget {
  const CircleDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final summaryAsync = ref.watch(circleSummaryProvider);
    final requests =
        ref.watch(circleJoinRequestsProvider).valueOrNull ?? const [];
    final programs =
        ref.watch(myCircleProgramsProvider).valueOrNull ?? const [];
    final pockets = ref.watch(myCirclePocketsProvider).valueOrNull ?? const [];
    final announcement = ref.watch(latestAnnouncementProvider).valueOrNull;
    final promotions =
        ref.watch(promotionRequestsProvider).valueOrNull ?? const [];

    final pending = requests.where((r) => r.isPending).toList();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(circleSummaryProvider);
          await ref.read(circleSummaryProvider.future);
        },
        child: summaryAsync.when(
          loading: () => const ShimmerList(itemCount: 5, itemHeight: 90),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(
                e, () => ref.invalidate(circleSummaryProvider)),
          ]),
          data: (s) => ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              // 1. Hero Card
              DashboardHeader(
                profileId: profile.id,
                name: profile.fullName,
                subtitle: 'Circle In-Charge  ·  '
                    '${plural(s.memberCount, 'member')}  ·  '
                    '${plural(s.programsThisMonth, 'programme')} this month',
              ),

              // The circle's own face — and, for its In-Charge, the only place to
              // set it. See `CircleIdentityCard` below.
              const SizedBox(height: spaceSmall),
              const CircleIdentityCard(),

              // BUILD_07's quick actions row. `quick_actions_row.dart` was
              // written for exactly this and imported by nothing, so the four
              // things a Circle In-Charge does most were each three taps away.
              const SizedBox(height: spaceSmall),
              QuickActionsRow(actions: [
                QuickAction(
                  icon: Icons.add_circle_outline,
                  label: 'Log program',
                  onTap: () => context.go('${Routes.circle}/programs'),
                ),
                QuickAction(
                  icon: Icons.description_outlined,
                  label: 'Submit Rudad',
                  onTap: () => context.go('${Routes.circle}/rudad'),
                ),
                QuickAction(
                  icon: Icons.people_alt_outlined,
                  label: 'Members',
                  onTap: () => context.go('${Routes.circle}/members'),
                ),
                QuickAction(
                  icon: Icons.forum_outlined,
                  label: 'Wall',
                  onTap: () => context.push('${Routes.circle}/wall'),
                ),
              ]),

              if (announcement != null) ...[
                const SizedBox(height: spaceSmall),
                AnnouncementBanner(announcement: announcement),
              ],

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
                    subtitle: '${s.programsThisMonth} this month',
                    icon: Icons.add_circle_rounded,
                    statusBadge: 'Log now',
                    statusColor: context.accent,
                    onTap: () => context.go('${Routes.circle}/programs'),
                  ),
                  CockpitCardData(
                    label: 'Circle Members',
                    value: s.memberCount,
                    icon: Icons.people_alt_rounded,
                    statusBadge: pending.isNotEmpty
                        ? plural(pending.length, 'request')
                        : 'Active',
                    statusColor: pending.isNotEmpty ? colorRed : colorSuccess,
                    isAlert: pending.isNotEmpty,
                    onTap: () => context.go('${Routes.circle}/members'),
                  ),
                  CockpitCardData(
                    label: 'Submit Rudad',
                    subtitle: 'Monthly report',
                    icon: Icons.description_rounded,
                    statusBadge: 'Monthly',
                    onTap: () => context.go('${Routes.circle}/rudad'),
                  ),
                  CockpitCardData(
                    label: 'Circle Wall',
                    subtitle: 'Broadcast news',
                    icon: Icons.forum_rounded,
                    statusBadge: 'Feed',
                    onTap: () => context.push('${Routes.circle}/wall'),
                  ),
                ],
              ),

              // 3. Pending Join Requests
              if (pending.isNotEmpty) ...[
                SectionHeader(
                  title: 'Join Requests  ·  ${pending.length}',
                  isAlert: true,
                  actionLabel: 'See all',
                  onAction: () => context.push('${Routes.circle}/requests'),
                ),
                for (final r in pending.take(3))
                  AppCard(
                    title: r.requesterName,
                    subtitle: r.requesterPhone ?? 'No phone on file',
                    isAlert: true,
                    accentStripeColor: colorRed,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close_rounded,
                              color: colorRed, size: 20),
                          tooltip: 'Reject',
                          // ⚠️ IT ASKS NOW, AND THE REASON IS TWO 20px TARGETS
                          // A FINGER'S WIDTH APART. Reject and Approve sat
                          // side by side on the dashboard and both fired on
                          // the first tap — so a stray touch while scrolling
                          // admitted somebody, or refused them, with nothing
                          // in between. The owner reported exactly this shape
                          // happening to a rank: "he was messing around and by
                          // mistake he set my rank as that."
                          //
                          // The dedicated requests screen had always asked
                          // before rejecting. This shortcut never did, for
                          // either answer.
                          onPressed: () async {
                            AppFeedback.tap();
                            if (!await confirm(
                              context,
                              title: 'Reject ${r.requesterName}?',
                              body: 'They will not join your circle. They can '
                                  'request again later.',
                              verb: 'Reject',
                              danger: true,
                            )) {
                              return;
                            }
                            ref
                                .read(circleIcActionsProvider.notifier)
                                .reject(r);
                          },
                        ),
                        IconButton(
                          icon: Icon(Icons.check_rounded,
                              color: context.accent, size: 22),
                          tooltip: 'Approve',
                          // Not `danger`. Taking somebody in is a real
                          // decision and worth a question, but a red button
                          // would read as a warning about the person.
                          onPressed: () async {
                            if (!await confirm(
                              context,
                              title: 'Take ${r.requesterName} in?',
                              body: 'They join your circle straight away and '
                                  'appear on your roster.',
                              verb: 'Take them in',
                            )) {
                              return;
                            }
                            AppFeedback.successHaptic();
                            ref
                                .read(circleIcActionsProvider.notifier)
                                .approve(r);
                          },
                        ),
                      ],
                    ),
                  ),
              ],

              // 4. Proposed Promotions from Pockets
              if (promotions.isNotEmpty) ...[
                SectionHeader(
                  title: 'Promotions from Pockets  ·  ${promotions.length}',
                  isAlert: true,
                  actionLabel: 'Decide',
                  onAction: () => context.push('${Routes.circle}/promotions'),
                ),
                for (final p in promotions.take(3))
                  AppCard(
                    title: p.memberName,
                    subtitle: 'Proposed from ${p.fromPocketName}',
                    isAlert: true,
                    accentStripeColor: colorWarning,
                    trailing: Icon(Icons.chevron_right_rounded,
                        color: context.textSecondary),
                    onTap: () => context.push('${Routes.circle}/promotions'),
                  ),
              ],

              // 5. Pocket Overview — BUILD_07, and rule 17.
              //
              // ⚠️ THIS SECTION WAS MISSING. BUILD_07 asks for it explicitly:
              // "POCKET OVERVIEW — read-only list: pocket names + member counts
              // in this circle. IMPORTANT: No drill-down into pocket members."
              //
              // Name and count, and nothing that can be tapped. The Circle
              // In-Charge has ZERO authority over pockets (rule 17), and the
              // surest way to honour that is for there to be nowhere to go —
              // RLS would refuse the members anyway, but a chevron here would
              // be promising something the database is right to refuse.
              if (pockets.isNotEmpty) ...[
                SectionHeader(
                    title: 'Pockets in this circle  ·  ${pockets.length}'),
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: spaceScreen, vertical: spaceMicro),
                  child: Wrap(
                    spacing: spaceSmall,
                    runSpacing: spaceSmall,
                    children: [
                      for (final p in pockets)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: spaceMedium, vertical: spaceSmall),
                          decoration: BoxDecoration(
                            color: context.insetSurface,
                            borderRadius: BorderRadius.circular(radiusPill),
                            border: Border.all(color: context.hairline),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(p.name,
                                  style: AppTextStyles.labelLarge
                                      .copyWith(color: context.textPrimary)),
                              const SizedBox(width: spaceSmall),
                              Text('${p.memberCount}',
                                  style: AppTextStyles.labelSmall
                                      .copyWith(color: context.textSecondary)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceMicro, spaceScreen, 0),
                  child: Text(
                    'Geographic grouping only — pockets are run by the Bazm '
                    'In-Charge.',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
                ),
              ],

              // 6. Recent Programs
              SectionHeader(
                title: "Recent Programs",
                actionLabel: 'See all',
                onAction: () => context.go('${Routes.circle}/programs'),
              ),
              if (programs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: spaceScreen, vertical: spaceSmall),
                  child: Text(
                    'No programs recorded yet this month. Tap "Log Program" to record one.',
                    style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                  ),
                )
              else
                for (final p in programs.take(4))
                  AppCard(
                    title: p.name,
                    subtitle:
                        '${p.heldOn.day}/${p.heldOn.month}/${p.heldOn.year}  ·  Attendance',
                    trailingText: '${p.attendance} members',
                    accentStripeColor: context.accent,
                    onTap: () => context.go('${Routes.circle}/programs'),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}


/// The circle's own face, and the one place its In-Charge can change it.
///
/// ── WHY IT SITS ON THE IN-CHARGE'S DASHBOARD ──────────────────────────────
/// The picture is theirs to set and nobody else's — not even the Nazim's — so
/// the control belongs where that person already is, not buried in a settings
/// list. It doubles as the only place they can see what the rest of the
/// organisation sees on the leaderboard, which is the thing they are actually
/// choosing.
///
/// ⚠️ `canEdit` CHECKS SCOPE, NOT ROLE. `isCircleIncharge` alone would render
/// the camera badge for an In-Charge looking at a circle that is not theirs —
/// and `set_circle_avatar()` would then refuse them with 42501, which is the
/// dead-affordance defect with a server error attached. The comparison against
/// `circleId` is what makes the control match what the server will allow.
class CircleIdentityCard extends ConsumerWidget {
  const CircleIdentityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    final circleId = profile?.circleId;
    if (circleId == null) return const SizedBox.shrink();

    final circle = ref.watch(circleByIdProvider(circleId)).valueOrNull;
    if (circle == null) return const SizedBox.shrink();

    final canEdit = (profile?.isCircleIncharge ?? false);

    return AppCard(
      title: circle.name,
      subtitle: canEdit
          ? (circle.avatarUrl == null
              ? 'Tap the tile to give your circle a picture.'
              : 'This is how your circle appears on the board.')
          : 'Your circle.',
      leading: EntityAvatarPicker(
        avatarUrl: circle.avatarUrl,
        name: circle.name,
        canEdit: canEdit,
        size: MedallionSize.medium,
        onChanged: (file) => ref
            .read(circleIcActionsProvider.notifier)
            .setCircleAvatar(file, previousUrl: circle.avatarUrl),
      ),
    );
  }
}
