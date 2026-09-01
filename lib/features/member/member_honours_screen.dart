import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/achievement.dart';
import '../../models/profile.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/member_provider.dart';
import '../../providers/prayer_log_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/avatar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/streak_badge.dart';
import '../shared/role_shell.dart';
import 'member_dashboard.dart';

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
class MemberHonoursScreen extends ConsumerWidget {
  const MemberHonoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final catalogueAsync = ref.watch(achievementsProvider);
    final earned = ref.watch(myAchievementsProvider).valueOrNull ?? const [];
    final board = ref.watch(circleLeaderboardProvider).valueOrNull ?? const [];
    final titles = ref.watch(myTitlesProvider).valueOrNull ?? const [];

    final header = AppHeader(
      title: 'Honours',
      subtitle: earned.isEmpty
          ? 'What you are given, earn, and become'
          : '${earned.length} earned',
    );

    // ⚠️ THE SHELL IS ONLY FOR THE ROLE THAT HAS AN HONOURS TAB — S9.2.
    //
    // This screen moved to a shared `/honours` so that In-Charges, Finance and
    // the librarian can reach their own record. They have no Honours tab, so
    // wrapping them in `RoleShell(currentIndex: 1)` would light up whichever
    // tab happens to sit at index 1 of THEIR nav — Members for a Circle
    // In-Charge, Collection for Finance — while they sit on a screen that is
    // not that tab. They arrive here by pushing, so a back button is the
    // correct chrome and the plain Scaffold gives them one.
    Widget shell(Widget body) => profile.isMember
        ? RoleShell(
            profile: profile,
            currentIndex: 1,
            onTabSelected: (i) => memberTab(context, i),
            appBar: header,
            body: body,
          )
        : Scaffold(
            backgroundColor: context.pageSurface,
            appBar: header,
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
                // ── 1. The circle ────────────────────────────────────────
                //
                // ⚠️ MOVED TO THE TOP AND GIVEN COLOUR — BUILD_18 item 15,
                // the owner's call. It used to be the LAST thing on the
                // screen, in grey, below three tiers of badges: the one
                // section that is about other people, buried under everything
                // that is about you. A leaderboard nobody scrolls to is not a
                // leaderboard.
                //
                // ⚠️ GATHERINGS ONLY. Prayer is never ranked — the moment it
                // is competitive, lying to the app starts having a payoff, and
                // Necki points are private even from the person who earned
                // them (rule 21). Moving this section up does not widen what
                // it shows by one field.
                const SectionHeader(title: 'Your circle'),
                if (board.isEmpty)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: Text('Nobody has a streak yet.',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary)),
                  )
                else ...[
                  _Podium(rows: board.take(3).toList()),
                  for (final row in board.skip(3))
                    _LeaderboardRow(
                      position: row.position,
                      name: row.fullName,
                      streak: row.streak,
                      isMe: row.isMe,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        spaceScreen, spaceSmall, spaceScreen, 0),
                    child: Text(
                      'Ranked by gatherings attended in a row. Nothing else '
                      'about anyone is shown here.',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary),
                    ),
                  ),
                ],

                // ── 2. Standing ──────────────────────────────────────────
                // The loudest thing about YOU, and the only tier that says
                // something about the person rather than their activity.
                if (standing.isNotEmpty) ...[
                  const SectionHeader(title: 'Standing'),
                  _StandingPlaque(entries: standing),
                ],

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
  static List<({String label, String detail, IconData icon})> _standingOf(
      Profile p, List<String> titles) {
    return [
      if (p.isNazim)
        (
          label: 'Nazim',
          detail: 'You hold the organisation.',
          icon: Icons.shield_rounded,
        ),
      if (p.isCircleIncharge)
        (
          label: 'Circle In-Charge',
          detail: 'A circle is yours to run.',
          icon: Icons.groups_rounded,
        ),
      if (p.isBazmIncharge)
        (
          label: 'Bazm In-Charge',
          detail: 'Every pocket answers to you.',
          icon: Icons.account_tree_rounded,
        ),
      if (p.isPocketIncharge)
        (
          label: 'Pocket In-Charge',
          detail: 'A pocket is yours to run.',
          icon: Icons.workspace_premium_rounded,
        ),
      if (p.isFinanceRoofka)
        (
          label: 'Finance',
          detail: 'The organisation\'s money passes through you.',
          icon: Icons.account_balance_wallet_rounded,
        ),
      if (p.isLibraryRoofka)
        (
          label: 'Library',
          detail: 'The books are in your keeping.',
          icon: Icons.menu_book_rounded,
        ),
      // Roufka on its own, only when no responsibility is held — otherwise the
      // responsibility already says it and this would be a duplicate line.
      if (p.isRoofka && !p.isAnyIncharge && p.department == 'general')
        (
          label: 'Roufka',
          detail: 'Promoted by the Nazim.',
          icon: Icons.military_tech_rounded,
        ),
      for (final t in titles)
        (
          label: t,
          detail: 'Ceremonial title.',
          icon: Icons.auto_awesome_rounded,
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
  final List<({String label, String detail, IconData icon})> entries;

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
          boxShadow: shadowFloat,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, e) in entries.indexed) ...[
              if (i > 0) const SizedBox(height: spaceStandard),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(e.icon, size: 22, color: colorAccentLight),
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
                              .copyWith(color: colorWhite),
                        ),
                        Text(
                          e.detail,
                          style: AppTextStyles.labelSmall
                              .copyWith(color: colorAccentLight),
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

class _LeaderboardRow extends StatelessWidget {
  final int position;
  final String name;
  final int streak;
  final bool isMe;

  const _LeaderboardRow({
    required this.position,
    required this.name,
    required this.streak,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      // Was colorSkyLight — a near-white band across a dark screen. The
      // member's own row is tinted from the accent so they can find themselves
      // without reading every name, in either theme.
      color: isMe ? context.accent.withValues(alpha: 0.12) : null,
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMedium),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text('$position',
                style: AppTextStyles.numberMedium.copyWith(
                  color: isMe ? context.accent : context.textSecondary,
                )),
          ),
          Expanded(
            child: Text(
              isMe ? '$name  (you)' : name,
              style: AppTextStyles.bodyLarge.copyWith(
                color: isMe ? context.textPrimary : context.textSecondary,
              ),
            ),
          ),
          StreakBadge(streak: streak),
        ],
      ),
    );
  }
}

