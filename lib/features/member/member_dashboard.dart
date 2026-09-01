import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/announcements_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/member_provider.dart';
import '../../widgets/announcement_banner.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/daily_hadith_card.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/entrance.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/membership_banner.dart';
import '../../models/program.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/milestone_badge.dart';
import '../../widgets/prayer_check_card.dart';
import '../../widgets/rsvp_bar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// The member's home.
///
/// ── WHAT WAS WRONG WITH IT ────────────────────────────────────────────────
/// Every other role's dashboard is four bands in a fixed order — header,
/// progress card, cockpit grid, activity feed. This one was: header, banner,
/// announcement, Hadith, prayer times, streak, achievements, programmes. No
/// cockpit at ALL, and the streak — which IS this role's progress card — sat
/// sixth, below two pieces of content.
///
/// It also rendered prayer times TWICE: `DashboardHeader` already carries a
/// prayer strip, and the body added a full `PrayerTimesWidget` under it. The
/// full screen now lives behind a cockpit tile, where someone who actually
/// wants Qibla and countdowns can reach it.
///
/// ── THE LADDER ────────────────────────────────────────────────────────────
/// `streak` counts CONSECUTIVE PROGRAMMES, not days — see the note on
/// [Milestone], which used to disagree with the server about what it measured.
/// The progress card now names the next tier and the gap to it, because a
/// member on 7 wants to know they are 3 from Ten Strong; four discs and no
/// arithmetic is decoration, not gamification.
class MemberDashboard extends ConsumerWidget {
  const MemberDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final engagementAsync = ref.watch(gamificationNotifierProvider);
    final attended = ref.watch(myAttendanceCountProvider).valueOrNull ?? 0;
    final earned = ref.watch(myAchievementsProvider).valueOrNull ?? const [];
    final upcoming =
        ref.watch(upcomingInvitationsProvider).valueOrNull ?? const [];
    final announcement = ref.watch(latestAnnouncementProvider).valueOrNull;

