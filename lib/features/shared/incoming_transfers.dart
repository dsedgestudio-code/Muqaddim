import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/member_transfer.dart';
import '../../providers/auth_provider.dart';
import '../../providers/transfers_provider.dart';
import '../../widgets/confirm.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/section_header.dart';
import 'transfer_member.dart';

/// Members another In-Charge is sending here, waiting on an answer.
///
/// ── ⚠️ ONLY THE ONES COMING TO YOU ────────────────────────────────────────
/// `my_member_transfers()` returns every transfer the caller is party to,
/// which includes the ones they SENT. Those are not actionable — the other
/// In-Charge decides them — so showing them beside the incoming ones would put
/// two Accept buttons on a screen where one of them does nothing.
///
/// Shared by the Circle In-Charge's Join Requests screen and the Pocket
/// In-Charge's dashboard, because a transfer is the same event on both sides
/// of the tier and pockets have no requests screen of their own.
class IncomingTransfers extends ConsumerWidget {
  /// Draw the section header. The requests screen wants one; a dashboard card
  /// sitting among other cards does not.
  final bool withHeader;

  const IncomingTransfers({this.withHeader = true, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentProfileProvider).valueOrNull;
    final all = ref.watch(pendingTransfersProvider).valueOrNull ?? const [];

    // The scope this person runs — a circle or a pocket, never both.
    final myScope = me == null
        ? null
        : (me.isPocketIncharge ? me.pocketId : me.circleId);

    final incoming = all.where((t) => t.incomingTo(myScope)).toList();
    // ⚠️ NOTHING AT ALL WHEN THERE IS NOTHING. This sits inside other screens,
    // so an empty-state card here would be a permanent block of text about a
    // thing that almost never happens.
    if (incoming.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (withHeader)
          SectionHeader(
            title: 'Being sent to you  ·  ${incoming.length}',
            isAlert: true,
          ),
        for (final t in incoming) _TransferCard(transfer: t),
      ],
    );
  }
}

class _TransferCard extends ConsumerStatefulWidget {
  final MemberTransfer transfer;

  const _TransferCard({required this.transfer});

  @override
  ConsumerState<_TransferCard> createState() => _TransferCardState();
}

class _TransferCardState extends ConsumerState<_TransferCard> {
  bool _busy = false;

  Future<void> _answer({required bool accept}) async {
    final t = widget.transfer;
    final ok = await confirm(
      context,
      title: accept
          ? 'Take ${t.personName} in?'
          : 'Decline ${t.personName}?',
      body: accept
          ? '${t.personName} joins you straight away, and their attendance '
              'and streak come with them.'
          : 'They stay with ${t.fromName ?? 'their In-Charge'}. '
              '${t.senderName} will be told.',
      verb: accept ? 'Take them in' : 'Decline',
      danger: !accept,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final actions = ref.read(transferActionsProvider.notifier);
      if (accept) {
        await actions.accept(t.id);
      } else {
        await actions.decline(t.id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accept
            ? '${t.personName} is with you now.'
            : 'Declined. ${t.senderName} has been told.'),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(transferError(e)),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.transfer;

    // The shape `circle_join_requests_screen` uses for a person plus two
    // actions — the same job, so the same card rather than a second look for
    // the same idea.
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceSmall, spaceScreen, spaceSmall),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconMedallion.initial(t.personName, size: MedallionSize.small),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.personName,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        // ⚠️ WHO SENT THEM IS THE ACTIONABLE PART. If this
                        // In-Charge wants to push back, he needs a name to go
                        // to — which is why patch 190 stores it on the row
                        // rather than joining a profile he cannot read.
                        'From ${t.fromName ?? 'another group'}  ·  '
                        'sent by ${t.senderName}',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary),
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
                    onPressed: _busy ? null : () => _answer(accept: false),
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
                    onPressed: _busy ? null : () => _answer(accept: true),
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
}
