import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import '../models/task.dart';

part 'tasks_provider.g.dart';

/// Tasks visible to the caller.
///
/// ⚠️ THE EMBED NEEDS A DISAMBIGUATING HINT.
/// `tasks` has TWO foreign keys to `profiles` — `created_by` and `assigned_to`.
/// A bare `profiles(full_name)`, as BUILD_03 shows elsewhere, is ambiguous and
/// PostgREST rejects the whole request:
///
///     PGRST201 — Could not embed because more than one relationship was found
///
/// Naming the constraint resolves it, and the `assignee:` alias is what
/// [Task.fromJson] reads.
///
/// Visibility (own / assigned / scope / Nazim) is decided by `tasks_select`,
/// not here.
@riverpod
class TasksNotifier extends _$TasksNotifier {
  static const _select =
      '*, assignee:profiles!tasks_assigned_to_fkey(full_name)';

  @override
  Future<List<Task>> build() async {
    final data = await supabase
        .from('tasks')
        .select(_select)
        .order('is_completed')
        .order('due_date', nullsFirst: false);
    return (data as List)
        .map((e) => Task.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// `created_by` must be the caller's own id — `tasks_insert` requires it, so
  /// a task cannot be created in someone else's name.
  Future<void> add({
    required String createdBy,
    required String title,
    String? description,
    String? assignedTo,
    DateTime? dueDate,
    String scope = 'personal',
    /// WHICH circle, pocket or bazm. REQUIRED by the database for those
    /// three scopes and forbidden for the other two — see
    /// `tasks_scope_needs_id` (patch 138). Passing none for a circle task
    /// used to be normal and reached nobody; now it is refused.
    String? scopeId,
  }) async {
    await supabase.from('tasks').insert({
      'created_by': createdBy,
      'title': title,
      'description': description,
      'assigned_to': assignedTo,
      'due_date': dueDate?.toIso8601String().split('T').first,
      'scope': scope,
      'scope_id': scopeId,
    });
    ref.invalidateSelf();
  }

  /// Toggle completion. `completed_at` is cleared when reopening so a reopened
  /// task never carries a stale completion timestamp.
  Future<void> setCompleted(String id, bool isCompleted) async {
    await supabase.from('tasks').update({
      'is_completed': isCompleted,
      'completed_at': isCompleted ? DateTime.now().toIso8601String() : null,
    }).eq('id', id);
    ref.invalidateSelf();
  }

  Future<void> updateTask(String id, Map<String, dynamic> patch) async {
    await supabase.from('tasks').update(patch).eq('id', id);
    ref.invalidateSelf();
  }

  /// Creator or Nazim only — `tasks_delete`.
  Future<void> deleteTask(String id) async {
    await supabase.from('tasks').delete().eq('id', id);
    ref.invalidateSelf();
  }
}

/// Open tasks, overdue first then by due date. Drives the dashboard card.
@riverpod
Future<List<Task>> openTasks(OpenTasksRef ref) async {
  final all = await ref.watch(tasksNotifierProvider.future);
  final open = all.where((t) => !t.isCompleted).toList()
    ..sort((a, b) {
      if (a.isOverdue != b.isOverdue) return a.isOverdue ? -1 : 1;
      // ⚠️ BOTH-NULL MUST RETURN 0. It used to fall through to `return 1`,
      // which says "a after b" AND "b after a" for the same pair — an
      // inconsistent comparator. `List.sort` is an introsort and may order
      // those elements arbitrarily. Most personal tasks have no due date, so
      // this was the common case rather than an edge one.
      if (a.dueDate == null && b.dueDate == null) return 0;
      if (a.dueDate == null) return 1;
      if (b.dueDate == null) return -1;
      return a.dueDate!.compareTo(b.dueDate!);
    });
  return open;
}
