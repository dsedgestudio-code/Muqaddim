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

  /// The pocket's own picture (patch 126), written only through
  /// `set_pocket_avatar()` by this pocket's own In-Charge. NULL means the
  /// pocket's monogram — never the In-Charge's face. See [Circle.avatarUrl].
  ///
  /// ⚠️ IT COMES THROUGH `pockets_view`, WHICH NAMES ITS COLUMNS. Unlike
  /// `circles`, which every screen reads with `select('*')`, pockets go
  /// through a view with an explicit column list — 126 §3a rewrote it to
  /// append this one. Without that the field would be null forever with no
  /// error anywhere.
  final String? avatarUrl;

  /// WHO RUNS IT (patch 130). Distinct from [circleId], which is WHERE IT
  /// IS — geography, granting the Circle In-Charge no authority.
  ///
  /// ⚠️ NULLABLE, AND NULL IS A REAL STATE: a pocket created before it was
  /// placed under a Bazm. Every Bazm-scoped policy keys on this, so a null
  /// here means no Bazm In-Charge can see the pocket at all.
  final String? bazmId;

  /// Joined for display from `pockets_view` (patch 135).
  final String? bazmName;

  const Pocket({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.name,
    this.description,
    this.memberCount = 0,
    this.isActive = true,
    this.avatarUrl,
    this.bazmId,
    this.bazmName,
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
    avatarUrl:   json['avatar_url'] as String?,
    bazmId:      json['bazm_id'] as String?,
    bazmName:    json['bazm_name'] as String?,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );
}
