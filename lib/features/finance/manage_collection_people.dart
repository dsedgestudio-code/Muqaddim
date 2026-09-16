import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/circle.dart';
import '../../providers/circles_provider.dart';
import '../../providers/collection_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// The two CRUD screens behind the Collection tab, in one file because they are
/// the same screen with different fields.
///
/// Neither offers DELETE. A Muawein with two years of Aanat behind them, or a
/// member with a filled Zaati grid, cascades that history away — and last
/// year's collection rate would silently change. Retiring keeps the past and
/// removes them from this year's roster, which is what "they stopped
/// collecting" actually means.

/// Muawineen: name, circle, what they collect.
class ManageMuawineenScreen extends ConsumerWidget {
  const ManageMuawineenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final peopleAsync = ref.watch(allMuawineenProvider);
    final circles = ref.watch(circlesNotifierProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: const AppHeader(title: 'Muawineen'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref, circles),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add Muawein'),
      ),
      body: peopleAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(allMuawineenProvider)),
        data: (people) {
          if (people.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No Muawineen yet',
              subtitle: 'Add the people who collect Aanat, circle by circle.',
            );
          }

          final active = people.where((m) => m.isActive).toList();
          final retired = people.where((m) => !m.isActive).toList();

          return ListView(
            padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
            children: [
              for (final m in active)
                AppCard(
                  title: m.name,
                  subtitle: '${m.circleName}  ·  ${_typeLabel(m.type)}',
                  trailing: Switch(
                    value: true,
                    onChanged: (_) => _setActive(context, ref, m, false),
                  ),
                ),
              if (retired.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceLarge, spaceScreen, spaceSmall),
                  child: Text(
                    'RETIRED — their past Aanat is kept and still counts in '
                    'the months it was collected.',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
                ),
                for (final m in retired)
                  AppCard(
                    title: m.name,
                    subtitle: '${m.circleName}  ·  Retired',
                    trailing: Switch(
                      value: false,
                      onChanged: (_) => _setActive(context, ref, m, true),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _typeLabel(String type) => switch (type) {
        'aanat' => 'Aanat',
        'fund' => 'Fund',
        _ => 'Aanat & Fund',
      };

  Future<void> _setActive(
      BuildContext context, WidgetRef ref, Muawein m, bool active) async {
    // ⚠️ A SWITCH RETIRES SOMEBODY ON THE TOUCH THAT MOVES IT. Retiring a
    // collector takes them off the list Finance assigns collections to, and
    // there is no second step between the finger and that. The owner's
    // instruction after a rank was changed the same way: ask anywhere a
    // decision is made.
    //
    // Restoring is not `danger` — it is the one direction here that gives
    // something back.
    if (!await confirm(
      context,
      title: active ? 'Bring m.name back?' : 'Retire m.name?',
      body: active
          ? 'They can be given collections again.'
          : 'They stay on the record and stop being given collections. You '
              'can bring them back at any time.',
      verb: active ? 'Bring back' : 'Retire',
      danger: !active,
    )) {
      return;
    }
    if (!context.mounted) return;

    try {
      await ref
          .read(collectionActionsProvider.notifier)
          .setMuaweinActive(m.id, active);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not update that.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _add(
      BuildContext context, WidgetRef ref, List<Circle> circles) async {
    if (circles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Create a circle first — a Muawein belongs to one.'),
      ));
      return;
    }

    final result =
        await showModalBottomSheet<({String name, String circleId, String type})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _MuaweinSheet(circles: circles),
    );
    if (result == null || !context.mounted) return;

    try {
      await ref.read(collectionActionsProvider.notifier).addMuawein(
            name: result.name,
            circleId: result.circleId,
            type: result.type,
          );
    } catch (e) {
      if (!context.mounted) return;
      // UNIQUE (roofka_id, name) — the same person added twice.
      final dup = e.toString().contains('23505');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(dup
            ? 'A Muawein with that name already exists.'
            : 'Could not add them.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _MuaweinSheet extends StatefulWidget {
  final List<Circle> circles;
  const _MuaweinSheet({required this.circles});

  @override
  State<_MuaweinSheet> createState() => _MuaweinSheetState();
}

class _MuaweinSheetState extends State<_MuaweinSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  late String _circleId = widget.circles.first.id;
  String _type = 'aanat';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('New Muawein', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Enter their name' : null,
            ),
            const SizedBox(height: spaceStandard),
            DropdownButtonFormField<String>(
              initialValue: _circleId,
              decoration: const InputDecoration(labelText: 'Circle'),
              items: [
                for (final c in widget.circles)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _circleId = v ?? _circleId),
            ),
            const SizedBox(height: spaceStandard),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Collects'),
              items: const [
                DropdownMenuItem(value: 'aanat', child: Text('Aanat')),
                DropdownMenuItem(value: 'fund', child: Text('Fund')),
                DropdownMenuItem(value: 'both', child: Text('Aanat & Fund')),
              ],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Add',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                Navigator.of(context).pop((
                  name: _name.text.trim(),
                  circleId: _circleId,
                  type: _type,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Zaati Aanat members: name and whether they are Rufaqa or Karkunan.
class ManageFinanceMembersScreen extends ConsumerWidget {
  const ManageFinanceMembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(allFinanceMembersProvider);

    return Scaffold(
      appBar: const AppHeader(title: 'Zaati Aanat Members'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add Member'),
      ),
      body: membersAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(allFinanceMembersProvider)),
        data: (members) {
          if (members.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No members yet',
              subtitle:
                  'Add the Rufaqa and Karkunan who contribute Zaati Aanat.',
            );
          }

          final active = members.where((m) => m.isActive).toList();
          final retired = members.where((m) => !m.isActive).toList();

          return ListView(
            padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
            children: [
              for (final m in active)
                AppCard(
                  title: m.name,
                  subtitle: m.isRufaqa ? 'Rufaqa' : 'Karkunan',
                  trailing: Switch(
                    value: true,
                    onChanged: (_) => _setActive(context, ref, m.id, false),
                  ),
                ),
              if (retired.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceLarge, spaceScreen, spaceSmall),
                  child: Text(
                    'RETIRED — their past contributions are kept.',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
                ),
                for (final m in retired)
                  AppCard(
                    title: m.name,
                    subtitle: '${m.isRufaqa ? "Rufaqa" : "Karkunan"}  ·  Retired',
                    trailing: Switch(
                      value: false,
                      onChanged: (_) => _setActive(context, ref, m.id, true),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _setActive(
      BuildContext context, WidgetRef ref, String id, bool active) async {
    // ⚠️ A SWITCH RETIRES SOMEBODY ON THE TOUCH THAT MOVES IT. Retiring a
    // collector takes them off the list Finance assigns collections to, and
    // there is no second step between the finger and that. The owner's
    // instruction after a rank was changed the same way: ask anywhere a
    // decision is made.
    //
    // Restoring is not `danger` — it is the one direction here that gives
    // something back.
    if (!await confirm(
      context,
      title: active ? 'Bring this person back?' : 'Retire this person?',
      body: active
          ? 'They can be given collections again.'
          : 'They stay on the record and stop being given collections. You '
              'can bring them back at any time.',
      verb: active ? 'Bring back' : 'Retire',
      danger: !active,
    )) {
      return;
    }
    if (!context.mounted) return;

    try {
      await ref
          .read(collectionActionsProvider.notifier)
          .setFinanceMemberActive(id, active);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not update that.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<({String name, String type})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _MemberSheet(),
    );
    if (result == null || !context.mounted) return;

    try {
      await ref.read(collectionActionsProvider.notifier).addFinanceMember(
            name: result.name,
            memberType: result.type,
          );
    } catch (e) {
      if (!context.mounted) return;
      final dup = e.toString().contains('23505');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(dup
            ? 'A member with that name already exists.'
            : 'Could not add them.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _MemberSheet extends StatefulWidget {
  const _MemberSheet();

  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  String _type = 'rufaqa';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('New member', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Enter their name' : null,
            ),
            const SizedBox(height: spaceStandard),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(value: 'rufaqa', child: Text('Rufaqa')),
                DropdownMenuItem(value: 'karkunan', child: Text('Karkunan')),
              ],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Add',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                Navigator.of(context).pop((
                  name: _name.text.trim(),
                  type: _type,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}
