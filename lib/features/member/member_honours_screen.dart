import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../models/achievement.dart';
import '../../models/profile.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/member_provider.dart';
import '../../providers/prayer_log_provider.dart';
import '../../providers/year_in_review_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/member_streak_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/static_lottie.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// Everything this member has been given, earned, or been made.
///
/// ── WHY IT IS THREE THINGS AND NOT ONE LIST ───────────────────────────────
/// It was a flat list: every badge in one row style, earned and locked
/// together, with the leaderboard underneath. That is the failure, not the
/// styling. **A ceremonial title in the same row as a participation sticker
/// devalues the title and inflates the sticker**, and once both mean nothing
/// there is no reason to look at the screen again.
///
/// So three tiers, deliberately unalike:
///
///   STANDING    conferred, not collected. You do not earn being Nazim, you
///               hold it — so it is a plaque at the top, not a chip in a grid,
///               and it never shows progress toward anything.
///   EARNED      bought with effort. Grouped by track, each showing what was
///               earned AND the next rung with the gap to it.
///   BELONGING   given for arriving. Quiet, small, earned-only — you cannot
///               work toward being welcomed, so there is nothing to aim at.
///
/// ── WHAT IS HIDDEN, AND WHAT IS NOT ───────────────────────────────────────
/// Secret badges and unearned belonging never appear. Unearned EARNED badges
/// do — but only the next one per track. Hiding the ladder entirely would kill
/// the one mechanic that works: "three more to Ten Strong" is the engine, and
/// forty locked rows is noise a procrastinator scrolls past.
///
/// ── SECOND REDESIGN: THE OWNER'S OWN REWORKED MOCK ────────────────────────
/// Takes the mock's STRUCTURE — a solid navy app bar (not the gradient
/// `AppHeader` every other secondary screen wears), the Standing plaque, the
/// per-track earned-then-next cards, an ornamental close — and none of its
/// gold-and-cream colouring: every colour below is already in `theme.dart`.
/// See `_HonoursAppBar` for why it matches `LeaderboardAppBar` on the sibling
/// screen rather than inventing a second dialect.
///
/// The circle board is GONE from here — it lives at `/leaderboard` now (see
/// that screen's own doc comment on why item 15's fix moved a second time).
/// The mock still draws a circle block at the top even so; `_CircleNudge`
/// is this build's read of that block as a pointer rather than a rebuilt
/// board — see its own doc comment for why.
class MemberHonoursScreen extends ConsumerWidget {
  const MemberHonoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final catalogueAsync = ref.watch(achievementsProvider);
    final earned = ref.watch(myAchievementsProvider).valueOrNull ?? const [];
    final titles = ref.watch(myTitlesProvider).valueOrNull ?? const [];

    // ⚠️ NO ROLE HAS AN HONOURS TAB ANY MORE — S9.2 TAKEN FURTHER.
    //
    // This used to reserve `Scaffold(currentIndex: 1)` for a member alone,
    // because `AppBottomNav._memberTabs` index 1 used to BE Honours — every
    // other role reached this screen by pushing and got the plain `Scaffold`
    // a push deserves, and the comment here warned against guessing THEIR
    // index instead of leaving them on that branch.
    //
    // Index 1 on that nav is now Leaderboard (a concurrent change, see
    // `AppBottomNav._memberTabs`'s own comment), and this screen lives at its
    // own pushed route for a member exactly as it already did for everyone
    // else — the leaderboard app bar's hexagon, `SharedMoreTiles`, and
    // `MemberMoreScreen` all reach it that way. So the member branch that used
    // to exist here is gone rather than repointed at a new index: there is no
    // tab left, for any role, that this screen could correctly light.
    Widget shell(Widget body) => Scaffold(
          backgroundColor: context.pageSurface,
          // ⚠️ THE SHARED `AppHeader`, for the reason spelled out on
          // `LeaderboardAppBar`: this screen and that one were the app's
          // only two with their own chrome, and the fix is to use the same
          // widget everything else uses rather than to strip the overrides
          // and land on the bare theme, which is a pale band with no back
          // button and matches nothing.
          appBar: AppHeader(
            title: 'Honours',
            subtitle: '${earned.length} earned',
            actions: [
              IconButton(
                onPressed: () => context.push(Routes.leaderboard),
                icon: const Icon(Icons.hexagon_outlined),
                tooltip: 'Leaderboard',
              ),
            ],
          ),
          body: body,
        );

