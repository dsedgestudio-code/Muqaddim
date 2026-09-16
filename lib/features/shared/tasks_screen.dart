import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/app_feedback.dart';
import '../../models/profile.dart';
import '../../models/task.dart';
import '../../providers/auth_provider.dart';
import '../../providers/bazms_provider.dart';
import '../../providers/circles_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/task_card.dart';

/// Tasks — BUILD_16 §4.
///
/// ⚠️ THE WHOLE FEATURE WAS BUILT AND UNREACHABLE. `tasks_provider.dart`, the
/// `tasks` table with its RLS, and `task_card.dart` all existed and were
/// imported by nothing at all. This is the screen they were waiting for.
///
/// Available to every in-charge role plus the Nazim, which is what BUILD_16
/// asks for ("Accessible from More tab for all in-charge roles"). A task's
/// SCOPE decides who else can see it, and RLS decides that — not this screen.
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

enum _Filter {
  mine('My tasks'),
  assigned('Assigned to others'),
  done('Completed');

  final String label;
  const _Filter(this.label);
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  _Filter _filter = _Filter.mine;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return const Scaffold(body: ShimmerList());

    final async = ref.watch(tasksNotifierProvider);

    return Scaffold(
      appBar: const AppHeader(title: 'Tasks'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(profile),
        icon: const Icon(Icons.add),
        label: const Text('New task'),
      ),
      body: async.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(tasksNotifierProvider)),
        data: (all) {
          final shown = all.where((t) => _matches(t, profile)).toList()
            ..sort(_byUrgency);

          // Overdue first and separated, because BUILD_16's one visual
          // requirement here is that an overdue task is unmissable.
          final overdue = shown.where((t) => t.isOverdue).toList();
          final rest = shown.where((t) => !t.isOverdue).toList();

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _filterBar(),

              if (shown.isEmpty)
                SizedBox(
                  height: 320,
                  child: EmptyState(
                    illustration: EmptyStateArt.tasks,
                    title: switch (_filter) {
                      _Filter.mine => 'Nothing on your list',
                      _Filter.assigned => 'You have not assigned anything',
                      _Filter.done => 'Nothing completed yet',
                    },
                    subtitle: _filter == _Filter.done
                        ? 'Finished tasks collect here.'
                        : 'Tap "New task" to add one.',
                  ),
                ),

              if (overdue.isNotEmpty) ...[
                SectionHeader(
                    title: 'Overdue  ·  ${overdue.length}', isAlert: true),
                for (final t in overdue) _row(t),
              ],

              if (rest.isNotEmpty) ...[
                if (overdue.isNotEmpty) const SectionHeader(title: 'Rest'),
                for (final t in rest) _row(t),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _row(Task t) => TaskCard(
        task: t,
        onToggle: (v) =>
            ref.read(tasksNotifierProvider.notifier).setCompleted(t.id, v),
      );

  Widget _filterBar() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(spaceScreen),
        child: Row(
          children: [
            for (final f in _Filter.values) ...[
              ChoiceChip(
                label: Text(f.label),
                selected: _filter == f,
                onSelected: (on) {
                  if (on) setState(() => _filter = f);
                },
              ),
              const SizedBox(width: spaceSmall),
            ],
          ],
        ),
      );

  /// "Mine" means assigned to me OR created by me and assigned to nobody —
  /// a task you wrote for yourself has no assignee, and dropping those would
  /// hide the most common kind.
  bool _matches(Task t, Profile me) => switch (_filter) {
        _Filter.done => t.isCompleted,
        _Filter.mine => !t.isCompleted &&
            (t.assignedTo == me.id ||
                (t.isUnassigned && t.createdBy == me.id)),
        _Filter.assigned => !t.isCompleted &&
            t.createdBy == me.id &&
            t.assignedTo != null &&
            t.assignedTo != me.id,
      };

  /// Overdue, then soonest due, then undated last. An undated task is not
  /// urgent by definition, so it must never sort above a dated one.
  static int _byUrgency(Task a, Task b) {
    final da = a.dueDate;
    final db = b.dueDate;
    if (da == null && db == null) return b.createdAt.compareTo(a.createdAt);
    if (da == null) return 1;
    if (db == null) return -1;
    return da.compareTo(db);
  }

  Future<void> _create(Profile me) async {
    final draft = await showModalBottomSheet<_TaskDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _TaskSheet(profile: me),
    );
    if (draft == null || !mounted) return;

    try {
      await ref.read(tasksNotifierProvider.notifier).add(
            createdBy: me.id,
            title: draft.title,
            description: draft.description,
            dueDate: draft.dueDate,
            scope: draft.scope,
            scopeId: draft.scopeId,
          );
      if (!mounted) return;
      AppFeedback.showSuccess(context, message: 'Task added.');
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context, message: 'Could not add that task.');
    }
  }
}

