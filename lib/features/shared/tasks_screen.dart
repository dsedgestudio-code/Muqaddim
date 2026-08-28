import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/app_feedback.dart';
import '../../models/profile.dart';
import '../../models/task.dart';
import '../../providers/auth_provider.dart';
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

  const _TaskDraft({
    required this.title,
    required this.scope,
    this.description,
    this.dueDate,
  });
}

class _TaskSheet extends StatefulWidget {
  final Profile profile;

  const _TaskSheet({required this.profile});

  @override
  State<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<_TaskSheet> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  DateTime? _due;
  String _scope = 'personal';

  /// Only the scopes this role can actually write.
  ///
  /// `tasks_insert` decides for real; offering an option the database will
  /// refuse is a promise the app cannot keep.
  List<({String value, String label})> get _scopes => [
        (value: 'personal', label: 'Just me'),
        if (widget.profile.isCircleIncharge)
          (value: 'circle', label: 'My circle'),
        if (widget.profile.isPocketIncharge || widget.profile.isBazmIncharge)
          (value: 'pocket', label: 'Pocket'),
        if (widget.profile.isNazim)
          (value: 'org', label: 'Whole organisation'),
      ];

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
                onChanged: (v) => setState(() => _scope = v ?? 'personal'),
              ),
            ],
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Add task',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                final d = _description.text.trim();
                Navigator.of(context).pop(_TaskDraft(
                  title: _title.text.trim(),
                  description: d.isEmpty ? null : d,
                  dueDate: _due,
                  scope: _scope,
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