    return shell(catalogueAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(achievementsProvider)),
        data: (catalogue) {
          if (catalogue.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.tasks,
              title: 'No honours configured',
              subtitle: 'The catalogue has not been set up yet.',
            );
          }

          final earnedById = {for (final e in earned) e.achievement.id: e};
          final standing = _standingOf(profile, titles);

          return RefreshIndicator(
            onRefresh: () async {
              // Awards are server-side; this asks the database to re-check the
              // tracks it does not watch continuously (books) so a member who
              // just returned one does not wait for the next launch.
              await ref.read(honoursActionsProvider.notifier).refresh();
            },
            child: ListView(
              padding:
                  const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
              children: [
                // ── 1. The circle — a pointer, not a board ────────────────
                //
                // ⚠️ THE BOARD ITSELF LEFT THIS SCREEN — it lives at
                // `/leaderboard` now, with its own loading, error and empty
                // states already solved there. See `_CircleNudge`'s own doc
                // comment for why this is a link rather than a second copy
                // of that board's data.
                const _CircleNudge(),

                // ── ⚠️ THE ONLY WAY IN, FOR NOW ─────────────────────────
                // The ceremony is meant to arrive as a notification, and
                // `push_service.dart` has NO tap handler at all — no
                // `onMessageOpenedApp`, no `getInitialMessage`. So a push
                // opens the app and lands wherever it last was.
                //
                // Shipping the ceremony reachable only by a notification
                // that cannot open it would make it the next entry on the
                // list of things this app built at both ends and connected
                // at neither. This card is the connection until deep links
                // exist.
                const _YearInReviewCard(),

                // ── 2. Standing ──────────────────────────────────────────
                // The loudest thing about YOU, and the only tier that says
                // something about the person rather than their activity.
                if (standing.isNotEmpty) ...[
                  const SectionHeader(title: 'Standing'),
                  _StandingPlaque(entries: standing),
                ],

                // ── 2b. The streak, and the next rung ────────────────────
                //
                // ⚠️ HERE RATHER THAN ON THE MEMBER DASHBOARD, WHICH IS
                // WHERE IT USED TO LIVE AND NOT RENDER. That screen
                // deliberately collapsed its progress band into one card,
                // because two stacked cards of equal weight read as two
                // competing scores. This screen has the opposite problem to
                // solve: it lists every tier that can be earned and never
                // said how close the reader is to the next one. The card
                // answers exactly that, immediately above the tracks that
                // raise the question.
                Consumer(builder: (context, ref, _) {
                  final e = ref.watch(gamificationNotifierProvider).valueOrNull;
                  return MemberStreakCard(
                    streak: e?.streak ?? 0,
                    longest: e?.longestStreak ?? 0,
                  );
                }),

                // ── 3. Earned, by track ──────────────────────────────────
                for (final track in _Track.values)
                  _TrackSection(
                    track: track,
                    catalogue: catalogue
                        .where((a) => a.category == track.category)
                        .toList(),
                    earnedById: earnedById,
                  ),

                // ── 4. Belonging ─────────────────────────────────────────
                Builder(builder: (_) {
                  final mine = catalogue
                      .where((a) =>
                          a.isBelonging && earnedById.containsKey(a.id))
                      .toList();
                  if (mine.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(title: 'Belonging'),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: spaceScreen),
                        child: Wrap(
                          spacing: spaceSmall,
                          runSpacing: spaceSmall,
                          children: [
                            for (final a in mine) _BelongingChip(achievement: a),
                          ],
                        ),
                      ),
                    ],
                  );
                }),

                // ── 5. Closing ────────────────────────────────────────────
                const _ClosingOrnament(),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Rank and ceremonial titles — the things somebody was made, not earned.
  ///
  /// Read from the profile rather than from `member_achievements`, because
  /// standing is not awarded through the badge system at all: it comes from
  /// `assign_role()` and `member_title_assignments`, and a badge row would be a
  /// second copy of a fact that already lives somewhere authoritative.
  /// The one ceremonial title that is won rather than given. Seeded under
  /// this exact name in `ceremonial_titles` and conferred by
  /// `confer_circle_champion_title()` (patch 145).
  static const _championTitle = 'Circle Champion';