/// The top three, in colour — BUILD_18 item 15.
///
/// ⚠️ THE APP'S BLUE, NOT GOLD-SILVER-BRONZE. Metallics are the reflex here and
/// they are wrong twice over: they belong to a sporting register this app does
/// not use, and two of the three are low-contrast against both surfaces. The
/// ranking is carried by SIZE and POSITION — first is centre and tallest — with
/// the palette's own three tints for reinforcement, which is the encoding the
/// rest of the app already reads.
///
/// Second, first, third, left to right. A podium read 1-2-3 in a row is a list
/// with a decoration on it; the arrangement is what makes it a podium.
class _Podium extends StatelessWidget {
  final List<LeaderboardEntry> rows;

  const _Podium({required this.rows});

  @override
  Widget build(BuildContext context) {
    // Fewer than three people is a real state in a new circle, and a podium
    // with two empty plinths would look broken rather than early.
    final byPosition = {for (final r in rows) r.position: r};
    final order = [2, 1, 3].where(byPosition.containsKey).toList();

    return Container(
      margin: const EdgeInsets.fromLTRB(
          spaceScreen, spaceSmall, spaceScreen, spaceMedium),
      padding: const EdgeInsets.symmetric(
          horizontal: spaceMedium, vertical: spaceLarge),
      decoration: BoxDecoration(
        gradient: context.headerGradient,
        borderRadius: BorderRadius.circular(radiusCard),
        boxShadow: shadowCard,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final p in order)
            Flexible(child: _Plinth(entry: byPosition[p]!)),
        ],
      ),
    );
  }
}

class _Plinth extends StatelessWidget {
  final LeaderboardEntry entry;

  const _Plinth({required this.entry});

  @override
  Widget build(BuildContext context) {
    final first = entry.position == 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Avatar(
          // The leaderboard RPC returns rank and streak only (rule 21 keeps it
          // that narrow), so there is no photo to pass — the initials are what
          // this widget falls back to and all that is available.
          url: null,
          name: entry.fullName,
          size: first ? MedallionSize.large : MedallionSize.small,
        ),
        const SizedBox(height: spaceSmall),
        Text(
          '${entry.position}',
          // ⚠️ EXPLICIT LIGHT COLOURS ON THIS BAND. The text styles carry no
          // colour of their own, so they would inherit the page's onSurface —
          // which on the gradient is the same navy the gradient starts at.
          style: AppTextStyles.numberMedium.copyWith(
              color: first ? colorGold : colorAccentLight),
        ),
        Text(
          // First name only. Three full names across a 320dp phone truncate to
          // initials, and a podium you cannot read the names off is a pattern,
          // not a leaderboard.
          entry.isMe ? 'You' : entry.fullName.split(' ').first,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelLarge.copyWith(color: colorWhite),
        ),
        const SizedBox(height: spaceMicro),
        // ⚠️ SCALED DOWN, NOT LEFT TO OVERFLOW. `StreakBadge` is an icon and a
        // number in a Row and it fits everywhere else in the app — but a third
        // of a 320dp screen at 1.6 text scale is about 93dp, and it runs over
        // by four. Covered by `layout_overflow_test`.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: StreakBadge(streak: entry.streak),
        ),
      ],
    );
  }
}
