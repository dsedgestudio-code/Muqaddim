/// Maps to the `circles` table.
///
/// A circle groups members who have app accounts and self-registered via the
/// join-request flow. Pockets are grouped under a circle geographically only —
/// that relation grants the Circle In-Charge no authority over them.
/// [isActive] is the soft delete. A retired circle keeps every member, program
/// and Rudad it ever had — it simply stops appearing in lists and pickers.
/// There is no hard delete in the app: `pockets.circle_id` cascades, so a real
/// DELETE would take the circle's pockets, their members and the whole
/// attendance history with it. Only the Nazim may flip it, and only through
/// `set_circle_active()` — the column is not writable from any client.
class Circle {
  final String id;
  final String name;
  final String? description;
  final bool isActive;
  final DateTime createdAt;

  const Circle({
    required this.id,
    required this.name,
    this.description,
    this.isActive = true,
    required this.createdAt,
  });

  factory Circle.fromJson(Map<String, dynamic> json) => Circle(
    id:          json['id'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    // Defaults to true: a row read before the column existed is active.
    isActive:    (json['is_active'] as bool?) ?? true,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );
}