class _TaskDraft {
  final String title;
  final String? description;
  final DateTime? dueDate;
  final String scope;

  /// WHICH circle, pocket or bazm. Null for personal and org.
  final String? scopeId;

  const _TaskDraft({
    required this.title,
    required this.scope,
    this.scopeId,
    this.description,
    this.dueDate,
  });
}

/// What `tasks.scope_id` must hold for [scope], filed by [profile].
///
/// `id` is what to write; `mustChoose` means the person has to name it and
/// nothing can be filled in for them.
///
/// ⚠️ THE DATABASE REFUSES BOTH MISTAKES. Since patch 138
/// `tasks_scope_needs_id` requires an id for circle, pocket and bazm and
/// forbids one for personal and org, so getting this wrong is not a subtle
/// audience bug — it is a failed insert reported as "Could not add that
/// task".
///
/// An In-Charge has exactly one circle, pocket or Bazm, so asking them which
/// is a question with one answer. The Nazim has none of their own and every
/// one in range — which is precisely why "whole organisation" used to be the
/// only thing they could aim at.
({String? id, bool mustChoose}) taskTargetFor(Profile profile, String scope) {
  if (!const ['circle', 'pocket', 'bazm'].contains(scope)) {
    return (id: null, mustChoose: false);
  }
  final own = switch (scope) {
    'circle' => profile.circleId,
    'pocket' => profile.pocketId,
    _ => profile.bazmId,
  };
  // ⚠️ `own == null` RATHER THAN `isNazim`. A Circle In-Charge with no circle
  // yet would otherwise be handed a null id and a silent refusal; whoever has
  // no entity of their own must pick one, whatever their role.
  return own == null ? (id: null, mustChoose: true) : (id: own, mustChoose: false);
}

class _TaskSheet extends ConsumerStatefulWidget {
  final Profile profile;

  const _TaskSheet({required this.profile});

  @override
  ConsumerState<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends ConsumerState<_TaskSheet> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  DateTime? _due;
  String _scope = 'personal';

  /// WHICH entity, when the scope names one.
  ///
  /// ⚠️ REQUIRED BY THE DATABASE for circle, pocket and bazm scopes since
  /// patch 138, and forbidden for the other two. Before that column existed
  /// the audience was derived from the AUTHOR's own circle — so a circle
  /// task created by the Nazim, who has no circle, reached nobody at all.
  String? _scopeId;

  /// Only the scopes this role can actually write.
  ///
  /// `tasks_insert` decides for real; offering an option the database will
  /// refuse is a promise the app cannot keep.
  ///
  /// ⚠️ THE NAZIM PICKS THE ENTITY; EVERYONE ELSE GETS THEIR OWN. An
  /// In-Charge has exactly one circle, pocket or Bazm, so asking them which
  /// one is a question with a single answer. The Nazim has no entity of
  /// their own and every entity in range, which is the whole reason the
  /// old "whole organisation" was the only thing they could aim at.
  List<({String value, String label})> get _scopes => [
        (value: 'personal', label: 'Just me'),
        if (widget.profile.isCircleIncharge)
          (value: 'circle', label: 'My circle'),
        if (widget.profile.isPocketIncharge)
          (value: 'pocket', label: 'My pocket'),
        if (widget.profile.isBazmIncharge)
          (value: 'bazm', label: 'My Bazm'),
        if (widget.profile.isNazim) ...[
          (value: 'circle', label: 'One circle'),
          (value: 'bazm', label: 'One Bazm'),
          (value: 'pocket', label: 'One pocket'),
          (value: 'halqa', label: 'The whole halqa'),
        ],
      ];

  ({String? id, bool mustChoose}) get _target =>
      taskTargetFor(widget.profile, _scope);

  bool get _needsPicker => _target.mustChoose;

