import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../providers/circle_ic_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/transfers_provider.dart';
import '../shared/incoming_transfers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';

/// Approve or reject people asking to join this circle.
///
/// Only the Circle In-Charge sees this, and only for their own circle —
/// `cjr_select_circle_ic` restricts rows to `circle_id = my_circle_id()`. The
/// Nazim has no policy on this table at all (CLAUDE.md rule 16), and pockets
/// have no join flow whatsoever: pocket members are added directly by the Bazm
/// or Pocket In-Charge (rule 18).
class CircleJoinRequestsScreen extends ConsumerWidget {
  const CircleJoinRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(circleJoinRequestsProvider);

    return Scaffold(
      appBar: const AppHeader(title: 'Join Requests'),
      body: requestsAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(circleJoinRequestsProvider)),
        data: (all) {
          final pending = all.where((r) => r.isPending).toList();
          final decided = all.where((r) => !r.isPending).toList();

          // ⚠️ NOT EMPTY IF A TRANSFER IS WAITING. The early return was
          // written when join requests were the only thing on this screen; it
          // would now hide an incoming member behind "No requests".
          final transfers = ref.watch(pendingTransfersProvider).valueOrNull;
          final me = ref.watch(currentProfileProvider).valueOrNull;
          final myScope = me?.isPocketIncharge == true ? me?.pocketId : me?.circleId;
          final hasIncoming =
              (transfers ?? const []).any((t) => t.incomingTo(myScope));

          if (all.isEmpty && !hasIncoming) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No requests',
              subtitle:
                  'People who pick your circle during registration appear here.',
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              // Above the join requests on purpose: a transfer has another
              // In-Charge waiting on the answer, where a join request has a
              // stranger who has already waited and can wait a little longer.
              // Draws nothing at all when there are none.
              const IncomingTransfers(),
              SectionHeader(
                title: 'Pending  ·  ${pending.length}',
                isAlert: pending.isNotEmpty,
              ),
              if (pending.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text('Nothing waiting on you.',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                )
              else
                for (final r in pending)
                  _PendingCard(request: r),

              if (decided.isNotEmpty) ...[
                const SectionHeader(title: 'History'),
                for (final r in decided)
                  AppCard(
                    title: r.requesterName,
                    subtitle:
                        '${r.createdAt.day}/${r.createdAt.month}/${r.createdAt.year}',
                    trailing: StatusBadge(
                      status: r.status == 'approved'
                          ? BadgeStatus.approved
                          : BadgeStatus.rejected,
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PendingCard extends ConsumerStatefulWidget {
  final JoinRequest request;
  const _PendingCard({required this.request});

  @override
  ConsumerState<_PendingCard> createState() => _PendingCardState();
}

class _PendingCardState extends ConsumerState<_PendingCard> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.request;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Was a CircleAvatar on `colorAccentLight` with `colorNavy`
                // text — both light-mode constants, so in dark mode this was a
                // pale cyan disc on a near-black canvas. The design system
                // bans the shape anyway: a circle beside a column of rounded
                // squares reads as a foreign object.
                IconMedallion.initial(r.requesterName,
                    size: MedallionSize.small),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.requesterName,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        r.requesterPhone ?? 'No phone on file',
                        style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: spaceMedium),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => _decide(reject: true),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colorRed,
                      side: const BorderSide(color: colorRed),
                    ),
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: spaceSmall),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : () => _decide(reject: false),
                    child: _busy
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: context.onHeader),
                          )
                        : const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _decide({required bool reject}) async {
    final r = widget.request;

    if (reject) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reject this request?'),
          content: Text(
            '${r.requesterName} will not join your circle. They can request '
            'again later.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: colorRed),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Reject'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _busy = true);
    try {
      final actions = ref.read(circleIcActionsProvider.notifier);
      reject ? await actions.reject(r) : await actions.approve(r);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(reject
            ? '${r.requesterName} was not added.'
            : '${r.requesterName} joined your circle.'),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('That did not go through. Try again.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