    return RoleShell(
      profile: profile,
      currentIndex: 0,
      onTabSelected: (i) => memberTab(context, i),
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(gamificationNotifierProvider);
          ref.invalidate(myAchievementsProvider);
          await ref.read(gamificationNotifierProvider.future);
        },
        child: engagementAsync.when(
          loading: () => const ShimmerList(itemCount: 4, itemHeight: 110),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(
                e, () => ref.invalidate(gamificationNotifierProvider)),
          ]),
          data: (engagement) {
            final streak = engagement?.streak ?? 0;
            final longest = engagement?.longestStreak ?? 0;

            return ListView(
              padding:
                  const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
              children: [
                // ── 1. Header ────────────────────────────────────────────
                DashboardHeader(
                  name: profile.fullName,
                  subtitle: _subtitle(attended, earned.length),
                  showAvatar: true,
                  avatarUrl: profile.avatarUrl,
                  onAvatarTap: () {
                    AppFeedback.tap();
                    context.push(Routes.profile);
                  },
                ),

                // ── The day, before the work ─────────────────────────────
                //
                // It floats up into the header rather than sitting in the gap
                // below it, and it is the first thing on every dashboard that
                // is not about the app. Owner's call, and the right one: the
                // header says who you are, this says what today is, and only
                // then does the screen start asking anything of you.
                const DailyHadithCard(),

                // A member with no circle needs to know where that stands
                // before they read anything about streaks they cannot build
                // yet. Renders nothing once they are placed.
                MembershipBanner(circleId: profile.circleId),

                // ── 2. Progress ──────────────────────────────────────────
                //
                // ONE card, two rhythms. Daily on top because it is the half
                // that moves today; the weekly gathering streak under a rule,
                // quieter, in a single line.
                //
                // They were two stacked cards, which is the mistake the Finance
                // dashboard already had rebuilt out of it — two cards of equal
                // weight read as two competing scores instead of one practice,
                // and neither gets acted on.
                PrayerCheckCard(
                  footer: _GatheringLine(streak: streak, longest: longest),
                ),

                // ── 3. Cockpit ───────────────────────────────────────────
                const SectionHeader(title: 'Yours'),
                CockpitGrid(
                  crossAxisCount: 2,
                  cards: [
                    CockpitCardData(
                      label: 'Honours',
                      subtitle: earned.isEmpty
                          ? 'Nothing yet — the first arrives on its own'
                          : '${earned.length} earned',
                      icon: Icons.workspace_premium_rounded,
                      onTap: () => context.push(Routes.honours),
                    ),
                    // ⚠️ WAS LABELLED "Programmes" AND OPENED THE WALL. There
                    // is no member programmes screen for it to open, so the
                    // tile promised one thing and did another. The count it
                    // carried is already in the header line above, and the
                    // wall is a real destination that had no tile — so the
                    // tile now says what it does.
                    CockpitCardData(
                      label: 'Circle wall',
                      subtitle: 'News from your In-Charge',
                      icon: Icons.forum_rounded,
                      onTap: () => context.push('${Routes.member}/wall'),
                    ),
                    CockpitCardData(
                      label: 'Prayer & Qibla',
                      subtitle: 'Times, countdown, direction',
                      icon: Icons.mosque_rounded,
                      onTap: () => context.push(Routes.utilities),
                    ),
                    CockpitCardData(
                      label: 'My profile',
                      subtitle: 'Photo, name and phone',
                      icon: Icons.person_rounded,
                      onTap: () => context.push(Routes.profile),
                    ),
                  ],
                ),

                // ── 4. Activity ──────────────────────────────────────────
                if (announcement != null) ...[
                  const SectionHeader(title: 'Announcement'),
                  AnnouncementBanner(announcement: announcement),
                ],

                // Coming up sits UNDER the Hadith, and each gathering carries
                // the answer buttons — so the one thing on this screen that
                // asks something of the member is the last thing they read.
                if (upcoming.isNotEmpty) ...[
                  const SectionHeader(title: 'Coming up'),
                  for (final (i, inv) in upcoming.take(4).indexed)
                    Entrance(
                      index: i,
                      child: _UpcomingCard(
                        program: inv.program,
                        postId: inv.postId,
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// The header line. Never "0 programmes · 0 badges" — opening an app to be
  /// told twice that you have done nothing is the worst possible first
  /// impression, and it is the state EVERY new member starts in.
  static String _subtitle(int attended, int badges) {
    if (attended == 0) return 'Welcome — your first gathering starts it all';
    final b = badges == 0 ? '' : '  ·  $badges badge${badges == 1 ? '' : 's'}';
    return '$attended programme${attended == 1 ? '' : 's'}$b';
  }

  static String _when(DateTime d) {
    final today = DateTime(DateTime.now().year, DateTime.now().month,
        DateTime.now().day);
    final day = DateTime(d.year, d.month, d.day);
    final delta = day.difference(today).inDays;

    if (delta == 0) return 'Today';
    if (delta == 1) return 'Tomorrow';
    if (delta > 1 && delta < 7) return 'In $delta days';
    return '${d.day}/${d.month}/${d.year}';
  }
}

/// The weekly rhythm, as one line inside the practice card.
///
/// This was a card of its own the same size as the daily one. Two equal cards
/// read as two scores; the gathering streak moves once a week and only for
/// people who could physically attend, so it belongs under a rule rather than
/// beside — present, but not competing with the thing that can be acted on
/// today.
class _GatheringLine extends StatelessWidget {
  final int streak;
  final int longest;

  const _GatheringLine({required this.streak, required this.longest});

  @override
  Widget build(BuildContext context) {
    final next = Milestone.next(streak);
    final prev = Milestone.reached(streak)?.programmes ?? 0;
    final span = (next?.programmes ?? prev) - prev;
    final fraction = span <= 0 ? 1.0 : ((streak - prev) / span).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.groups_rounded, size: 18, color: context.textSecondary),
            const SizedBox(width: spaceSmall),
            Expanded(
              child: Text(
                // The unit is named every time. The whole reason this ladder
                // was wrong once is that nobody could tell whether "7" meant
                // days or gatherings.
                streak == 0
                    ? 'Gatherings — your first starts the run'
                    : '$streak gathering${streak == 1 ? '' : 's'} in a row',
                style: AppTextStyles.labelLarge
                    .copyWith(color: context.textPrimary),
              ),
            ),
            if (next != null)
              Text(
                '${next.programmes - streak} to ${next.label}',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
          ],
        ),
        if (next != null) ...[
          const SizedBox(height: spaceSmall),
          ClipRRect(
            borderRadius: BorderRadius.circular(radiusSmall),
            child: SizedBox(
              height: 6,
              child: Row(
                // stretch, not the default centre — a childless ColoredBox
                // under loose vertical constraints collapses to nothing.
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: (fraction * 1000).round(),
                    child: ColoredBox(color: context.accent),
                  ),
                  Expanded(
                    flex: 1000 - (fraction * 1000).round(),
                    // insetSurface, NOT hairline — in dark mode hairline is a
                    // saturated blue, so an empty track reads as a full bar.
                    child: ColoredBox(color: context.insetSurface),
                  ),
                ],
              ),
            ),
          ),
        ] else if (longest > 0) ...[
          const SizedBox(height: spaceMicro),
          Text(
            'Every tier earned. Personal best: $longest in a row.',
            style: AppTextStyles.labelSmall.copyWith(color: context.textMuted),
          ),
        ],
      ],
    );
  }
}

