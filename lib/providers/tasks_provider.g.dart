// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tasks_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$openTasksHash() => r'34a7936775ba96b0216c48f7db1894b69a8e39a4';

/// Open tasks, overdue first then by due date. Drives the dashboard card.
///
/// Copied from [openTasks].
@ProviderFor(openTasks)
final openTasksProvider = AutoDisposeFutureProvider<List<Task>>.internal(
  openTasks,
  name: r'openTasksProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$openTasksHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef OpenTasksRef = AutoDisposeFutureProviderRef<List<Task>>;
String _$tasksNotifierHash() => r'49e6da183c0594489b76cf11639a6ff25754d634';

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
///
/// Copied from [TasksNotifier].
@ProviderFor(TasksNotifier)
final tasksNotifierProvider =
    AutoDisposeAsyncNotifierProvider<TasksNotifier, List<Task>>.internal(
  TasksNotifier.new,
  name: r'tasksNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$tasksNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$TasksNotifier = AutoDisposeAsyncNotifier<List<Task>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
