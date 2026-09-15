import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/auth_provider.dart';
import '../../providers/halqa_provider.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/notifications_tile.dart';
import '../../widgets/section_header.dart';

/// The region head's dashboard — the same frame every other role opens into.
///
/// ── ⚠️ WHY THIS REPLACED A SINGLE SCREEN ─────────────────────────────────
///
/// The Nazim-e-Ilaqa had one screen: a halqa board with an appoint button. The
/// owner's verdict was that it felt lackluster beside what the Nazim gets, and
/// he is right — the frame itself is most of what a role feels like. He now
/// has the same gradient header, the same cockpit, the same five tabs and the
/// same More screen; the board that used to be his whole application is one
/// tab inside it, [IlaqaHalqasScreen].
///
/// ── ⚠️ WHAT IS DELIBERATELY ABSENT ───────────────────────────────────────
///
/// The tier above the halqa has no programmes, no Rudad, no finance and no
/// committees on the SERVER yet. Every summary RPC in this app takes a halqa
/// and every write policy checks `my_halqa_id()`, so those tabs cannot be
/// filled by reading something differently — they need their own SQL.
///
/// So they are not here. A cockpit tile that opens an empty screen is worse
/// than an absent one: it reads as broken rather than as unbuilt, and this
/// project's own note is that a feature built at both ends and connected at
/// neither is its most common defect. The frame is real; it grows a tile per
/// tier as each tier gains a server.
class IlaqaDashboard extends ConsumerWidget {
  const IlaqaDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final board = ref.watch(halqaBoardProvider).valueOrNull ?? const [];
    final waiting = ref.watch(unassignedNazimsProvider).valueOrNull ?? const [];

    // A halqa with no Nazim is the one thing on this screen that needs him.
    final vacant = board.where((h) => h.nazimName == null).length;

    return Scaffold(
      backgroundColor: context.pageSurface,
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(halqaBoardProvider);
          ref.invalidate(unassignedNazimsProvider);
          await ref.read(halqaBoardProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceLarge),
          children: [
            DashboardHeader(
              name: profile?.fullName ?? 'The region',
              profileId: profile?.id,
              subtitle: 'Nazim-e-Ilaqa',
              trailing: _Standing(halqas: board.length),
            ),
            const SizedBox(height: spaceLarge),
            const SectionHeader(title: 'The region'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              child: CockpitGrid(
                crossAxisCount: 2,
                cards: [
                  notificationsCard(context, ref),
                  CockpitCardData(
                    label: 'Halqas',
                    value: board.length,
                    subtitle: 'By circle average',
                    icon: Icons.account_tree_rounded,
                    onTap: () => context.go('${Routes.ilaqa}/halqas'),
                  ),
                  // ⚠️ THE ONE TILE THAT CAN BE AN ALERT. A halqa without a
                  // Nazim is the region head's actual job — he appoints one, or
                  // sits in the seat himself until he can. Everything else on
                  // this screen is something to look at.
                  CockpitCardData(
                    label: 'Seats vacant',
                    value: vacant,
                    subtitle: vacant == 0 ? 'Every halqa has a Nazim' : 'Needs you',
                    icon: Icons.event_seat_rounded,
                    isAlert: vacant > 0,
                    onTap: () => context.go('${Routes.ilaqa}/halqas'),
                  ),
                  CockpitCardData(
                    label: 'Nazims\nwaiting',
                    value: waiting.length,
                    subtitle: 'Between seats',
                    icon: Icons.how_to_reg_rounded,
                    onTap: () => context.go('${Routes.ilaqa}/nazims'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The headline figure in the header, in the shape every other role uses.
class _Standing extends StatelessWidget {
  final int halqas;
  const _Standing({required this.halqas});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('$halqas', style: AppTextStyles.heroName),
          Text(halqas == 1 ? 'halqa' : 'halqas',
              style: AppTextStyles.heroGreeting),
        ],
      );
}