  /// Everything the current scope could be aimed at. Null while loading.
  ///
  /// All three lists are already ACTIVE-ONLY at the provider, which is the
  /// property that matters here: aiming work at a retired circle would file
  /// it where nobody is left to do it.
  List<({String id, String name})>? get _targets => switch (_scope) {
        'circle' => ref
            .watch(circlesNotifierProvider)
            .valueOrNull
            ?.map((c) => (id: c.id, name: c.name))
            .toList(),
        'pocket' => ref
            .watch(pocketsNotifierProvider)
            .valueOrNull
            ?.map((p) => (id: p.id, name: p.name))
            .toList(),
        'bazm' => ref
            .watch(bazmsNotifierProvider)
            .valueOrNull
            ?.map((b) => (id: b.id, name: b.name))
            .toList(),
        _ => null,
      };

  ({String label, String plural}) get _targetWords => switch (_scope) {
        'circle' => (label: 'Which circle', plural: 'circles'),
        'pocket' => (label: 'Which pocket', plural: 'pockets'),
        _ => (label: 'Which Bazm', plural: 'Bazms'),
      };

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.of(context).viewInsets.bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('New task', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _title,
              autofocus: true,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'A title is required' : null,
            ),
            const SizedBox(height: spaceSmall),
            TextFormField(
              controller: _description,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration:
                  const InputDecoration(labelText: 'Details (optional)'),
            ),
            const SizedBox(height: spaceStandard),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Due date (optional)',
                  prefixIcon: Icon(Icons.calendar_today, size: 18),
                ),
                child: Text(_due == null
                    ? 'No date'
                    : '${_due!.day}/${_due!.month}/${_due!.year}'),
              ),
            ),
            if (_scopes.length > 1) ...[
              const SizedBox(height: spaceStandard),
              DropdownButtonFormField<String>(
                initialValue: _scope,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Who sees it'),
                items: [
                  for (final s in _scopes)
                    DropdownMenuItem(value: s.value, child: Text(s.label)),
                ],
                onChanged: (v) => setState(() {
                  _scope = v ?? 'personal';
                  // ⚠️ RESET, ALWAYS. A stale id left over from a previous
                  // selection would aim the task at an entity of the wrong
                  // KIND — a pocket id on a circle task — which the CHECK
                  // does not catch, because it only asks whether an id is
                  // present.
                  _scopeId = _target.id;
                }),
              ),
            ],
            // ⚠️ ONLY THE NAZIM GETS THIS, and only for a scope that names
            // an entity. `_needsPicker` is the same condition the submit
            // guard below uses, so the field and the requirement cannot
            // drift apart into "required but never shown".
            if (_needsPicker) ...[
              const SizedBox(height: spaceStandard),
              Builder(builder: (_) {
                final targets = _targets;
                if (targets == null) {
                  return const LinearProgressIndicator(minHeight: 2);
                }
                // An empty list is not a failure — a fresh org has no
                // Bazms, and there is exactly one today. Saying so beats a
                // dropdown that opens onto nothing.
                if (targets.isEmpty) {
                  return Text(
                    'There are no ${_targetWords.plural} yet.',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: context.textSecondary),
                  );
                }
                return DropdownButtonFormField<String>(
                  initialValue: _scopeId,
                  isExpanded: true,
                  decoration:
                      InputDecoration(labelText: _targetWords.label),
                  items: [
                    for (final t in targets)
                      DropdownMenuItem(value: t.id, child: Text(t.name)),
                  ],
                  onChanged: (v) => setState(() => _scopeId = v),
                );
              }),
            ],
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Add task',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                // ⚠️ HERE RATHER THAN AS A FIELD VALIDATOR, because the
                // empty-list case shows no field to validate. Without it the
                // insert reaches `tasks_scope_needs_id` and comes back as
                // "Could not add that task" — true, and useless.
                if (_needsPicker && _scopeId == null) {
                  AppFeedback.showError(context,
                      message: 'Choose which one this task is for.');
                  return;
                }
                final d = _description.text.trim();
                Navigator.of(context).pop(_TaskDraft(
                  title: _title.text.trim(),
                  description: d.isEmpty ? null : d,
                  dueDate: _due,
                  scope: _scope,
                  scopeId: _scopeId ?? _target.id,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      // A task cannot be due before it exists.
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _due = picked);
  }
}
