import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../providers/circles_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../providers/transfers_provider.dart';
import '../../widgets/confirm.dart';

/// Send a member to another circle, or another pocket.
///
/// ── ⚠️ ONE FLOW, THREE SCREENS ────────────────────────────────────────────
/// The Nazim's circle drill-down, the Circle In-Charge's roster and the Pocket
/// In-Charge's roster all need this, and the only thing that differs between
/// them is whether it happens at once or has to be agreed. Three copies would
/// be three places for the destination list, the confirmation wording and the
/// error handling to drift apart.
///
/// ── ⚠️ THE NAZIM'S IS NOT A REQUEST ───────────────────────────────────────
/// The owner's ruling. An In-Charge PROPOSES and the receiving In-Charge
/// agrees; the Nazim MOVES, and nobody is asked — he appoints every In-Charge
/// in the halqa, so asking one of them would be a formality with a failure
/// mode. [asNazim] is what picks between the two, and the wording follows it:
/// "Send" and "will be asked" for one, "Move" and "straight away" for the
/// other. A screen that said "send" and then moved somebody instantly would be
/// lying about which of the two just happened.
Future<void> sendMemberElsewhere(
  BuildContext context,
  WidgetRef ref, {
  required String profileId,
  required String personName,

  /// Pocket → pocket rather than circle → circle. Transfers stay within a
  /// tier, so this also decides which list is offered.
  required bool isPocket,

  /// Where they are now, so it is not offered as a destination.
  required String? currentScopeId,
  required bool asNazim,
}) async {
  final destination = await showModalBottomSheet<({String id, String name})>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _DestinationSheet(
      personName: personName,
      isPocket: isPocket,
      currentScopeId: currentScopeId,
      asNazim: asNazim,
    ),
  );
  if (destination == null || !context.mounted) return;

  final where = isPocket ? 'pocket' : 'circle';
  final ok = await confirm(
    context,
    title: asNazim
        ? 'Move $personName to ${destination.name}?'
        : 'Send $personName to ${destination.name}?',
    body: asNazim
        // The Nazim's version says what will already be true when he taps it.
        ? 'They move straight away and appear on that $where\'s roster. Their '
            'attendance and streak go with them.'
        // The In-Charge's says what has NOT happened yet, because the most
        // likely misreading is that the person has already gone.
        : 'The In-Charge of ${destination.name} will be asked. $personName '
            'stays with you until they accept, and you will be told either '
            'way.',
    verb: asNazim ? 'Move them' : 'Send',
  );
  if (!ok || !context.mounted) return;

  try {
    final actions = ref.read(transferActionsProvider.notifier);
    if (asNazim) {
      await actions.moveDirect(
        profileId,
        toCircleId: isPocket ? null : destination.id,
        toPocketId: isPocket ? destination.id : null,
      );
    } else {
      await actions.request(
        profileId,
        toCircleId: isPocket ? null : destination.id,
        toPocketId: isPocket ? destination.id : null,
      );
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(asNazim
          ? '$personName is now in ${destination.name}.'
          : 'Sent. ${destination.name} will decide.'),
    ));
  } catch (e) {
    if (!context.mounted) return;
    // ⚠️ THE SERVER'S OWN SENTENCE. `request_member_transfer` refuses a seated
    // In-Charge by name — "Farooq Zafar holds a responsibility. Hand that seat
    // over first" — which tells the In-Charge exactly what to do next. A
    // generic failure here would throw that away and leave him tapping.
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(transferError(e)),
      backgroundColor: colorRed,
      duration: const Duration(seconds: 6),
    ));
  }
}

/// Postgres wraps a RAISE in its own noise; the message is the actionable part.
String transferError(Object e) {
  final s = e.toString();
  final m = RegExp(r'message: ([^,}]+)').firstMatch(s);
  final text = (m?.group(1) ?? '').trim();
  if (text.isNotEmpty) return text;
  if (s.contains('row-level security') || s.contains('42501')) {
    return 'You are not the In-Charge who can move this person.';
  }
  return 'Could not move them just now.';
}

/// Where to.
class _DestinationSheet extends ConsumerWidget {
  final String personName;
  final bool isPocket;
  final String? currentScopeId;
  final bool asNazim;

  const _DestinationSheet({
    required this.personName,
    required this.isPocket,
    required this.currentScopeId,
    required this.asNazim,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final circles = isPocket
        ? const <({String id, String name})>[]
        : (ref.watch(circlesNotifierProvider).valueOrNull ?? const [])
            .map((c) => (id: c.id, name: c.name))
            .toList();
    final pockets = isPocket
        ? (ref.watch(pocketsNotifierProvider).valueOrNull ?? const [])
            .map((p) => (id: p.id, name: p.name))
            .toList()
        : const <({String id, String name})>[];

    // ⚠️ WHERE THEY ALREADY ARE IS NOT A DESTINATION. The database refuses a
    // move to the same place — `transfer_is_one_tier` has `from <> to` — so
    // offering it would be a row whose only outcome is an error.
    final options = [...circles, ...pockets]
        .where((o) => o.id != currentScopeId)
        .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceLarge, spaceScreen, spaceSmall),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    asNazim
                        ? 'Move $personName to'
                        : 'Send $personName to',
                    style: AppTextStyles.headlineLarge,
                  ),
                  const SizedBox(height: spaceMicro),
                  Text(
                    isPocket
                        ? 'Another pocket in this halqa.'
                        : 'Another circle in this halqa.',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ],
              ),
            ),
            if (options.isEmpty)
              Padding(
                padding: const EdgeInsets.all(spaceScreen),
                child: Text(
                  // Not an error state. A halqa with one circle is a halqa
                  // that has nowhere to send anybody, which is a fact about
                  // the organisation rather than a fault.
                  isPocket
                      ? 'There is no other pocket to send them to.'
                      : 'There is no other circle to send them to.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textSecondary),
                ),
              )
            else
              // ⚠️ BOUNDED. A halqa can hold many circles and this is a sheet,
              // not a screen — without the cap it grows past the top of the
              // phone and the first option becomes unreachable.
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: Icon(
                      isPocket
                          ? Icons.account_tree_outlined
                          : Icons.circle_outlined,
                      color: context.accent,
                    ),
                    title: Text(options[i].name),
                    onTap: () => Navigator.of(context).pop(options[i]),
                  ),
                ),
              ),
            const SizedBox(height: spaceLarge),
          ],
        ),
      ),
    );
  }
}
