import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../providers/leaderboard_provider.dart';
import '../../core/ordinal.dart';
import '../../widgets/avatar.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/medal_badge.dart';

/// The breakdown behind one person on the member board.
///
/// ── ⚠️ WHY THIS EXISTS SEPARATELY FROM `LeaderboardSummarySheet` ──────────
/// That sheet explains a SEALED SNAPSHOT: it reads the figures a circle was
/// ranked on, frozen in the same INSERT that fixed the rank, so the breakdown
/// always explains the number above it. `leaderboard_standing_detail` raises
/// 22023 on `board = 'member'` deliberately, because the member board is LIVE
/// — there is no snapshot row to explain and the figures move as people attend
/// things.
///
/// So this reads current figures from `member_standing_detail()` (patch 146)
/// and says so on the sheet, rather than implying a seal it does not have.
///
/// ── WHAT IT WILL NOT SHOW ─────────────────────────────────────────────────
/// No points — rule 21 keeps `necki_points` private "always, including from
/// the person who earned them", and the RPC has no column for them. No prayer
/// data: `prayer_log` is private to its owner and the screen that writes it
/// says so.
Future<void> showMemberStanding(
  BuildContext context, {
  required String profileId,
  required int? rank,
}) =>
    showModalBottomSheet<void>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(radiusSheet)),
      ),
      builder: (_) => MemberStandingSheet(profileId: profileId, rank: rank),
    );

class MemberStandingSheet extends ConsumerWidget {
  final String profileId;

  /// Their place on the board that was tapped. Null when unranked.
  final int? rank;

  const MemberStandingSheet({
    required this.profileId,
    required this.rank,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(memberStandingDetailProvider(profileId));
    final medals =
        ref.watch(memberMedalCountsProvider(profileId)).valueOrNull ?? const [];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, spaceLarge, spaceScreen, spaceLarge),
        child: async.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: spaceXL),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, __) => Padding(
            padding: const EdgeInsets.symmetric(vertical: spaceLarge),
            child: Text(
              'Could not load this standing.',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
          ),
          data: (d) {
            // A member deactivated between the board loading and this opening.
            if (d == null) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: spaceLarge),
                child: Text(
                  'This member is no longer active.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textSecondary),
                ),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Avatar.person(
                        url: d.avatarUrl,
                        name: d.displayName,
                        profileId: profileId,
                        size: MedallionSize.medium),
                    const SizedBox(width: spaceMedium),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            d.displayName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.headlineMedium
                                .copyWith(color: context.textPrimary),
                          ),
                          const SizedBox(height: spaceMicro),
                          Text(
                            rank == null
                                ? 'On the board'
                                : '${ordinal(rank!)} right now',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: spaceLarge),
                _Figure(
                  label: 'Current streak',
                  value: '${d.streak}',
                  // ⚠️ THE UNIT IS STATED. A bare "7" on this screen was read
                  // as days for months when it has always meant gatherings.
                  unit: d.streak == 1 ? 'gathering in a row' : 'in a row',
                ),
                _Figure(
                  label: 'Best run',
                  value: '${d.longestStreak}',
                  unit: 'in a row',
                ),
                _Figure(
                  label: 'Programmes attended',
                  value: '${d.programsAttended}',
                  unit: 'all time',
                ),

                if (medals.isNotEmpty) ...[
                  const SizedBox(height: spaceLarge),
                  Text(
                    'Medals',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                  const SizedBox(height: spaceSmall),
                  MedalRow(counts: medals, size: 48, showLabels: true),
                ],

                const SizedBox(height: spaceLarge),
                // ⚠️ SAYS IT IS LIVE, unlike the circle sheet which says its
                // figures are sealed. Both statements are true of their own
                // board and neither would be true of the other.
                Text(
                  'These figures are current, not sealed — a member’s streak '
                  'moves the moment attendance is marked.',
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textMuted),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One labelled figure with its unit spelled out.
class _Figure extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _Figure({
    required this.label,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: spaceSmall),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.headlineMedium
                .copyWith(color: context.textPrimary),
          ),
          const SizedBox(width: spaceSmall),
          Flexible(
            child: Text(
              unit,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTextStyles.labelSmall.copyWith(color: context.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