/// A gathering that has not happened yet, and the answer it is waiting for.
///
/// The answer strip is the same [RsvpBar] the wall uses — one control, two
/// places, so the withdraw rule cannot drift. It appears only when the
/// programme was actually announced: RSVPs key to a wall post, so a programme
/// nobody posted about has nothing to answer, and a button that saved nowhere
/// would be worse than none.
class _UpcomingCard extends ConsumerWidget {
  final Program program;
  final String? postId;

  const _UpcomingCard({required this.program, required this.postId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rsvp = ref.watch(wallRsvpProvider).valueOrNull;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconMedallion(
                  icon: Icons.event_rounded,
                  tone: MedallionTone.wash,
                  size: MedallionSize.small,
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        program.name,
                        style: AppTextStyles.labelLarge
                            .copyWith(color: context.textPrimary),
                      ),
                      Text(
                        MemberDashboard._when(program.heldOn),
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (postId != null)
              RsvpBar(
                // Sits inside a card that already has a surface, so no second
                // recessed band.
                inset: false,
                tally: rsvp?.counts[postId!],
                mine: rsvp?.mine[postId!],
                onRespond: (r) async {
                  try {
                    await ref
                        .read(wallActionsProvider.notifier)
                        .respond(postId: postId!, response: r);
                  } catch (_) {
                    if (!context.mounted) return;
                    AppFeedback.showError(context,
                        message: 'Could not save your answer just now.');
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// The member's progress card — streak, and the next rung.
///
/// Uses the design system rather than a hand-built Container: this was one of
/// the raw `BoxDecoration` + `circular(16)` + hand-rolled shadow cards that
/// made the member area look unfinished next to the revamped screens.
class MemberStreakCard extends StatelessWidget {
  final int streak;
  final int longest;

  const MemberStreakCard(
      {required this.streak, required this.longest, super.key});

  @override
  Widget build(BuildContext context) {
    final next = Milestone.next(streak);
    final alive = streak > 0;

    // Progress towards the NEXT tier, measured from the previous one — so the
    // bar restarts at each rung instead of creeping imperceptibly from 0/50.
    final prev = Milestone.reached(streak)?.programmes ?? 0;
    final span = (next?.programmes ?? prev) - prev;
    final fraction = span <= 0 ? 1.0 : ((streak - prev) / span).clamp(0.0, 1.0);

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceStandard, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
          boxShadow: shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconMedallion(
                  icon: Icons.local_fire_department_rounded,
                  tone: alive ? MedallionTone.solid : MedallionTone.ghost,
                  color: alive ? colorStreak : null,
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alive
                            ? '$streak in a row'
                            : 'No streak yet',
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        // The unit is stated every time. The whole reason this
                        // ladder was wrong is that nobody could tell whether
                        // "7" meant days or gatherings.
                        alive
                            ? 'Consecutive gatherings attended'
                            : 'Attend a gathering to begin one',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (next != null) ...[
              const SizedBox(height: spaceStandard),
              ClipRRect(
                borderRadius: BorderRadius.circular(radiusSmall),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    // stretch, not the default centre — a childless ColoredBox
                    // under loose vertical constraints collapses to nothing.
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: (fraction * 1000).round(),
                        child: ColoredBox(color: context.accent),
                      ),
                      Expanded(
                        flex: 1000 - (fraction * 1000).round(),
                        // insetSurface, NOT hairline. In dark mode hairline is
                        // a saturated blue, so an EMPTY bar rendered as a solid
                        // band and a brand-new member's zero progress looked
                        // like a completed one. A track has to read as a
                        // groove, which means darker than the card it sits in.
                        child: ColoredBox(color: context.insetSurface),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: spaceSmall),
              Text(
                '${next.programmes - streak} more to ${next.label}',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ] else ...[
              const SizedBox(height: spaceMedium),
              Text(
                'Every tier earned. Personal best: $longest in a row.',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ],

            // The FULL ladder is deliberately not repeated here. The old card
            // rendered it only once a tier was already reached — so the one
            // member who most needed to see what was ahead saw nothing — but
            // the fix for that is on the Badges screen, which has always shown
            // every tier unconditionally and is one cockpit tile away. Four
            // large tiles on the dashboard pushed the cockpit below the fold
            // to repeat what the line above already says in eight words.
            if (alive && longest > streak) ...[
              const SizedBox(height: spaceMedium),
              Text(
                'Personal best: $longest in a row.',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

void memberTab(BuildContext context, int index) {
  switch (index) {
    case 0:
      context.go(Routes.member);
    case 1:
      context.go(Routes.honours);
    case 2:
      context.go('${Routes.member}/wall');
    case 3:
      context.go('${Routes.member}/more');
  }
}
