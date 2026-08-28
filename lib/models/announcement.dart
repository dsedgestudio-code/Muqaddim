/// Maps to the `announcements` table.
///
/// [target] and [targetId] decide who sees this, and the decision is made by
/// the database, not here — `ann_select_targeted` filters on them, so a client
/// never receives an announcement aimed elsewhere:
///
///   'all'          → everyone signed in
///   'circle'       → target_id must match the reader's circle
///   'pocket'       → target_id must match the reader's pocket
///   'roofka_only'  → any in-charge or department holder
///
/// Nazim always sees every announcement, and is the only role that may post.
class Announcement {
  final String id;
  final String postedBy;
  final String postedByName;
  final String title;
  final String content;
  final String target;    // 'all' | 'circle' | 'pocket' | 'roofka_only'
  final String? targetId;
  final bool isActive;
  final DateTime createdAt;

  const Announcement({
    required this.id,
    required this.postedBy,
    required this.postedByName,
    required this.title,
    required this.content,
    required this.target,
    this.targetId,
    required this.isActive,
    required this.createdAt,
  });

  bool get isOrgWide     => target == 'all';
  bool get isRoofkaOnly  => target == 'roofka_only';

  /// A scoped announcement without a target_id would reach nobody — surface it
  /// in the compose screen rather than letting it post silently.
  bool get needsTargetId =>
      (target == 'circle' || target == 'pocket') && targetId == null;

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
    id:           json['id'] as String,
    postedBy:     json['posted_by'] as String,
    postedByName: (json['profiles'] as Map?)?['full_name'] as String?
                  ?? json['posted_by_name'] as String? ?? '',
    title:        json['title'] as String,
    content:      json['content'] as String,
    target:       json['target'] as String,
    targetId:     json['target_id'] as String?,
    isActive:     (json['is_active'] as bool?) ?? true,
    createdAt:    DateTime.parse(json['created_at'] as String),
  );

  /// `posted_by` must equal the caller's uid — `ann_write_nazim` requires it.
  Map<String, dynamic> toJson() => {
    'posted_by': postedBy,
    'title':     title,
    'content':   content,
    'target':    target,
    'target_id': targetId,
    'is_active': isActive,
  };
}
