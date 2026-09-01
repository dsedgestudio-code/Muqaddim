/// Maps to the `pockets` table.
///
/// `circle_id` is a geographic grouping ONLY. It does not give the Circle
/// In-Charge any authority over the pocket — pockets belong to the Bazm
/// In-Charge. See CLAUDE.md rules 17 and 29.
///
/// Read this from `pockets_view`, not the `pockets` table. The view supplies
/// both display-only fields that no single table can:
///
///  * [circleName] — flat `circle_name` from the view's join on circles.
///  * [memberCount] — a live count of active pocket members. There is no
///    `pockets.member_count` column; without the view this is always 0, which
///    matters because the Circle In-Charge's read-only pocket view is exactly
///    name + member count (CLAUDE.md rule 17).
///
/// [fromJson] still accepts the nested `circles: {name: ...}` shape, so a
/// direct `pockets` query with `select('*, circles(name)')` also parses — the
/// count is simply 0 there.
class Pocket {
  final String id;
  final String circleId;
  final String circleName;    // joined for display
  final String name;
  final String? description;
  final int memberCount;      // joined for display
  /// Soft delete. A retired pocket keeps its members, programs and attendance;
  /// it just leaves the lists. Nazim only, via `set_pocket_active()` — the
  /// column is not client-writable, so the Bazm In-Charge can rename a pocket
  /// but not retire one.
  final bool isActive;
  final DateTime createdAt;

  const Pocket({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.name,
    this.description,
    this.memberCount = 0,
    this.isActive = true,
    required this.createdAt,
  });

  factory Pocket.fromJson(Map<String, dynamic> json) => Pocket(
    id:          json['id'] as String,
    circleId:    json['circle_id'] as String,
    // Flat column from pockets_view; falls back to the nested PostgREST embed.
    circleName:  json['circle_name'] as String?
                 ?? (json['circles'] as Map?)?['name'] as String?
                 ?? '',
    name:        json['name'] as String,
    description: json['description'] as String?,
    memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
    // Defaults to true: a row read before the column existed is active.
    isActive:    (json['is_active'] as bool?) ?? true,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );
}
