/// Maps to the `ceremonial_titles` table.
///
/// Ceremonial titles are DISPLAY ONLY — they carry no system authority. A
/// member holding "Rawabit" gains no permission from it; authority comes solely
/// from `role` and the In-Charge flags on [Profile].
///
/// [isCustom] is false for the pre-defined titles seeded with the schema and
/// true for anything Nazim adds later.
///
/// Assignments live in `member_title_assignments`, which is polymorphic over
/// profiles and org_members via (entity_type, entity_id) — pocket members
/// without app accounts can hold titles too.
class CeremonialTitle {
  final String id;
  final String name;
  final String? description;
  final bool isCustom;
  final String? createdBy;
  final DateTime createdAt;

  const CeremonialTitle({
    required this.id,
    required this.name,
    this.description,
    required this.isCustom,
    this.createdBy,
    required this.createdAt,
  });

  /// Pre-defined titles ship with the schema and should not be edited.
  bool get isPredefined => !isCustom;

  factory CeremonialTitle.fromJson(Map<String, dynamic> json) => CeremonialTitle(
    id:          json['id'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    isCustom:    (json['is_custom'] as bool?) ?? false,
    createdBy:   json['created_by'] as String?,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'name':        name,
    'description': description,
    'is_custom':   isCustom,
    'created_by':  createdBy,
  };
}