  /// ⚠️ `laurel` IS THE ONLY REASON THIS RECORD HAS A FOURTH FIELD. Every
  /// other standing is a role, and a role gets a glyph. Circle Champion is
  /// not a role — it is the one thing on this screen that was WON, and the
  /// laurel is what the leaderboard crowns the winning circle with. Drawing
  /// it here is what connects the two.
  static List<
      ({
        String label,
        String detail,
        IconData icon,
        String? laurel
      })> _standingOf(Profile p, List<String> titles) {
    return [
      if (p.isNazim)
        (
          label: 'Nazim',
          detail: 'You hold the organisation.',
          icon: Icons.shield_rounded,
          laurel: null,
        ),
      if (p.isCircleIncharge)
        (
          label: 'Circle In-Charge',
          detail: 'A circle is yours to run.',
          icon: Icons.groups_rounded,
          laurel: null,
        ),
      if (p.isBazmIncharge)
        (
          label: 'Bazm In-Charge',
          detail: 'Every pocket answers to you.',
          icon: Icons.account_tree_rounded,
          laurel: null,
        ),
      if (p.isPocketIncharge)
        (
          label: 'Pocket In-Charge',
          detail: 'A pocket is yours to run.',
          icon: Icons.workspace_premium_rounded,
          laurel: null,
        ),
      if (p.isFinanceRoofka)
        (
          label: 'Finance',
          detail: 'The organisation\'s money passes through you.',
          icon: Icons.account_balance_wallet_rounded,
          laurel: null,
        ),
      if (p.isLibraryRoofka)
        (
          label: 'Library',
          detail: 'The books are in your keeping.',
          icon: Icons.menu_book_rounded,
          laurel: null,
        ),
      // Rufqa on its own, only when no responsibility is held — otherwise the
      // responsibility already says it and this would be a duplicate line.
      if (p.isRoofka && !p.isAnyIncharge && p.department == 'general')
        (
          label: 'Rufqa',
          detail: 'Promoted by the Nazim.',
          icon: Icons.military_tech_rounded,
          laurel: null,
        ),
      for (final t in titles)
        (
          label: t,
          // ⚠️ MATCHED ON THE TITLE NAME, which is how it is seeded in
          // `ceremonial_titles` and how patch 145's conferral looks it up.
          // A renamed title would silently lose its laurel rather than
          // break — the plaque falls back to the sparkle and the line below.
          detail: t == _championTitle
              ? 'Your circle finished a year in first place.'
              : 'Ceremonial title.',
          icon: Icons.auto_awesome_rounded,
          laurel: t == _championTitle
              ? 'assets/lottie/laurels.json'
              : null,
        ),
    ];
  }
}

/// The tracks, in the order a member meets them.
enum _Track {
  prayer('prayer', 'Salah', 'Five a day', Icons.self_improvement_rounded),
  programme('programme', 'Gatherings', 'Week by week', Icons.event_rounded),
  library('library', 'Knowledge', 'What you have read', Icons.menu_book_rounded);

  final String category;
  final String label;
  final String blurb;
  final IconData icon;

  const _Track(this.category, this.label, this.blurb, this.icon);
}

/// One track: what was earned, then the single next rung.
///
/// ⚠️ ONE next rung, not the rest of the ladder. A procrastinator scrolls past
/// forty locked rows; they act on one. Showing the next step and hiding the
/// others is the difference between a goal and a wall.
class _TrackSection extends StatelessWidget {
  final _Track track;
  final List<Achievement> catalogue;
  final Map<String, EarnedAchievement> earnedById;

  const _TrackSection({
    required this.track,
    required this.catalogue,
    required this.earnedById,
  });

