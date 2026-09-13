import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/supabase_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/circle_ic_provider.dart';
import '../../providers/circles_provider.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/daily_hadith_card.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import 'seat_question_screen.dart';

/// Home for someone who has registered but is not in a circle yet.
///
/// ── WHAT WAS WRONG WITH IT ────────────────────────────────────────────────
/// It shipped a sentence naming an internal document — "They arrive with the
/// utilities screen in BUILD_14" — for features that had shipped, and then
/// DESCRIBED prayer times and Qibla in a paragraph instead of showing them. It
/// hand-rolled its own gradient card rather than using [DashboardHeader], so
/// the one screen a brand-new member sees first was the one screen that did
/// not look like the app. And its status was a single hourglass line that said
/// "your In-Charge will approve your request" even after the request had been
/// REJECTED.
///
/// ── WHY IT IS THE SAME FOUR BANDS AS EVERY OTHER DASHBOARD ────────────────
/// header → progress → cockpit → activity. Waiting is a state, not a lesser
/// tier of membership, and giving it a different shape is what made it read as
/// a locked door. The only thing that differs from a placed member's dashboard
/// is what the progress band measures: their place in the queue rather than
/// their streak.
///
/// Everything on it works with no membership and no signal (rule 14).
class WaitingDashboard extends ConsumerWidget {
  const WaitingDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return const Scaffold(body: ShimmerList());

    // ⚠️ THE OTHER WAY TO HAVE NO PLACE, AND IT IS NOT A QUEUE.
    //
    // A Nazim who has handed his halqa over arrives here for the same reason
    // everyone else does — no circle, no pocket — and every word below is
    // wrong for him. He is not waiting for an In-Charge to approve anything,
    // there is nothing for him to refresh, and the one thing he needs is a
    // question only he can answer. See [SeatQuestionScreen] and HALQA.md.
    if (profile.isUnassignedNazim) return const SeatQuestionScreen();

    final request = ref.watch(myJoinRequestProvider).valueOrNull;
    final status = request?.status;
    final circle =
        ref.watch(circleByIdProvider(request?.circleId)).valueOrNull;

