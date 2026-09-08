import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/search_query.dart';
import '../../models/circle.dart';
import '../../models/pocket.dart';
import '../../providers/bazm_provider.dart';
import '../../providers/circles_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// Every pocket, grouped by circle.
///
/// The grouping is presentational. Unlike the Nazim's identical-looking screen,
/// every pocket here is the Bazm In-Charge's to manage — the circle heading
/// says where it sits, not who runs it.
class BazmPocketsScreen extends ConsumerStatefulWidget {
  const BazmPocketsScreen({super.key});

  @override
  ConsumerState<BazmPocketsScreen> createState() => _BazmPocketsScreenState();
}

class _BazmPocketsScreenState extends ConsumerState<BazmPocketsScreen> {
  SearchQuery _query = SearchQuery.empty;

  /// Selected circle, or null for all of them. A FILTER, not a scope — every
  /// pocket stays this person's to manage whichever chip is lit (rule 17).
  String? _circleId;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final groupedAsync = ref.watch(pocketsGroupedByCircleProvider);
    final circles = ref.watch(circlesNotifierProvider).valueOrNull ?? const [];

    final grouped = groupedAsync.valueOrNull ?? const <String, List<Pocket>>{};

    // A circle whose last pocket was moved away stops being an option. Falling
    // back here rather than in setState keeps it out of the build cycle — and
    // an empty screen with a chip lit for a circle that no longer has pockets
    // would look like a bug.
    final selected = grouped.containsKey(_circleId) ? _circleId : null;

    // Only circles that actually hold pockets get a chip. Offering one that
    // filters to nothing is a dead end.
    final chipIds = grouped.keys.toList()
      ..sort((a, b) => _circleName(circles, a)
          .toLowerCase()
          .compareTo(_circleName(circles, b).toLowerCase()));

    return Scaffold(
      appBar: AppHeader(
        title: 'Pockets',
        bottom: HeaderSearchField(
          hint: 'Search pockets',
          onChanged: (v) => setState(() => _query = SearchQuery(v)),
        ),
        bottomHeight: HeaderSearchField.height,
      ),
      floatingActionButtonLocation: aboveNavCapsule,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => context.push('${Routes.bazm}/members/add'),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add Member'),
      ),
      body: Column(
        children: [
          // ── Circle filter ──────────────────────────────────────────────
          if (chipIds.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: selected == null,
                    onSelected: (_) => setState(() => _circleId = null),
                  ),
                  for (final id in chipIds) ...[
                    const SizedBox(width: spaceSmall),
                    ChoiceChip(
                      label: Text(
                          '${_circleName(circles, id)}  ${grouped[id]!.length}'),
                      selected: selected == id,
                      onSelected: (on) =>
                          setState(() => _circleId = on ? id : null),
                    ),
                  ],
                ],
              ),
            ),

          // Stated whenever a circle name is doing the filtering, because that
          // is exactly the moment the UI could be misread as an authority tree.
          if (selected != null)
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(spaceScreen, spaceSmall, spaceScreen, 0),
              child: Text(
                'Filtered by location. These pockets are yours to manage like '
                'every other — the circle does not own them.',
                style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
              ),
            ),

          Expanded(
            child: groupedAsync.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                  e, () => ref.invalidate(pocketsGroupedByCircleProvider)),
              data: (grouped) {
                if (grouped.isEmpty) {
                  return const EmptyState(
                    illustration: EmptyStateArt.members,
                    title: 'No pockets yet',
                    subtitle: 'The Nazim creates pockets inside a circle.',
                  );
                }

                final rows = <Widget>[];
                for (final entry in grouped.entries) {
                  if (selected != null && entry.key != selected) continue;

                  final matches = entry.value
                      .where((p) => _query.matches([p.name]))
                      .toList();
                  if (matches.isEmpty) continue;

                  rows.add(Padding(
                    padding: const EdgeInsets.fromLTRB(
                        spaceScreen, spaceMedium, spaceScreen, spaceMicro),
                    child: Text(
                      _circleName(circles, entry.key),
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                    ),
                  ));
                  for (final p in matches) {
                    rows.add(AppCard(
                      title: p.name,
                      subtitle:
                          '${p.memberCount} member${p.memberCount == 1 ? '' : 's'}',
                      trailing: const Icon(Icons.chevron_right,
                          color: colorTextSecondary),
                      onTap: () => context.push('${Routes.bazm}/pockets/${p.id}'),
                    ));
                  }
                }

                if (rows.isEmpty) {
                  // Two ways to end up here, and telling them apart saves the
                  // user hunting for a typo when it was the chip all along.
                  return EmptyState(
                    illustration: EmptyStateArt.members,
                    title: _query.isEmpty
                        ? 'No pockets in ${_circleName(circles, selected!)}'
                        : 'No pocket matches "$_query"',
                    subtitle: selected == null
                        ? 'Try a different search.'
                        : 'Tap All to search every circle.',
                  );
                }

                return ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: rows,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _circleName(List<Circle> circles, String id) {
    for (final c in circles) {
      if (c.id == id) return c.name;
    }
    return 'Circle';
  }
}
