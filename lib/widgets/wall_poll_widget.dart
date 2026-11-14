import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../providers/wall_provider.dart';

/// Embedded micro-poll widget for wall posts with locked voting.
class WallPollWidget extends ConsumerWidget {
  final String postId;

  const WallPollWidget({required this.postId, super.key});

  Future<void> _vote(
    BuildContext context,
    WidgetRef ref,
    WallPoll poll,
    WallPollOption option,
  ) async {
    if (poll.hasVoted) return;
    AppFeedback.tap();
    try {
      await ref.read(wallActionsProvider.notifier).votePoll(
            pollId: poll.id,
            optionId: option.id,
            postId: postId,
          );
    } catch (e) {
      if (context.mounted) {
        AppFeedback.showError(context, message: 'Could not record your vote.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(wallPollProvider(postId));

    return async.maybeWhen(
      data: (poll) {
        if (poll == null) return const SizedBox.shrink();

        final hasVoted = poll.hasVoted;
        final totalVotes = poll.totalVotes;

        return Container(
          margin: const EdgeInsets.fromLTRB(
              spaceStandard, 0, spaceStandard, spaceMedium),
          padding: const EdgeInsets.all(spaceMedium),
          decoration: BoxDecoration(
            color: context.insetSurface,
            borderRadius: BorderRadius.circular(radiusCard),
            border: Border.all(color: context.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.poll_outlined, size: 16, color: context.accent),
                  const SizedBox(width: 6),
                  Text(
                    'POLL',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: context.accent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const Spacer(),
                  if (totalVotes > 0) ...[
                    Text(
                      '$totalVotes vote${totalVotes > 1 ? 's' : ''}',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: context.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (hasVoted)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: context.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Vote locked',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: context.accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: spaceSmall),
              Text(
                poll.question,
                style: AppTextStyles.headlineMedium.copyWith(
                  color: context.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: spaceMedium),
              for (final option in poll.options) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: spaceSmall),
                  child: _PollOptionTile(
                    option: option,
                    totalVotes: totalVotes,
                    hasVoted: hasVoted,
                    isMyVote: poll.myVoteOptionId == option.id,
                    onTap: hasVoted
                        ? null
                        : () => _vote(context, ref, poll, option),
                  ),
                ),
              ],
              const SizedBox(height: 2),
              Text(
                ' vote cast',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _PollOptionTile extends StatelessWidget {
  final WallPollOption option;
  final int totalVotes;
  final bool hasVoted;
  final bool isMyVote;
  final VoidCallback? onTap;

  const _PollOptionTile({
    required this.option,
    required this.totalVotes,
    required this.hasVoted,
    required this.isMyVote,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final percentage = totalVotes > 0 ? (option.votes / totalVotes) : 0.0;
    final pctString = (percentage * 100).toStringAsFixed(0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusCard),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radiusCard),
            border: Border.all(
              color: isMyVote
                  ? context.accent
                  : context.hairline,
              width: isMyVote ? 1.5 : 1.0,
            ),
            color: context.cardSurface,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              if (hasVoted && percentage > 0)
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: percentage,
                    child: Container(
                      color: isMyVote
                          ? context.accent.withValues(alpha: 0.20)
                          : context.textPrimary.withValues(alpha: 0.07),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: spaceMedium, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      hasVoted
                          ? (isMyVote
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded)
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: isMyVote ? context.accent : context.textSecondary,
                    ),
                    const SizedBox(width: spaceSmall),
                    Expanded(
                      child: Text(
                        option.text,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: context.textPrimary,
                          fontWeight: isMyVote ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (hasVoted) ...[
                      const SizedBox(width: spaceSmall),
                      Text(
                        '$pctString%',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: isMyVote
                              ? context.accent
                              : context.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
