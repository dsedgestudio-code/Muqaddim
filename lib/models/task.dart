/// Maps to the `tasks` table.
///
/// ⚠️ EMBEDDING THE ASSIGNEE NEEDS A DISAMBIGUATING HINT.
/// `tasks` has TWO foreign keys to `profiles` — `created_by` and `assigned_to`.
/// A bare `profiles(full_name)` embed is ambiguous and PostgREST rejects it
/// with PGRST201 ("more than one relationship was found"). Name the constraint
/// and alias the result:
///
///     select('*, assignee:profiles!tasks_assigned_to_fkey(full_name)')
///
/// [fromJson] reads the `assignee` alias first and falls back to a bare
/// `profiles` key, so either shape parses.
///
/// [scope] controls visibility through `tasks_select`: 'halqa' reaches everyone
/// signed in, while 'circle'/'pocket' reach people in the creator's circle or
/// pocket. Note the table has no `circle_id`/`pocket_id` of its own, so scope
/// is resolved via the creator — adding a `target_id` column, as
/// `announcements` has, would make that direct.
class Task {
  final String id;
  final String createdBy;
  final String? assignedTo;
  final String? assignedToName;
  final String title;
  final String? description;
  final DateTime? dueDate;
  final bool isCompleted;
  final DateTime? completedAt;
  final String scope; // personal | circle | pocket | bazm | org

  /// WHICH circle, pocket or bazm (patch 138). Null for personal and org,
  /// which name no entity.
  ///
  /// ⚠️ BEFORE THIS COLUMN THE AUDIENCE CAME FROM THE AUTHOR. `tasks_select`
  /// resolved a circle task as "people in the AUTHOR's circle" — and the
  /// Nazim has no circle, so a circle task they created reached nobody at
  /// all. It saved, it showed on their own list, and it went nowhere.
  final String? scopeId;
  final DateTime createdAt;

  const Task({
    required this.id,
    required this.createdBy,
    this.assignedTo,
    this.assignedToName,
    required this.title,
    this.description,
    this.dueDate,
    required this.isCompleted,
    this.completedAt,
    required this.scope,
    this.scopeId,
    required this.createdAt,
  });

  bool get isPersonal   => scope == 'personal';
  bool get isUnassigned => assignedTo == null;

  /// Display-only: an overdue badge is a UI cue, not an authorization decision,
  /// so the device clock is acceptable here.
  bool get isOverdue =>
    !isCompleted && dueDate != null && DateTime.now().isAfter(dueDate!);

  /// Due today or tomorrow and still open — drives the "soon" state.
  bool get isDueSoon {
    if (isCompleted || dueDate == null || isOverdue) return false;
    return dueDate!.difference(DateTime.now()).inDays <= 1;
  }

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id:             json['id'] as String,
    createdBy:      json['created_by'] as String,
    assignedTo:     json['assigned_to'] as String?,
    assignedToName: (json['assignee'] as Map?)?['full_name'] as String?
                    ?? (json['profiles'] as Map?)?['full_name'] as String?
                    ?? json['assigned_to_name'] as String?,
    title:          json['title'] as String,
    description:    json['description'] as String?,
    dueDate:        json['due_date'] != null
                    ? DateTime.parse(json['due_date'] as String) : null,
    isCompleted:    (json['is_completed'] as bool?) ?? false,
    completedAt:    json['completed_at'] != null
                    ? DateTime.parse(json['completed_at'] as String) : null,
    scope:          json['scope'] as String,
        scopeId: json['scope_id'] as String?,
    createdAt:      DateTime.parse(json['created_at'] as String),
  );

  /// `created_by` must equal the caller's uid — `tasks_insert` requires it, so
  /// a task cannot be created in someone else's name.
  Map<String, dynamic> toJson() => {
    'created_by':   createdBy,
    'assigned_to':  assignedTo,
    'title':        title,
    'description':  description,
    'due_date':     dueDate?.toIso8601String().split('T').first,
    'is_completed': isCompleted,
    'completed_at': completedAt?.toIso8601String(),
    'scope':        scope,
  };
}