  @override
  Widget build(BuildContext context) {
    if (catalogue.isEmpty) return const SizedBox.shrink();

    final mine = catalogue.where((a) => earnedById.containsKey(a.id)).toList()
      ..sort((a, b) => a.points.compareTo(b.points));

    // The cheapest unearned one that is not a secret. Points order is the
    // ladder — the catalogue is seeded with rising points per tier.
    final rest = catalogue
        .where((a) => !earnedById.containsKey(a.id) && !a.isSecret)
        .toList()
      ..sort((a, b) => a.points.compareTo(b.points));
    final next = rest.isEmpty ? null : rest.first;

    if (mine.isEmpty && next == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: mine.isEmpty
              ? track.label
              : '${track.label}  ·  ${mine.length}',
        ),
        for (final a in mine)
          _EarnedRow(achievement: a, earnedAt: earnedById[a.id]!.earnedAt),
        if (next != null) _NextRow(achievement: next, track: track),
      ],
    );
  }
}

/// A badge this member holds.
class _EarnedRow extends StatelessWidget {
  final Achievement achievement;
  final DateTime earnedAt;

  const _EarnedRow({required this.achievement, required this.earnedAt});

  @override
  Widget build(BuildContext context) {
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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconMedallion(
              icon: achievement.isMajor
                  ? Icons.workspace_premium_rounded
                  : Icons.emoji_events_rounded,
              tone: achievement.isMajor
                  ? MedallionTone.solid
                  : MedallionTone.wash,
            ),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    achievement.name,
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.textPrimary),
                  ),
                  if (achievement.description != null) ...[
                    const SizedBox(height: 2),
                    // The description is the teaching in the knowledge phase,
                    // so it is never truncated to a single line.
                    Text(
                      achievement.description!,
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary, height: 1.5),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: spaceSmall),
            Text(
              '${earnedAt.day}/${earnedAt.month}/${earnedAt.year}',
              style:
                  AppTextStyles.labelSmall.copyWith(color: context.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one thing to aim at on this track.
///
/// Rendered as an invitation rather than a locked row: no padlock, no greyed
/// medallion. It is the next step, and it should read like one.
class _NextRow extends StatelessWidget {
  final Achievement achievement;
  final _Track track;

  const _NextRow({required this.achievement, required this.track});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: context.insetSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconMedallion(icon: track.icon, tone: MedallionTone.ghost),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Next  ·  ${achievement.name}',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.textSecondary),
                  ),
                  if (achievement.description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      achievement.description!,
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textMuted, height: 1.5),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Standing — held, not collected.
///
/// One plaque holding every rank and title, rather than a row each. Rank is a
/// single fact about a person; splitting it into cards would make it look like
/// a collection, which is the exact confusion this screen exists to remove.
class _StandingPlaque extends StatelessWidget {
  final List<
      ({
        String label,
        String detail,
        IconData icon,
        String? laurel
      })> entries;

  const _StandingPlaque({required this.entries});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceScreen, 0, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          // The gradient is used on exactly two things in this app: the
          // dashboard header, and this. Standing gets the same treatment as
          // the app's own identity because that is what it is.
          gradient: context.headerGradient,
          borderRadius: BorderRadius.circular(radiusCard),
          boxShadow: context.shadowFloat,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, e) in entries.indexed) ...[
              if (i > 0) const SizedBox(height: spaceStandard),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ⚠️ THE LAUREL REPLACES THE GLYPH, it does not sit beside
                  // it. Two marks for one standing reads as two standings.
                  if (e.laurel != null)
                    StaticLottie(
                      asset: e.laurel!,
                      size: 34,
                      fallbackIcon: Icons.emoji_events_rounded,
                      fallbackColor: context.accentSoft,
                    )
                  else
                    Icon(e.icon, size: 22, color: context.accentSoft),
                  const SizedBox(width: spaceMedium),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.label,
                          // On the navy gradient, so the colours are fixed
                          // rather than token-derived — this surface is the
                          // same in both themes.
                          style: AppTextStyles.headlineMedium
                              .copyWith(color: context.onHeader),
                        ),
                        Text(
                          e.detail,
                          style: AppTextStyles.labelSmall
                              .copyWith(color: context.accentSoft),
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

/// Given for arriving. Small, quiet, and never shown before it is held.
class _BelongingChip extends StatelessWidget {
  final Achievement achievement;

  const _BelongingChip({required this.achievement});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceMedium, vertical: spaceSmall),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusPill),
        border: Border.all(color: context.accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite_rounded, size: 14, color: context.accent),
          const SizedBox(width: spaceSmall),
          Text(
            achievement.name,
            style:
                AppTextStyles.labelSmall.copyWith(color: context.textPrimary),
          ),
        ],
      ),
    );
  }
}
/// A one-line pointer to the circle board — not the board itself.
///
/// ── WHY NOT THE MOCK'S OWN EMPTY-STATE COPY ───────────────────────────────
/// The owner's mock still draws a circle block at the top of the Honours
/// screen even though the board it used to show has moved to `/leaderboard`
/// — flagged in the build report as an assumption, not read here as a
/// certainty. Reproducing its exact live copy ("Nobody has a streak yet…")
/// would mean fetching and re-ranking the same circle standings
/// `LeaderboardHeaderCard` already fetches and renders, on the screen that
/// exists specifically so this one does not have to — the identical
/// duplication BUILD_18 item 15 already spent an item fixing once (a
/// leaderboard nobody scrolls to is not a leaderboard), just relocated to a
/// second screen instead of removed. A static link costs nothing to keep in
/// sync, never disagrees with the real board about who is winning, and sends
/// a reader to the one place that answers the question live.
class _CircleNudge extends StatelessWidget {
  const _CircleNudge();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(radiusSmall),
        onTap: () => context.push(Routes.leaderboard),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: spaceMicro),
          child: Row(
            children: [
              Icon(Icons.leaderboard_rounded,
                  size: 16, color: context.textMuted),
              const SizedBox(width: spaceSmall),
              Expanded(
                child: Text(
                  'Circle streaks and rankings now live on the Leaderboard.',
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary),
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 16, color: context.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ornamental close beneath the last section — the same
/// divider-diamond-divider-then-a-line vocabulary
/// `LeaderboardClosingOrnament` draws on the sibling screen (see that
/// class's own doc comment for the reasoning). Rebuilt locally rather than
/// imported because its closing line is fixed text there and this screen's
/// line is the app's own for Honours specifically — the two screens read as
/// one family without sharing a call site that would force one to change
/// the other's words.
class _ClosingOrnament extends StatelessWidget {
  const _ClosingOrnament();

  @override
  Widget build(BuildContext context) {
    final line = context.hairline;
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceXL, spaceLarge, spaceXL, spaceSmall),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Divider(color: line, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceSmall),
                child: Transform.rotate(
                  angle: 0.785398, // 45°, a diamond rather than a square.
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      border:
                          Border.all(color: context.textMuted, width: 1.2),
                    ),
                  ),
                ),
              ),
              Expanded(child: Divider(color: line, height: 1)),
            ],
          ),
          const SizedBox(height: spaceMedium),
          Text(
            'Every step you take brings khayr to your circle.',
            textAlign: TextAlign.center,
            style: AppTextStyles.labelSmall.copyWith(color: context.textMuted),
          ),
        ],
      ),
    );
  }
}

/// An invitation to the year-end ceremony, shown only when there is a year
/// worth looking back on.
///
/// ⚠️ ABSENT RATHER THAN DISABLED when the previous year holds nothing —
/// somebody who joined in December would otherwise be invited to a story
/// about themselves that has nothing in it.
class _YearInReviewCard extends ConsumerWidget {
  const _YearInReviewCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = DateTime.now().year - 1;
    final r = ref.watch(myYearInReviewProvider(year)).valueOrNull;
    if (r == null || r.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceMedium, spaceScreen, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(radiusCard),
        onTap: () => context.push('${Routes.yearInReview}?year=$year'),
        child: Container(
          padding: const EdgeInsets.all(spaceLarge),
          decoration: BoxDecoration(
            gradient: context.headerGradient,
            borderRadius: BorderRadius.circular(radiusCard),
            boxShadow: context.shadowFloat,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Your $year',
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.onHeader)),
                    const SizedBox(height: spaceMicro),
                    Text(
                      'A year of it. Take a look back.',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.onHeaderSoft),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: context.onHeaderSoft),
            ],
          ),
        ),
      ),
    );
  }
}
