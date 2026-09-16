import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/ordinal.dart';
import '../../models/leaderboard_detail.dart';
import '../../models/leaderboard_standing.dart';
import '../../providers/leaderboard_provider.dart';
import '../../widgets/avatar.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';

/// Why this circle is where it is.
///
/// ── WHAT THIS ANSWERS ─────────────────────────────────────────────────────
/// The podium has always said WHO came first and never WHY. This sheet is the
/// why: programmes held, attendances recorded, members on the roster, and the
/// share of them keeping a streak — the four inputs the ranking is computed
/// from, shown as themselves.
///
/// ⚠️ THE COMPOSITE SCORE IS NOT HERE, AND ITS ABSENCE IS THE POINT. Rule 21
/// keeps points private; patch 125 keeps them unrepresentable (no column, no
/// RETURNS TABLE entry, no field on [LeaderboardDetail]). Showing the four
/// inputs is not a loophole — a reader learns what their circle DID, which is
/// the thing they can act on, rather than a number to optimise.
///
/// ── THESE ARE THE SEALED FIGURES ──────────────────────────────────────────
/// Written into the snapshot in the same INSERT that fixed the rank, so the
/// breakdown always explains the rank above it. A circle that has held three
/// more programmes since the reveal still shows the count it was ranked on.
/// The period line at the bottom is what makes that legible instead of looking
/// stale.
Future<void> showLeaderboardSummary(
  BuildContext context, {
  required LeaderboardStanding standing,
  required String board,
}) {
  return showModalBottomSheet<void>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => LeaderboardSummarySheet(standing: standing, board: board),
  );
}

/// Public so the preview golden renders this exact widget rather than a
/// hand-built approximation — the same reasoning `LeaderboardPodium` and
/// `LeaderboardHeaderCard` are public for.
class LeaderboardSummarySheet extends StatelessWidget {
  final LeaderboardStanding standing;

  /// 'circle' or 'pocket'. Never 'member' — see [standingDetailProvider].
  final String board;

  const LeaderboardSummarySheet({
    required this.standing,
    required this.board,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, spaceSmall, spaceScreen, spaceLarge),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SummaryHeader(standing: standing, board: board),
            const SizedBox(height: spaceLarge),
            LeaderboardSummaryBody(standing: standing, board: board),
          ],
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  final LeaderboardStanding standing;

  /// Which board this standing came from. Only 'members' names a PERSON, and
  /// only a person may wear the Nazim's insignia — a circle's id passed as a
  /// profile id would be a claim the compiler cannot check.
  final String board;

  const _SummaryHeader({required this.standing, required this.board});

  @override
  Widget build(BuildContext context) {
    final s = standing;
    return Row(
      children: [
        board == 'members'
            ? Avatar.person(
                url: s.avatarUrl,
                name: s.displayName,
                profileId: s.entityId,
                size: MedallionSize.medium)
            : Avatar.entity(
                url: s.avatarUrl,
                name: s.displayName,
                size: MedallionSize.medium),
        const SizedBox(width: spaceMedium),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headlineMedium
                    .copyWith(color: context.textPrimary),
              ),
              const SizedBox(height: spaceMicro),
              Text(
                // ⚠️ NEVER `rankPosition` UNGUARDED — null whenever `isRanked`
                // is false, by construction. A building circle is reachable
                // here through the list, not only the podium.
                s.isRanked
                    ? '${ordinal(s.rankPosition!)} this period'
                    : 'Building — not yet ranked',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The breakdown itself, in every state the fetch can be in.
///
/// ⚠️ PUBLIC, AND SHARED WITH THE REVEAL CEREMONY ON PURPOSE. The crowning
/// overlay shows the same figures this sheet does, and the one way those two
/// surfaces end up telling different stories about the same circle is by being
/// two widgets that happen to read the same provider. They are one widget.
class LeaderboardSummaryBody extends ConsumerWidget {
  final LeaderboardStanding standing;

  /// 'circle' or 'pocket'. Never 'member' — see [standingDetailProvider].
  final String board;

  const LeaderboardSummaryBody({
    required this.standing,
    required this.board,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(standingDetailProvider(
      board: board,
      entityId: standing.entityId,
    ));
    return async.when(
      // A fixed height, not a bare spinner: the sheet is already on screen at
      // the moment this resolves, and one that jumps from 80pt to 300pt as the
      // numbers land reads as a glitch.
      loading: () => const SizedBox(
        height: 168,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => SizedBox(
        height: 168,
        child: ErrorState.fromError(
          e,
          () => ref.invalidate(standingDetailProvider(
              board: board, entityId: standing.entityId)),
        ),
      ),
      data: (detail) => detail == null || detail.isEmpty
          ? const _NothingYet()
          : _Figures(detail: detail),
    );
  }
}

class _Figures extends StatelessWidget {
  final LeaderboardDetail detail;

  const _Figures({required this.detail});

  @override
  Widget build(BuildContext context) {
    final d = detail;
    final pct = (d.consistency.clamp(0, 1) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _StatRow(
          icon: Icons.event_available_rounded,
          label: 'Programmes held',
          value: '${d.programsHeld}',
        ),
        _StatRow(
          icon: Icons.how_to_reg_rounded,
          label: 'Attendances recorded',
          value: '${d.attendances}',
        ),
        _StatRow(
          icon: Icons.groups_rounded,
          label: 'Members on the roster',
          value: '${d.activeMembers}',
        ),
        _StatRow(
          icon: Icons.trending_up_rounded,
          label: 'Keeping a streak',
          value: '$pct%',
        ),
        // Omitted, not shown as 0.0, when there are no programmes — an
        // average of nothing is not a measurement. `isEmpty` already catches
        // the all-zero case upstream, so this only fires for the odd shape of
        // attendances with no programmes.
        if (d.programsHeld > 0)
          _StatRow(
            icon: Icons.insights_rounded,
            label: 'Average turnout',
            value: '${d.attendancePerProgram.toStringAsFixed(1)} '
                'per programme',
          ),
        const SizedBox(height: spaceMedium),
        Divider(color: context.hairline, height: 1),
        const SizedBox(height: spaceMedium),
        Text(
          // The period line is what stops the figures reading as stale. They
          // are the numbers this standing was SEALED on, not today's, and a
          // reader needs to be told which.
          'Sealed at period ${d.periodIndex} of ${d.seasonYear}. '
          'These are the figures this standing was ranked on.',
          style: AppTextStyles.labelSmall.copyWith(color: context.textMuted),
        ),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: spaceSmall),
      child: Row(
        children: [
          Icon(icon, size: 18, color: context.textMuted),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
          ),
          const SizedBox(width: spaceSmall),
          // `numberInline` carries tabular figures, so the values line up
          // down the right edge instead of drifting with their digits.
          Text(
            value,
            style: AppTextStyles.numberInline.copyWith(
              color: context.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// A circle with nothing to explain yet.
///
/// Two different situations land here and a reader cannot tell them apart, so
/// neither is spelled out: a circle that has genuinely held nothing, and a
/// snapshot sealed before patch 125 added the columns to record it. Both mean
/// the same thing to the person reading — there is no story here yet.
class _NothingYet extends StatelessWidget {
  const _NothingYet();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: Center(
        child: Text(
          'No breakdown recorded for this period yet.',
          textAlign: TextAlign.center,
          style:
              AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
        ),
      ),
    );
  }
}
