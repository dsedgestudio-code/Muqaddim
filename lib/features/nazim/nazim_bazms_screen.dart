import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/bazm.dart';
import '../../models/pocket.dart';
import '../../providers/bazms_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/assign_incharge_sheet.dart';
import '../../widgets/avatar.dart';
import '../../widgets/confirm.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// The Nazim's Bazms: create one, and place pockets under it.
///
/// ── WITHOUT THIS SCREEN THE WHOLE TIER IS UNREACHABLE ─────────────────────
/// Patches 130–135 built a Bazm that owns pockets, programmes, a wall, money
/// and a Rudad — and gave the Nazim no way to create one or to say which
/// pockets it runs. That is the "built at both ends, connected at neither"
/// failure this project has now found six times, and it would have been the
/// seventh.
///
/// ⚠️ NOT `NazimBazmScreen`, WHICH IS A DIFFERENT SCREEN WITH A MISLEADING
/// NAME. That one is titled "Bazm" and is actually the org-wide POCKETS list —
/// it groups pockets by CIRCLE (their geography) and creates them. It predates
/// the Bazm being an entity at all. This screen is about Bazms themselves.
///
/// ── WHY ASSIGNMENT LIVES HERE AND NOT ON THE POCKET ───────────────────────
/// A pocket has two parents that mean different things — `circle_id` is where
/// it is, `bazm_id` is who runs it — and the pockets screen is organised
/// entirely by the first. Putting the second there would invite exactly the
/// confusion the two columns exist to prevent. Here the question is asked the
/// way it is actually decided: "which pockets does this Bazm run?"
class NazimBazmsScreen extends ConsumerWidget {
  const NazimBazmsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final bazmsAsync = ref.watch(bazmsNotifierProvider);
    final pockets = ref.watch(pocketsNotifierProvider).valueOrNull ?? const [];

