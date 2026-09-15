import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/session_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/halqa_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/avatar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// The Nazim-e-Ilaqa's whole app.
///
/// ⚠️ ONE SCREEN, AND THAT IS THE DESIGN RATHER THAN A SHORTCUT. He is an
/// oversight role: HALQA.md gives him "a region dashboard and the halqa board"
/// and the power to appoint. It does not give him a licence to browse another
/// Nazim's members one by one, and the database agrees — passing the
/// restrictive seal only means the permissive policies get their turn, and
/// those are written around circles, pockets and departments he is not in.
/// Everything here comes from `ilaqa_halqa_board()`, a definer function.
///
/// So he gets no bottom nav. Five tabs over one board would be five tabs of
/// empty lists, which is how a role gets shipped that looks broken rather than
/// narrow.
class IlaqaDashboard extends ConsumerWidget {
  const IlaqaDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final board = ref.watch(halqaBoardProvider);
    final waiting = ref.watch(unassignedNazimsProvider).valueOrNull ?? const [];

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        title: profile?.fullName ?? 'The region',
        subtitle: 'Every halqa, ranked on the average of its circles.',
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => SessionService.signOut(
              context,
              isOnline: ref.read(isOnlineProvider),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => context.push('${Routes.ilaqa}/add-nazim'),
        icon: const Icon(Icons.add_moderator_outlined),
        label: const Text('Add a Nazim'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(halqaBoardProvider);
          ref.invalidate(unassignedNazimsProvider);
          await ref.read(halqaBoardProvider.future);
        },
        child: board.when(
          loading: () => const ShimmerList(),
          error: (e, _) =>
              ErrorState.fromError(e, () => ref.invalidate(halqaBoardProvider)),
          data: (halqas) {
            if (halqas.isEmpty) {
              return const EmptyState(
                illustration: EmptyStateArt.members,
                title: 'No halqas yet',
                subtitle: 'The region is empty. Add a Nazim to found one.',
              );
            }

            return ListView(
              padding: const EdgeInsets.only(bottom: spaceSection * 2),
              children: [
                SectionHeader(title: 'The halqa board (${halqas.length})'),
                for (final h in halqas)
                  _HalqaRow(standing: h, waiting: waiting),
                if (waiting.isNotEmpty) ...[
                  const SectionHeader(title: 'Between seats'),
                  for (final n in waiting)
                    ListTile(
                      leading: Avatar.person(
                          url: n.avatarUrl, name: n.fullName, profileId: n.id),
                      title: Text(n.fullName),
                      subtitle: const Text('Waiting to be placed'),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HalqaRow extends ConsumerWidget {
  final HalqaStanding standing;
  final List<Successor> waiting;

  const _HalqaRow({required this.standing, required this.waiting});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceMicro, spaceScreen, spaceMicro),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(spaceStandard),
          border: Border.all(
              color: standing.isVacant ? colorWarning : context.hairline),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text('${standing.rankPosition}',
                  style: text.titleLarge, textAlign: TextAlign.center),
            ),
            const SizedBox(width: spaceSmall),
            Avatar.entity(url: standing.avatarUrl, name: standing.name),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(standing.name, style: text.titleMedium),
                  const SizedBox(height: spaceMicro),
                  Text(
                    // ⚠️ VACANCY IS STATED, NOT LEFT BLANK. While a halqa has
                    // no Nazim the region head is acting in the seat himself,
                    // and a row that merely omitted the name would read as a
                    // loading state rather than as work waiting for him.
                    standing.isVacant
                        ? 'Vacant — you are acting'
                        : standing.nazimName!,
                    style: text.bodySmall?.copyWith(
                        color: standing.isVacant ? colorWarning : null),
                  ),
                  const SizedBox(height: spaceMicro),
                  Text(
                    // A halqa with one circle read "1 circles".
                    '${standing.circles} '
                    '${standing.circles == 1 ? 'circle' : 'circles'} · '
                    '${standing.members} '
                    '${standing.members == 1 ? 'member' : 'members'}'
                    '${standing.score == null ? '' : ' · '
                        '${standing.score!.toStringAsFixed(2)}'}',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              // ⚠️ THE THREE LINES, NEVER THE THREE DOTS. PopupMenuButton
              // defaults to `more_vert`, which is how this crept in without
              // anybody writing it. See menu_icon_is_three_lines_test.dart.
              icon: Icon(Icons.menu_rounded, color: context.textSecondary),
              onSelected: (v) => _act(context, ref, v),
              itemBuilder: (_) => [
                if (!standing.isVacant)
                  const PopupMenuItem(
                      value: 'vacate', child: Text('Remove its Nazim')),
                for (final n in waiting)
                  PopupMenuItem(
                      value: 'assign:${n.id}',
                      child: Text('Put ${n.fullName} here')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _act(BuildContext context, WidgetRef ref, String action) async {
    final admin = ref.read(halqaAdminProvider.notifier);
    final isVacate = action == 'vacate';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isVacate
            ? 'Remove ${standing.name}\'s Nazim?'
            : 'Place him in ${standing.name}?'),
        content: Text(isVacate
            ? 'The halqa keeps its members, circles and money. You act in the '
                'seat until somebody is placed. He keeps the Nazim rank and '
                'will be asked where he is next time he opens the app.'
            : 'Whoever runs ${standing.name} now is displaced — he keeps the '
                'rank, loses the halqa, and is asked where he is next time he '
                'opens the app.'),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isVacate ? 'Remove' : 'Place',
                style: const TextStyle(color: colorRed)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      if (isVacate) {
        await admin.vacateHalqa(standing.halqaId);
      } else {
        await admin.assignNazim(action.split(':')[1], standing.halqaId);
      }
      AppFeedback.successHaptic();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: colorRed));
    }
  }
}
