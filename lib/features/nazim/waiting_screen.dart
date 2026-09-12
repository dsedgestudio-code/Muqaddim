import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/waiting_member.dart';
import '../../providers/nazim_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';

/// Who is standing outside.
///
/// ── ⚠️ THIS SCREEN EXISTS TO BREAK A DEADLOCK ─────────────────────────────
///
/// A brand-new halqa has a Nazim and nobody else. A member joins a circle only
/// when a Circle In-Charge accepts them, and a Circle In-Charge is appointed
/// only from somebody already there. That is a closed loop, and Farooq Zafar
/// asked about it from production before anybody here noticed.
///
/// The database was never the obstacle: an unplaced person can pick a halqa,
/// be promoted and be seated, all rehearsed in patch 187. The obstacle was
/// that `roofkaList` — the Nazim's only list of people — is
/// `profiles WHERE role = 'roofka'`, so somebody who registered this morning
/// appeared in no screen at all. Every permission existed; none could be
/// reached.
///
/// ── ⚠️ THE ONE DOOR, AND WHY IT IS NARROW ─────────────────────────────────
///
/// CLAUDE.md's rule is that the Nazim never sees join requests, and RLS
/// enforces it: he cannot read `circle_join_requests`. The owner's ruling,
/// 2026-09-12, opens exactly one door — he may ACCEPT a waiting person into
/// the circle they asked for, **from this screen and no other**.
///
/// So: no decline. Turning somebody away is a judgement about a person and
/// stays with the In-Charge who knows them. And no queue — `waiting_members()`
/// hands back one id per waiting person in his own halqa, not a table.
///
/// If a later change adds a decline button here, or surfaces this list
/// anywhere else, it has undone a decision rather than extended one.
class WaitingScreen extends ConsumerWidget {
  const WaitingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(waitingMembersProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(title: 'Waiting'),
      body: async.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(waitingMembersProvider)),
        data: (people) {
          if (people.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'Nobody is waiting',
              // ⚠️ IT SAYS WHAT THE SCREEN IS FOR, not just that it is empty.
              // Most Nazims will open this having never seen it, and on a
              // healthy halqa it is empty every time — which without this
              // reads as broken rather than as good news.
              subtitle: 'When somebody registers and picks this halqa, they '
                  'appear here until they are taken into a circle.',
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(waitingMembersProvider),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceSmall, spaceScreen, 96),
              itemCount: people.length,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.only(bottom: spaceMedium),
                child: _WaitingCard(person: people[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One person waiting, and the two things the Nazim can do about it.
///
/// ⚠️ THE SHAPE IS `circle_join_requests_screen`'s, DELIBERATELY. That screen
/// is the In-Charge's version of this same job — a person, and two actions
/// underneath them — and it already solved the layout. A second visual
/// treatment for the same idea is how two screens that do one thing end up
/// looking like two things.
class _WaitingCard extends ConsumerStatefulWidget {
  final WaitingMember person;

  const _WaitingCard({required this.person});

  @override
  ConsumerState<_WaitingCard> createState() => _WaitingCardState();
}

class _WaitingCardState extends ConsumerState<_WaitingCard> {
  bool _busy = false;

  /// Accept them into the circle they asked for.
  ///
  /// ⚠️ CONFIRMED, BECAUSE IT IS NOT THE NAZIM'S USUAL JOB. Accepting somebody
  /// is normally the In-Charge's, and doing it from here is the exception the
  /// owner opened for an empty halqa. A question naming the circle makes it an
  /// act rather than a slip.
  Future<void> _accept() async {
    final p = widget.person;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Take ${p.fullName} into ${p.askedFor}?'),
        content: Text(
          'They join ${p.askedFor} straight away and appear on its roster. '
          'Normally the circle In-Charge does this — do it here when there is '
          'nobody in that seat yet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Take them in'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(profileAdminProvider.notifier)
          .acceptWaitingMember(p.requestId!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${p.fullName} is in ${p.askedFor}.'),
      ));
    } catch (e) {
      if (!mounted) return;
      _say(_readable(e, 'Could not take them in.'), bad: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Promote them to Rufqa, which is what makes them appointable.
  ///
  /// ⚠️ THIS IS THE STEP THAT UNSTICKS AN EMPTY HALQA. `assign_role` refuses
  /// anybody who is not already `roofka` or `nazim`, so a Circle In-Charge
  /// cannot be seated straight from a new registration. Promote here, then
  /// appoint from the Rufaqa screen.
  Future<void> _promote() async {
    final p = widget.person;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Make ${p.fullName} a Rufqa?'),
        content: const Text(
          'A Rufqa can be given a responsibility — a circle, a pocket, a Bazm, '
          'Finance or the Library. Do this first when you need somebody in a '
          'seat and nobody is in it yet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Make Rufqa'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(profileAdminProvider.notifier)
          .promoteToRoofka(p.profileId);
      ref.invalidate(waitingMembersProvider);
      ref.invalidate(roofkaListProvider);
      if (!mounted) return;
      _say('${p.fullName} is a Rufqa. Give them a seat from Rufaqa.');
    } catch (e) {
      if (!mounted) return;
      _say(_readable(e, 'Could not promote them.'), bad: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String text, {bool bad = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: bad ? colorRed : null,
    ));
  }

  /// ⚠️ THE SERVER'S OWN SENTENCE, NOT A SHRUG. `approve_join_request` raises
  /// readable messages — the request no longer exists, somebody approved it
  /// first — and swallowing them for a generic failure is how a person taps
  /// the same dead button three times.
  static String _readable(Object e, String fallback) {
    final m = RegExp(r'message: ([^,}]+)').firstMatch(e.toString());
    final text = (m?.group(1) ?? '').trim();
    return text.isEmpty ? fallback : text;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final days = p.daysWaiting;

    return Container(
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
              IconMedallion.initial(p.fullName, size: MedallionSize.small),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.fullName,
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      // ⚠️ WHAT THEY ASKED FOR COMES FIRST, because it is the
                      // only line that says what to do next. "Has not picked a
                      // circle" is not a complaint about them — it is why
                      // there is no Take them in button.
                      p.askedFor != null
                          ? 'Asked for ${p.askedFor}'
                          : 'Has not picked a circle yet',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: context.textSecondary),
                    ),
                    Text(
                      days == 0 ? 'Waiting since today' : 'Waiting $days days',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              // An unplaced Rufqa is exactly who the Nazim wants when a seat is
              // empty, so it is a badge rather than a line of prose.
              if (p.isRoofka) ...[
                const SizedBox(width: spaceSmall),
                const StatusBadge(
                    status: BadgeStatus.active, customLabel: 'Rufqa'),
              ],
            ],
          ),
          const SizedBox(height: spaceMedium),
          _Actions(
            canAccept: p.canBeAccepted,
            canPromote: !p.isRoofka,
            busy: _busy,
            onAccept: _accept,
            onPromote: _promote,
          ),
        ],
      ),
    );
  }
}

/// The two actions, side by side where they fit and stacked where they do not.
///
/// ⚠️ MEASURED, NOT ASSUMED. `Row` + `Expanded` is the incumbent shape and it
/// is right on a normal phone. At 320dp and 1.6 text scale — this project's
/// binding constraint — "Make Rufqa" and "Take them in" cannot share a line,
/// and a Row would clip the labels rather than wrap them. Below that width
/// they become full-width buttons stacked instead, which is the same two
/// controls and not a different design.
class _Actions extends StatelessWidget {
  final bool canAccept;
  final bool canPromote;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onPromote;

  const _Actions({
    required this.canAccept,
    required this.canPromote,
    required this.busy,
    required this.onAccept,
    required this.onPromote,
  });

  @override
  Widget build(BuildContext context) {
    // A Rufqa who has not picked a circle is already appointable and there is
    // nothing to take them into. The card still shows them — the Nazim needs to
    // know they are there — it simply has nothing to offer.
    if (!canAccept && !canPromote) return const SizedBox.shrink();

    final promote = OutlinedButton(
      onPressed: busy ? null : onPromote,
      child: const Text('Make Rufqa'),
    );
    final accept = FilledButton(
      onPressed: busy ? null : onAccept,
      child: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child:
                  CircularProgressIndicator(strokeWidth: 2, color: colorWhite),
            )
          : const Text('Take them in'),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final both = canAccept && canPromote;
        final tight = box.maxWidth < 260 * scale;

        if (!both) {
          return SizedBox(
              width: double.infinity, child: canAccept ? accept : promote);
        }
        if (tight) {
          return Column(
            children: [
              SizedBox(width: double.infinity, child: promote),
              const SizedBox(height: spaceSmall),
              SizedBox(width: double.infinity, child: accept),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: promote),
            const SizedBox(width: spaceSmall),
            Expanded(child: accept),
          ],
        );
      },
    );
  }
}
