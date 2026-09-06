import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../models/circle.dart';
import '../../models/pocket.dart';
import '../../providers/circles_provider.dart';
import '../../providers/nazim_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/avatar.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// All circles. Only the Nazim may create, rename or retire one.
///
/// Stateful for one reason: the CSV export needs a spinner on its own button
/// while the file is built and the share sheet opens.
class NazimCirclesScreen extends ConsumerStatefulWidget {
  const NazimCirclesScreen({super.key});

  @override
  ConsumerState<NazimCirclesScreen> createState() => _NazimCirclesScreenState();
}

class _NazimCirclesScreenState extends ConsumerState<NazimCirclesScreen> {
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final circlesAsync = ref.watch(circlesNotifierProvider);
    final pockets = ref.watch(pocketsNotifierProvider).valueOrNull ?? const [];
    final archived = ref.watch(archivedCirclesProvider).valueOrNull ?? const [];

    return RoleShell(
      profile: profile,
      currentIndex: 1,
      onTabSelected: (i) => nazimTab(context, i),
      appBar: AppHeader(
        title: 'Circles',
        actions: [
          CsvExportButton(
            hasData: (circlesAsync.valueOrNull ?? const []).isNotEmpty,
            isLoading: _exporting,
            onExport: () =>
                _export(circlesAsync.valueOrNull ?? const [], archived, pockets),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addCircle(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Circle'),
      ),
      body: circlesAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(circlesNotifierProvider)),
        data: (circles) {
          // Only truly empty when there is nothing retired either — otherwise
          // the empty state would hide the one route back.
          if (circles.isEmpty && archived.isEmpty) {
            return EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No circles yet',
              subtitle: 'Create the first circle to start organising members.',
              action: SizedBox(
                width: 220,
                child: PrimaryButton(
                  label: 'Add Circle',
                  icon: Icons.add,
                  onPressed: () => _addCircle(context, ref),
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: spaceSmall),
            children: [
              for (final c in circles)
                AppCard(
                  title: c.name,
                  // 126: the circle's own picture, monogram when unset. NOT
                  // the In-Charge's face — a circle is not a person, and the
                  // office changes hands.
                  leading: Avatar(url: c.avatarUrl, name: c.name),
                  subtitle: c.description?.isNotEmpty == true
                      ? c.description
                      : _pocketLine(pockets, c.id),
                  trailing: const Icon(Icons.chevron_right,
                      color: colorTextSecondary),
                  onTap: () => context.push('${Routes.nazim}/circles/${c.id}'),
                ),

              // ── Retired ────────────────────────────────────────────────
              // Without this the soft delete is a one-way door: a retired
              // circle is filtered out of every list, so its detail screen —
              // the only place holding Restore — becomes unreachable.
              if (archived.isNotEmpty) ...[
                const SectionHeader(title: 'Retired'),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text(
                    'Hidden from lists and from registration. Everything in '
                    'them is kept — open one to restore it.',
                    style: AppTextStyles.labelSmall,
                  ),
                ),
                const SizedBox(height: spaceSmall),
                for (final c in archived)
                  AppCard(
                    title: c.name,
                    subtitle: 'Retired',
                    trailing: const Icon(Icons.unarchive_outlined,
                        color: colorTextSecondary),
                    onTap: () => context.push('${Routes.nazim}/circles/${c.id}'),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _pocketLine(List<Pocket> pockets, String circleId) {
    final n = pockets.where((p) => p.circleId == circleId).length;
    return '$n pocket${n == 1 ? '' : 's'}';
  }

  /// Retired circles are included, flagged in a Status column. An export is a
  /// record of the organisation, and leaving out what was retired makes the
  /// history unreadable a year later.
  Future<void> _export(
    List<Circle> active,
    List<Circle> archived,
    List<Pocket> pockets,
  ) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('circles'),
        shareText: 'Circles',
        rows: [
          const ['Circle', 'Status', 'Pockets', 'Description', 'Created'],
          for (final c in [...active, ...archived])
            [
              c.name,
              c.isActive ? 'Active' : 'Retired',
              pockets.where((p) => p.circleId == c.id).length,
              c.description ?? '',
              csvDate(c.createdAt),
            ],
        ],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not build the export.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// ⚠️ NO `TextEditingController` HERE — THIS IS WHY THE SCREEN RED-SCREENED.
  ///
  /// This sheet used to own two controllers and dispose them on the line after
  /// `await showModalBottomSheet(...)` returned. That looks correct and is not:
  /// the future completes the moment `Navigator.pop` is called, but the sheet's
  /// subtree stays MOUNTED for the length of the dismiss animation. Its
  /// `TextField`s still held those controllers, so the next frame drove a
  /// disposed `ChangeNotifier`:
  ///
  ///   A TextEditingController was used after being disposed
  ///   Looking up a deactivated widget's ancestor is unsafe
  ///   Duplicate GlobalKeys detected in widget tree
  ///   'package:flutter/src/widgets/framework.dart': _dependents.isEmpty
  ///
  /// — and the element tree was corrupt from then on, so merely NAVIGATING to
  /// this screen afterwards showed the red assertion box. The comment it
  /// replaced described the leak it was fixing, which is how it survived
  /// review: the reasoning was right and the lifetime was wrong.
  ///
  /// `TextFormField(initialValue:)` creates and disposes its own controller at
  /// exactly the right moment. Reading the values through `onChanged` means
  /// nothing here outlives the sheet, so there is no lifetime to get wrong.
  Future<void> _addCircle(BuildContext context, WidgetRef ref) async {
    var name = '';
    var desc = '';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: spaceScreen,
          right: spaceScreen,
          top: spaceLarge,
          // Keeps the fields above the keyboard.
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + spaceLarge,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('New circle', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceLarge),
            TextFormField(
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onChanged: (v) => name = v,
              decoration: const InputDecoration(labelText: 'Circle name'),
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
              maxLength: 500,
              onChanged: (v) => desc = v,
              decoration:
                  const InputDecoration(labelText: 'Description (optional)'),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Create',
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );

    name = name.trim();
    desc = desc.trim();

    if (saved != true || name.isEmpty) return;

    try {
      await ref.read(circlesNotifierProvider.notifier).add(
            name,
            desc.isEmpty ? null : desc,
          );
      ref.invalidate(nazimSummaryProvider);
    } catch (e) {
      if (!context.mounted) return;
      // `circles.name` is UNIQUE — a duplicate is a normal mistake, not a fault.
      final dup = e.toString().contains('23505');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(dup
            ? 'A circle with that name already exists.'
            : 'Could not create the circle.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

/// Shared tab handler for every Nazim screen, so the bottom nav behaves the
/// same everywhere in the section.
void nazimTab(BuildContext context, int index) {
  switch (index) {
    case 0:
      context.go(Routes.nazim);
    case 1:
      context.go('${Routes.nazim}/circles');
    // Was `${Routes.nazim}/bazm` — that slot is now the shared Leaderboard
    // (see AppBottomNav._nazimTabs). The pocket list moved to More.
    case 2:
      context.go(Routes.leaderboard);
    case 3:
      context.go('${Routes.nazim}/members');
    case 4:
      context.go('${Routes.nazim}/more');
  }
}
