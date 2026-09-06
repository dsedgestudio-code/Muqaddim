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

  /// The circle's OWN picture — a monogram, a logo, whatever its In-Charge
  /// uploaded (patch 126). Written only through `set_circle_avatar()`, which
  /// refuses anyone who is not this circle's own In-Charge — the Nazim
  /// included, by the owner's decision.
  ///
  /// ⚠️ NULL MEANS THE CIRCLE'S MONOGRAM, NOT THE IN-CHARGE'S FACE. Until 126
  /// the leaderboard showed a circle wearing its In-Charge's photograph
  /// because a circle had no picture of its own. It does now, and a circle
  /// without one falls back to its own first letter — never to a person who
  /// may not hold the office next month.
  final String? avatarUrl;

  const Circle({
    required this.id,
    required this.name,
    this.description,
    this.isActive = true,
    this.avatarUrl,
    required this.createdAt,
  });

  factory Circle.fromJson(Map<String, dynamic> json) => Circle(
    id:          json['id'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    // Defaults to true: a row read before the column existed is active.
    isActive:    (json['is_active'] as bool?) ?? true,
    avatarUrl:   json['avatar_url'] as String?,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );
}
