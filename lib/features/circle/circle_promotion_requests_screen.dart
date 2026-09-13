import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../providers/circle_ic_provider.dart';
import '../../providers/promotions_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';

/// Pocket members the Bazm In-Charge has proposed moving into this circle.
///
/// This is the second half of a flow that starts on the Bazm side, and the
/// split is deliberate (CLAUDE.md rules 17 and 18): the Bazm In-Charge runs
/// every pocket but cannot place anyone in a circle, and the Circle In-Charge
/// has no say over pockets. Neither can complete the move alone.
///
/// Only requests for THIS circle arrive — `ptc_select` filters on
/// `to_circle_id = my_circle_id()`, so no filter is repeated here.
class CirclePromotionRequestsScreen extends ConsumerWidget {
  const CirclePromotionRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(promotionRequestsProvider);

    return Scaffold(
      appBar: const AppHeader(title: 'Promotions'),
      body: requestsAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(promotionRequestsProvider)),
        data: (requests) {
          if (requests.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'Nothing to decide',
              subtitle:
                  'When the Bazm In-Charge proposes moving a pocket member '
                  'into your circle, it appears here.',
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceScreen, spaceStandard, spaceScreen, spaceSmall),
                child: Text(
                  'Accepting moves them out of their pocket and into your '
                  'circle. Their attendance history and streak come with them.',
                  style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                ),
              ),
              for (final r in requests) _RequestCard(request: r),
            ],
          );
        },
      ),
    );
  }
}

class _RequestCard extends ConsumerStatefulWidget {
  final PromotionRequest request;
  const _RequestCard({required this.request});

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard> {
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
                IconMedallion.initial(r.memberName, size: MedallionSize.small),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.memberName,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text('From ${r.fromPocketName}',
                          style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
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
                    onPressed: _busy ? null : () => _decide(accept: false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colorRed,
                      side: const BorderSide(color: colorRed),
                    ),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: spaceSmall),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : () => _decide(accept: true),
                    child: _busy
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: context.onHeader),
                          )
                        : const Text('Accept'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _decide({required bool accept}) async {
    final r = widget.request;

    if (accept) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Bring ${r.memberName} into your circle?'),
          content: Text(
            'They leave ${r.fromPocketName} and become a member of your '
            'circle. This cannot be undone from here — a move back has to '
            'start with the Bazm In-Charge again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Accept'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _busy = true);
    try {
      final actions = ref.read(promotionActionsProvider.notifier);
      accept ? await actions.accept(r.id) : await actions.reject(r.id);

      // The member list and headline count both change on accept; neither
      // provider hangs off promotionRequests, so they are refreshed here.
      ref.invalidate(myCircleMembersProvider);
      ref.invalidate(circleSummaryProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accept
            ? '${r.memberName} joined your circle.'
            : '${r.memberName} stays in ${r.fromPocketName}.'),
      ));
    } catch (e) {
      if (!mounted) return;
      // The RPC raises on a request someone else already decided — a race, not
      // a fault, so it is worth saying plainly.
      final settled = e.toString().contains('already');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(settled
            ? 'That request was already decided.'
            : 'That did not go through. Try again.'),
        backgroundColor: colorRed,
      ));
      ref.invalidate(promotionRequestsProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
