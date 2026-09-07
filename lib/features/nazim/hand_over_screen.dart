import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/halqa_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/avatar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';

/// Hand this halqa to somebody else.
///
/// ⚠️ THE MOST IRREVERSIBLE SCREEN IN THE APP, AND THE ONLY ONE THE PERSON
/// USING IT CANNOT UNDO HIMSELF. The moment this succeeds he is no longer the
/// Nazim of anything: `is_nazim_of()` is false for him, all 71 sealed policies
/// stop returning this halqa's rows, and the router sends him to the waiting
/// screen. Putting it back is the new Nazim's decision, not his.
///
/// So the list says who each candidate is, the dialog says his name out loud,
/// and the confirmation is a second tap on a red button rather than a swipe.
class HandOverScreen extends ConsumerWidget {
  const HandOverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final halqa = ref.watch(myHalqaProvider).valueOrNull;
    final candidates = ref.watch(eligibleSuccessorsProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        title: 'Hand over',
        subtitle: halqa == null ? null : 'Who runs ${halqa.name} next.',
      ),
      body: candidates.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(eligibleSuccessorsProvider)),
        data: (people) {
          if (people.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'Nobody can take it yet',
              subtitle:
                  'The seat goes to a Rufqa of this halqa, or to a Nazim who '
                  'is between halqas. Promote somebody to Rufqa first.',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceStandard, spaceScreen, spaceXL),
            itemCount: people.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) return _preamble(context);
              final p = people[i - 1];
              return Padding(
                padding: const EdgeInsets.only(bottom: spaceMedium),
                child: AppCard(
                  title: p.fullName,
                  subtitle: p.isUnassignedNazim
                      ? 'A Nazim between halqas'
                      : 'Rufqa of this halqa',
                  leading: Avatar.person(
                    url: p.avatarUrl,
                    name: p.fullName,
                    profileId: p.id,
                  ),
                  onTap: () => _confirm(context, ref, p),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _preamble(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: spaceLarge),
        child: Text(
          'He becomes the Nazim of this halqa and everything in it. You keep '
          'the rank and stop running anything — the app will ask, next time '
          'you open it, whether you are staying here or have been shifted.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );

  Future<void> _confirm(
      BuildContext context, WidgetRef ref, Successor person) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hand over to ${person.fullName}?'),
        content: const Text(
          'This takes effect at once and you cannot take it back. From the '
          'next screen onward you will no longer see this halqa.',
        ),
        actions: [
          // The safe action takes focus, as everywhere else that asks before
          // something irreversible — see SessionService.confirmSignOut.
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hand it over',
                style: TextStyle(color: colorRed)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(halqaAdminProvider.notifier).handOver(person.id);
      if (!context.mounted) return;
      AppFeedback.successHaptic();
      // The redirect does the rest: with no halqa he is no longer a seated
      // Nazim, so `dashboardFor` sends him to the waiting screen and its
      // question. Going home explicitly rather than popping avoids sitting on
      // a Nazim screen that has just stopped returning rows.
      context.go(Routes.waiting);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text('$e'), backgroundColor: colorRed));
    }
  }
}