    return Scaffold(
      // 4, matching every other screen More pushes to — see
      // `NazimBazmScreen`'s own note on why this is not a nav tab.
      appBar: const AppHeader(
        title: 'Bazms',
        subtitle: 'Each one runs its own pockets',
      ),
      floatingActionButtonLocation: aboveNavCapsule,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _addBazm(context, ref),
        icon: const Icon(Icons.add_circle_outline),
        label: const Text('Add Bazm'),
      ),
      body: bazmsAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(bazmsNotifierProvider)),
        data: (bazms) {
          if (bazms.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No Bazms yet',
              subtitle: 'A Bazm runs a group of pockets, the way a circle '
                  'holds its members. Add one, then place pockets under it.',
            );
          }

          // A pocket with no Bazm is invisible to every Bazm In-Charge,
          // because each of their policies keys on `bazm_id` (patch 134). That
          // is a real state, not an error — but it is one the Nazim is the
          // only person who can fix, so it is surfaced rather than hidden.
          final unplaced = pockets.where((p) => p.bazmId == null).toList();

          return ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              for (final b in bazms)
                // ⚠️ THE DELETE HAPPENS INSIDE `confirmDismiss`, NOT AFTER IT.
                // The server can refuse — a Bazm with a pocket, a programme, a
                // Rudad — and `onDismissed` fires only once the row has already
                // animated away. Doing the work first and returning false on
                // refusal means the row springs back and the reason arrives
                // with it, instead of a card vanishing and then reappearing.
                Dismissible(
                  key: ValueKey(b.id),
                  direction: DismissDirection.endToStart,
                  background: const _DeleteSwipe(),
                  confirmDismiss: (_) => _deleteBazm(context, ref, b),
                  child: _BazmCard(
                    bazm: b,
                    pockets: pockets.where((p) => p.bazmId == b.id).toList(),
                    onManage: () => _managePockets(context, ref, b, pockets),
                  ),
                ),
              if (unplaced.isNotEmpty) ...[
                const SectionHeader(title: 'Not under any Bazm'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, 0, spaceScreen, spaceSmall),
                  child: Text(
                    'No Bazm In-Charge can see these. Open a Bazm above and '
                    'place them.',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ),
                for (final p in unplaced)
                  AppCard(
                    title: p.name,
                    subtitle: 'In ${p.circleName}',
                    leading: Avatar.entity(url: p.avatarUrl, name: p.name),
                    isAlert: true,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  static Future<void> _addBazm(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final description = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Bazm'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: spaceMedium),
            TextField(
              controller: description,
              decoration:
                  const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (created != true || name.text.trim().isEmpty) return;
    await ref.read(bazmsNotifierProvider.notifier).add(
          name.text.trim(),
          description.text.trim().isEmpty ? null : description.text.trim(),
        );
  }

  /// Tick the pockets this Bazm runs.
  ///
  /// ⚠️ EVERY POCKET IS LISTED, NOT ONLY THE UNPLACED ONES. Moving a pocket
  /// from one Bazm to another is the ordinary case once there is more than one
  /// Bazm, and a picker that only offered orphans would make a reassignment
  /// impossible without first un-assigning somewhere else.
  static Future<void> _managePockets(
    BuildContext context,
    WidgetRef ref,
    Bazm bazm,
    List<Pocket> pockets,
  ) async {
    final selected = {
      for (final p in pockets)
        if (p.bazmId == bazm.id) p.id,
    };

    final saved = await showModalBottomSheet<bool>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceLarge, spaceScreen, spaceSmall),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bazm.name, style: AppTextStyles.headlineMedium),
                      const SizedBox(height: spaceMicro),
                      Text(
                        'Which pockets does this Bazm run?',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in pockets)
                        CheckboxListTile(
                          value: selected.contains(p.id),
                          title: Text(p.name),
                          // Says where it currently sits, so moving one from
                          // another Bazm is a visible act rather than a
                          // surprise.
                          subtitle: Text(
                            p.bazmId == null
                                ? 'In ${p.circleName} · no Bazm'
                                : p.bazmId == bazm.id
                                    ? 'In ${p.circleName}'
                                    : 'In ${p.circleName} · currently '
                                        '${p.bazmName ?? "another Bazm"}',
                          ),
                          onChanged: (v) => setSheetState(() {
                            if (v == true) {
                              selected.add(p.id);
                            } else {
                              selected.remove(p.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(spaceScreen),
                  child: PrimaryButton(
                    label: 'Save',
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved != true) return;

    // Only what actually changed. Writing every pocket every time would churn
    // `updated_at` on rows nobody touched and make the audit trail useless.
    final notifier = ref.read(pocketsNotifierProvider.notifier);
    for (final p in pockets) {
      final shouldBeMine = selected.contains(p.id);
      if (shouldBeMine && p.bazmId != bazm.id) {
        await notifier.setBazm(p.id, bazm.id);
      } else if (!shouldBeMine && p.bazmId == bazm.id) {
        await notifier.setBazm(p.id, null);
      }
    }
  }
}

class _BazmCard extends ConsumerWidget {
  final Bazm bazm;
  final List<Pocket> pockets;
  final VoidCallback onManage;

  const _BazmCard({
    required this.bazm,
    required this.pockets,
    required this.onManage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
        title: bazm.name,
        subtitle: pockets.isEmpty
            ? 'No pockets yet — its In-Charge will see nothing'
            : pockets.map((p) => p.name).join(' · '),
        leading: Avatar.entity(url: bazm.avatarUrl, name: bazm.name),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${pockets.length}',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
            const SizedBox(width: spaceSmall),
            PopupMenuButton<String>(
              icon: Icon(Icons.menu_rounded, color: context.textSecondary),
              tooltip: 'Bazm actions',
              onSelected: (choice) {
                switch (choice) {
                  case 'assign':
                    showAssignInchargeSheet(
                      context,
                      scope: AssignableScope.bazm,
                      bazmId: bazm.id,
                      scopeName: bazm.name,
                    );
                  case 'manage':
                    onManage();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'assign',
                  child: Text('Assign In-Charge'),
                ),
                const PopupMenuItem(
                  value: 'manage',
                  child: Text('Manage Pockets'),
                ),
              ],
            ),
          ],
        ),
        isAlert: pockets.isEmpty,
        onTap: onManage,
      );
}

/// What shows behind a Bazm card as it is swiped.
///
/// ⚠️ IT NAMES THE ACTION. A bare red field with an icon is the stock
/// swipe-to-delete and says only "something destructive"; the word is what
/// makes a half-swipe legible before the finger commits.
class _DeleteSwipe extends StatelessWidget {
  const _DeleteSwipe();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceSmall),
        padding: const EdgeInsets.symmetric(horizontal: spaceLarge),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: colorRed,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline_rounded, color: context.onHeader),
            const SizedBox(width: spaceSmall),
            Text('Delete',
                style: TextStyle(
                    color: context.onHeader, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

/// Ask, delete, and say what happened.
///
/// Returns true only when the Bazm is actually gone, so the row animates away
/// exactly when the database agrees it should.
Future<bool> _deleteBazm(BuildContext context, WidgetRef ref, Bazm bazm) async {
  final ok = await ConfirmDialog.show(
    context,
    title: 'Delete ${bazm.name}?',
    message:
        'This is for a Bazm added by mistake. A Bazm that runs pockets, or '
        'that has programmes, expenses or reports against it, cannot be '
        'deleted — you will be told which.',
    actionLabel: 'Delete',
    isDestructive: true,
  );
  if (ok != true || !context.mounted) return false;

  try {
    await ref.read(bazmsNotifierProvider.notifier).delete(bazm.id);
    if (!context.mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${bazm.name} deleted.')),
    );
    return true;
  } catch (e) {
    if (!context.mounted) return false;
    // ⚠️ THE SERVER'S OWN SENTENCE. `delete_bazm` raises "X still has 2
    // pocket(s) under it. Move them to another Bazm first" — which tells the
    // Nazim what to do next. "Could not delete" tells him nothing and is why
    // the RPC was written to speak in the first place.
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_refusal(e)),
      backgroundColor: colorRed,
      duration: const Duration(seconds: 6),
    ));
    return false;
  }
}

/// Postgres wraps a RAISE in its own noise; the message is the part a person
/// can act on.
String _refusal(Object e) {
  final m = RegExp(r'message: ([^,}]+)').firstMatch(e.toString());
  final text = (m?.group(1) ?? '').trim();
  return text.isEmpty ? 'Could not delete that Bazm.' : text;
}
