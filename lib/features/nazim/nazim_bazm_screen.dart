import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/circle.dart';
import '../../models/pocket.dart';
import '../../providers/circles_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// Every pocket, grouped by circle.
///
/// The grouping is GEOGRAPHIC ONLY (CLAUDE.md rules 17 and 29). A circle
/// heading here says where a pocket sits, never who controls it — pockets
/// answer to the Bazm In-Charge. The subtitle on each heading states that
/// outright so the UI cannot be misread as an authority tree.
///
/// ⚠️ NO LONGER A BOTTOM-NAV TAB. Its slot in `AppBottomNav._nazimTabs` is now
/// the shared Leaderboard — Circle is the only org-structure tab, and a
/// circle's own pockets are one drill-down away from `CircleDetailScreen`.
/// This screen (and its "Add Pocket" action) still exists for the org-wide
/// view and for creating a pocket, reached from `NazimMoreScreen`'s "Pockets"
/// tile instead — hence `currentIndex: 4` below, matching every other screen
/// More pushes to (see `nazim_wall_screen.dart`, `circle_walls_screen.dart`).
class NazimBazmScreen extends ConsumerWidget {
  const NazimBazmScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final pocketsAsync = ref.watch(pocketsNotifierProvider);
    final circles = ref.watch(circlesNotifierProvider).valueOrNull ?? const [];
    final archived = ref.watch(archivedPocketsProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: const AppHeader(title: 'Bazm'),
      // BUILD_06's [Add Pocket] button, and it belongs here rather than on the
      // Bazm In-Charge's identical-looking screen: `pockets_insert_nazim`
      // permits INSERT to Nazim alone. The Bazm In-Charge manages every pocket
      // that exists — creating one is a structural change, like a circle.
      floatingActionButtonLocation: aboveNavCapsule,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _addPocket(context, ref, circles),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Pocket'),
      ),
      body: pocketsAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(pocketsNotifierProvider)),
        data: (pockets) {
          // Only truly empty when there is nothing retired either — otherwise
          // the empty state would hide the one route back.
          if (pockets.isEmpty && archived.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No pockets yet',
              subtitle:
                  'Pockets are created inside a circle and managed by the '
                  'Bazm In-Charge.',
            );
          }

          final grouped = <String, List<Pocket>>{};
          for (final p in pockets) {
            grouped.putIfAbsent(p.circleId, () => []).add(p);
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              for (final entry in grouped.entries) ...[
                SectionHeader(
                  title: _circleName(circles, entry.key, entry.value),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text(
                    'Geographic grouping — pockets are managed by the Bazm '
                    'In-Charge.',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
                ),
                const SizedBox(height: spaceSmall),
                for (final p in entry.value)
                  AppCard(
                    title: p.name,
                    subtitle:
                        '${p.memberCount} member${p.memberCount == 1 ? '' : 's'}',
                    trailing: Icon(Icons.chevron_right,
                        color: context.textSecondary),
                    onTap: () => context.push('${Routes.nazim}/bazm/${p.id}'),
                  ),
              ],

              // ── Retired ────────────────────────────────────────────────
              // The only route back. A retired pocket is filtered out of every
              // other list, so without this its detail screen — where Restore
              // lives — could not be reached.
              if (archived.isNotEmpty) ...[
                const SectionHeader(title: 'Retired'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text(
                    'Hidden from the lists and from the add-member picker. '
                    'Members, attendance and streaks are all kept — open one '
                    'to restore it.',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
                ),
                const SizedBox(height: spaceSmall),
                for (final p in archived)
                  AppCard(
                    title: p.name,
                    subtitle: 'Retired  ·  ${p.memberCount} '
                        'member${p.memberCount == 1 ? '' : 's'} kept',
                    trailing: Icon(Icons.unarchive_outlined,
                        color: context.textSecondary),
                    onTap: () => context.push('${Routes.nazim}/bazm/${p.id}'),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// Create a pocket inside a circle.
  ///
  /// The circle is required: `one_assignment` and the pocket's own NOT NULL
  /// `circle_id` both insist a pocket sits somewhere. That placement is
  /// geographic only and hands the Circle In-Charge nothing (rules 17 and 29).
  static Future<void> _addPocket(
    BuildContext context,
    WidgetRef ref,
    List<Circle> circles,
  ) async {
    final messenger = ScaffoldMessenger.of(context);

    if (circles.isEmpty) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Create a circle first — a pocket has to sit in one.'),
      ));
      return;
    }

    // No TextEditingController: it would be disposed while the sheet is still
    // animating out and its own TextField still holds it. See the long note in
    // nazim_circles_screen._addCircle — that lifetime bug red-screened this
    // whole section of the app.
    var name = '';
    String circleId = circles.first.id;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: spaceScreen,
            right: spaceScreen,
            top: spaceLarge,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + spaceLarge,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('New pocket', style: AppTextStyles.headlineLarge),
              const SizedBox(height: spaceLarge),
              TextFormField(
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                onChanged: (v) => name = v,
                decoration: const InputDecoration(labelText: 'Pocket name'),
              ),
              const SizedBox(height: spaceStandard),
              DropdownButtonFormField<String>(
                initialValue: circleId,
                decoration: const InputDecoration(labelText: 'Inside circle'),
                items: [
                  for (final c in circles)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) =>
                    setSheetState(() => circleId = v ?? circleId),
              ),
              const SizedBox(height: spaceLarge),
              PrimaryButton(
                label: 'Create',
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      ),
    );

    name = name.trim();

    if (saved != true || name.isEmpty) return;

    try {
      await ref
          .read(pocketsNotifierProvider.notifier)
          .add(circleId: circleId, name: name);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Could not create the pocket.'),
        backgroundColor: colorRed,
      ));
    }
  }

  /// Falls back to the name carried on the pocket row, then to a placeholder,
  /// so a circle that has not loaded yet never renders as a blank heading.
  static String _circleName(
    List<Circle> circles,
    String circleId,
    List<Pocket> pocketsInGroup,
  ) {
    for (final c in circles) {
      if (c.id == circleId) return c.name;
    }
    final fromPocket = pocketsInGroup.first.circleName;
    return fromPocket.isNotEmpty ? fromPocket : 'Circle';
  }
}
