import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../providers/halqa_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/avatar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

/// Who runs each halqa, and who is available to.
///
/// The region head's "members" tab is not a roster of people — he does not
/// manage anybody's attendance. It is a list of OFFICES: which halqa has a
/// Nazim, which does not, and who is between seats and could take one.
///
/// Both lists come from providers the board already used, so this tab needed
/// no new server work — see [IlaqaDashboard] for what did.
class IlaqaNazimsScreen extends ConsumerWidget {
  const IlaqaNazimsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(halqaBoardProvider).valueOrNull ?? const [];
    final waiting = ref.watch(unassignedNazimsProvider).valueOrNull ?? const [];

    final seated = board.where((h) => h.nazimName != null).toList();
    final vacant = board.where((h) => h.nazimName == null).toList();

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Nazims',
        subtitle: 'One seat per halqa.',
      ),
      body: board.isEmpty && waiting.isEmpty
          ? const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No halqas yet',
              subtitle: 'Appointments appear here once the region has halqas.',
            )
          : ListView(
              padding: const EdgeInsets.only(
                  bottom: navCapsuleHeight + spaceLarge),
              children: [
                // ⚠️ VACANCIES FIRST, ALWAYS. This is the only list on which
                // the region head has something to DO, and putting it under a
                // long roster of seats that are fine is how a vacancy sits
                // unfilled for a month.
                if (vacant.isNotEmpty) ...[
                  const SectionHeader(title: 'Waiting for a Nazim'),
                  for (final h in vacant)
                    AppCard(
                      title: h.name,
                      subtitle: '${h.circles} circles · ${h.members} members',
                      leading: Avatar(url: h.avatarUrl, name: h.name),
                      trailingText: 'Vacant',
                      onTap: () => context.go('${Routes.ilaqa}/halqas'),
                    ),
                ],
                if (seated.isNotEmpty) ...[
                  const SectionHeader(title: 'In post'),
                  for (final h in seated)
                    AppCard(
                      title: h.nazimName!,
                      subtitle: h.name,
                      leading: Avatar(url: h.avatarUrl, name: h.nazimName!),
                    ),
                ],
                if (waiting.isNotEmpty) ...[
                  const SectionHeader(title: 'Between seats'),
                  for (final n in waiting)
                    AppCard(
                      title: n.fullName,
                      subtitle: 'Available to take a halqa',
                      leading: Avatar(url: n.avatarUrl, name: n.fullName),
                    ),
                ],
              ],
            ),
    );
  }
}