    return Scaffold(
      backgroundColor: context.pageSurface,
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(myJoinRequestProvider);
          ref.invalidate(currentProfileProvider);
          await ref.read(myJoinRequestProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: spaceXL),
          children: [
            // ── 1. Header ────────────────────────────────────────────────
            // The same header, with the same prayer strip, that they will keep
            // once they are placed. Nothing about it announces that they are
            // in a lesser state.
            DashboardHeader(
              name: profile.fullName,
              subtitle: switch (status) {
                'pending' => 'Your request is with ${circle?.name ?? 'the circle'}',
                'rejected' => 'Choose another circle when you are ready',
                // Reaching this screen with an APPROVED request means the
                // profile has not caught up yet — `dashboardFor` sends a placed
                // member to their dashboard. Before 99w it meant they were
                // locked out permanently; now it is a stale read, so say so and
                // let them pull to refresh rather than claim they never asked.
                'approved' => 'You are in — pull down to refresh',
                _ => 'Pick a circle to get started',
              },
              showAvatar: true,
              avatarUrl: profile.avatarUrl,
              onAvatarTap: () {
                AppFeedback.tap();
                context.push(Routes.profile);
              },
            ),


            // ── The day, before the work ─────────────────────────────────
            //
            // It floats up into the header rather than sitting in the gap
            // below it, and it is the first thing on every dashboard that is
            // not about the app. Owner's call, and the right one: the header
            // says who you are, this says what today is, and only then does
            // the screen start asking anything of you.
            const DailyHadithCard(),
            // ── 2. Progress ──────────────────────────────────────────────
            _JoinProgress(status: status, circleName: circle?.name),

            // ── 3. Cockpit ───────────────────────────────────────────────
            // Everything here works offline and needs no circle, which is the
            // honest answer to "what can I do while I wait" — considerably
            // more than the old screen's paragraph admitted.
            const SectionHeader(title: 'Yours already'),
            CockpitGrid(
              crossAxisCount: 2,
              cards: [
                CockpitCardData(
                  label: 'Prayer & Qibla',
                  subtitle: 'Times, countdown, direction',
                  icon: Icons.mosque_rounded,
                  onTap: () => context.push(Routes.utilities),
                ),
                CockpitCardData(
                  label: 'Islamic date',
                  subtitle: 'Today in the Hijri calendar',
                  icon: Icons.calendar_month_rounded,
                  onTap: () => context.push('${Routes.utilities}/date'),
                ),
                // 103. The strongest answer this screen has to "what can I do
                // while I wait" — not a utility, something to actually read.
                // A book needs no circle and no approval.
                CockpitCardData(
                  label: 'Library',
                  subtitle: 'Read while you wait',
                  icon: Icons.menu_book_rounded,
                  statusBadge: 'Open',
                  statusColor: context.accent,
                  onTap: () => context.push(Routes.books),
                ),
                CockpitCardData(
                  label: 'My profile',
                  subtitle: 'Photo, name and phone',
                  icon: Icons.person_rounded,
                  onTap: () => context.push(Routes.profile),
                ),
                CockpitCardData(
                  label: status == 'pending' ? 'Your circle' : 'Find a circle',
                  subtitle: switch (status) {
                    'pending' => circle?.name ?? 'Request sent',
                    'rejected' => 'Send a new request',
                    _ => 'Browse and ask to join',
                  },
                  icon: Icons.groups_rounded,
                  // A pending request needs nothing from them, so the tile
                  // states where it stands rather than offering a second
                  // request that the unique constraint would refuse anyway.
                  onTap: status == 'pending'
                      ? null
                      : () => context.go('${Routes.onboarding}/circle'),
                ),
              ],
            ),


            const SizedBox(height: spaceLarge),
            Center(
              child: TextButton.icon(
                onPressed: () => supabase.auth.signOut(),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign out'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where they are in the queue, as a queue rather than as a verdict.
///
/// Three steps with a known end is what turns waiting into waiting. The old
/// screen gave one hourglass and a sentence, so there was nothing to tell a
/// member whether anything had happened, whether they had missed a step, or
/// how much of it was left.
class _JoinProgress extends StatelessWidget {
  /// `pending`, `rejected`, or null when no request has been sent.
  final String? status;
  final String? circleName;

  const _JoinProgress({required this.status, this.circleName});

  @override
  Widget build(BuildContext context) {
    final rejected = status == 'rejected';
    final approved = status == 'approved';
    final sent = status == 'pending' || approved;

    // Step 3 is never "done" here — reaching it routes to the member
    // dashboard, so this screen only ever renders the first two.
    final steps = <({String label, String detail, bool done})>[
      (
        label: 'Account created',
        detail: 'You are signed in and everything personal already works.',
        done: true,
      ),
      (
        label: rejected
            ? 'Request not approved'
            : approved
                ? 'Request approved'
                : 'Request sent',
        detail: approved
            ? 'Your In-Charge let you in. Pull down to refresh and your '
                'dashboard will open.'
            : rejected
            ? 'Speak to the In-Charge if you think that was a mistake, or ask '
                'a different circle.'
            : sent
                ? 'It is with ${circleName ?? 'the circle In-Charge'}. There is '
                    'nothing more you need to do.'
                : 'Pick a circle and ask to join — it takes one tap.',
        done: sent,
      ),
      (
        label: 'In your circle',
        detail: 'Programmes, attendance and your streak begin here.',
        done: false,
      ),
    ];

    final reached = steps.where((s) => s.done).length;

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceStandard, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
          boxShadow: context.isDark ? null : context.shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rejected ? 'Ask another circle' : 'Joining a circle',
              style: AppTextStyles.headlineMedium
                  .copyWith(color: context.textPrimary),
            ),
            const SizedBox(height: spaceSmall),

            // The bar restarts nothing and hides nothing: two of three, always
            // legible as a fraction.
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
                      flex: reached,
                      child: ColoredBox(
                          color: rejected ? colorWarning : context.accent),
                    ),
                    Expanded(
                      flex: steps.length - reached,
                      // insetSurface, NOT hairline — in dark mode hairline is a
                      // saturated blue, so an empty track reads as a full bar.
                      child: ColoredBox(color: context.insetSurface),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: spaceStandard),

            for (final (i, s) in steps.indexed) ...[
              if (i > 0) const SizedBox(height: spaceStandard),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconMedallion(
                    icon: s.done
                        ? Icons.check_rounded
                        : (i == 1 && rejected
                            ? Icons.info_outline_rounded
                            : Icons.circle_outlined),
                    size: MedallionSize.small,
                    tone: s.done ? MedallionTone.solid : MedallionTone.ghost,
                    color: s.done
                        ? context.accent
                        : (i == 1 && rejected ? colorWarning : null),
                  ),
                  const SizedBox(width: spaceMedium),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.label,
                          style: AppTextStyles.labelLarge.copyWith(
                            color: s.done
                                ? context.textPrimary
                                : context.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.detail,
                          style: AppTextStyles.labelSmall
                              .copyWith(color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
