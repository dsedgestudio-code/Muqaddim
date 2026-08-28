import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/achievement.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/member_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/milestone_badge.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/streak_badge.dart';
import '../shared/role_shell.dart';
import 'member_dashboard.dart';

/// Badges earned, badges still to come, and where this member sits in their
/// circle.
///
/// ⚠️ THE LEADERBOARD SHOWS RANK, NAME AND STREAK. Necki points are not
/// omitted here by convention — they are unobtainable. `circle_leaderboard()`
/// has no points column in its return type, so no amount of editing this file
/// can leak them (CLAUDE.md rule 21).
class MemberHonoursScreen extends ConsumerWidget {
  const MemberHonoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final catalogueAsync = ref.watch(achievementsProvider);
    final earned = ref.watch(myAchievementsProvider).valueOrNull ?? const [];
    final board = ref.watch(circleLeaderboardProvider).valueOrNull ?? const [];
    final streak =
        ref.watch(gamificationNotifierProvider).valueOrNull?.streak ?? 0;

    final earnedIds = {for (final e in earned) e.achievement.id};

    return RoleShell(
      profile: profile,
      currentIndex: 1,
      onTabSelected: (i) => memberTab(context, i),
      appBar: const AppHeader(title: 'Badges'),
      body: catalogueAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(achievementsProvider)),
        data: (catalogue) {
          if (catalogue.isEmpty) {
            // The catalogue is seeded by 99d. Empty means that patch has not
            // been run — worth saying plainly rather than showing a blank tab.
            return const EmptyState(
              illustration: EmptyStateArt.tasks,
              title: 'No badges configured',
              subtitle: 'The achievement list has not been set up yet.',
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              SectionHeader(title: 'Earned  ·  ${earned.length}'),
              if (earned.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text(
                    'Badges arrive on their own when you attend — nobody '
                    'awards them.',
                    style: AppTextStyles.bodyMedium,
                  ),
                )
              else
                for (final e in earned)
                  _AchievementRow(
                    achievement: e.achievement,
                    earnedAt: e.earnedAt,
                  ),

              // Locked tiers are shown, not hidden. A progression you cannot
              // see is a progression you cannot aim at.
              SectionHeader(
                title: 'Still to earn  ·  '
                    '${catalogue.length - earnedIds.length}',
              ),
              for (final a in catalogue.where((a) => !earnedIds.contains(a.id)))
                _AchievementRow(achievement: a, earnedAt: null),

              const SectionHeader(title: 'Streak milestones'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                child: Row(
                  children: [
                    for (final m in Milestone.values) ...[
                      MilestoneBadge(milestone: m, locked: streak < m.programmes),
                      const SizedBox(width: spaceMedium),
                    ],
                  ],
                ),
              ),

              // ── Leaderboard ──────────────────────────────────────────
              const SectionHeader(title: 'Your circle'),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                child: Text(
                  'Ranked by streak. Nothing else about anyone is shown here.',
                  style: AppTextStyles.labelSmall,
                ),
              ),
              const SizedBox(height: spaceSmall),
              if (board.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text('Nobody has a streak yet.',
                      style: AppTextStyles.bodyMedium),
                )
              else
                for (final row in board)
                  _LeaderboardRow(
                    position: row.position,
                    name: row.fullName,
                    streak: row.streak,
                    isMe: row.isMe,
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _AchievementRow extends StatelessWidget {
  final Achievement achievement;

  /// Null means not earned yet — the row renders greyed out.
  final DateTime? earnedAt;

  const _AchievementRow({required this.achievement, this.earnedAt});

  @override
  Widget build(BuildContext context) {
    final locked = earnedAt == null;
    final tint = locked
        ? colorTextSecondary
        : (achievement.isMajor ? colorRed : colorPrimary);

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: locked ? colorSurface : colorSkyLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              locked
                  ? Icons.lock_outline_rounded
                  : (achievement.isMajor
                      ? Icons.workspace_premium_rounded
                      : Icons.emoji_events_rounded),
              size: 22,
              color: tint,
            ),
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achievement.name,
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: locked
                        ? colorTextSecondary
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  achievement.description ?? '',
                  style: AppTextStyles.labelSmall,
                ),
              ],
            ),
          ),
          if (earnedAt != null)
            Text(
              '${earnedAt!.day}/${earnedAt!.month}/${earnedAt!.year}',
              style: AppTextStyles.labelSmall,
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
      // The member's own row is tinted so they can find themselves without
      // reading every name.
      color: isMe ? colorSkyLight : null,
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMedium),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text('$position',
                style: AppTextStyles.numberMedium.copyWith(
                  color: isMe ? colorNavy : colorTextSecondary,
                )),
          ),
          Expanded(
            child: Text(
              isMe ? '$name  (you)' : name,
              style: AppTextStyles.bodyLarge.copyWith(
                color: isMe
                    ? colorNavy
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          StreakBadge(streak: streak),
        ],
      ),
    );
  }
}
