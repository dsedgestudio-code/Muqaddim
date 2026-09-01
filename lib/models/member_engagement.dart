/// Maps to the `member_engagement` table — streaks and points for BOTH
/// profile-based and org_member-based entities, keyed by
/// (`entityType`, `entityId`).
///
/// That pairing is polymorphic and has no foreign key, which is why PostgREST
/// cannot embed it into `org_members` (PGRST200). `org_members_view` does the
/// join instead.
///
/// [neckiPoints] is PRIVATE (CLAUDE.md rule 21) — never render it publicly.
/// The leaderboard shows rank and streak only. `org_members_view` deliberately
/// omits the column, so points are only reachable by querying this table
/// directly.
///
/// Rows here are maintained solely by the `recalculate_engagement()` routine,
/// which runs SECURITY DEFINER from the attendance trigger. No client has a
/// write path except Nazim, so points cannot be self-inflated.
class MemberEngagement {
  final String id;
  final String entityType;   // 'profile' | 'org_member'
  final String entityId;
  final int streak;
  final int longestStreak;
  final DateTime? lastAttended;
  final int neckiPoints;     // private — never displayed publicly

  const MemberEngagement({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.streak,
    required this.longestStreak,
    this.lastAttended,
    required this.neckiPoints,
  });

  bool get isProfile   => entityType == 'profile';
  bool get isOrgMember => entityType == 'org_member';

  /// Whether the current streak is also the best ever recorded.
  bool get isAtPersonalBest => streak > 0 && streak >= longestStreak;

  /// Days since the last attended program; null if they never attended.
  int? get daysSinceLastAttended => lastAttended == null
      ? null
      : DateTime.now().difference(lastAttended!).inDays;

  factory MemberEngagement.fromJson(Map<String, dynamic> json) => MemberEngagement(
    id:            json['id'] as String,
    entityType:    json['entity_type'] as String,
    entityId:      json['entity_id'] as String,
    streak:        (json['streak'] as num?)?.toInt() ?? 0,
    longestStreak: (json['longest_streak'] as num?)?.toInt() ?? 0,
    lastAttended:  json['last_attended'] != null
                   ? DateTime.parse(json['last_attended'] as String) : null,
    neckiPoints:   (json['necki_points'] as num?)?.toInt() ?? 0,
  );

  // No toJson: this table is written only by recalculate_engagement().
}
