/// Maps to the `achievements` table — the catalogue of earnable achievements.
///
/// [isMajor] drives which celebration plays, and CLAUDE.md rule 8 says only one
/// animation runs at a time, so these queue rather than overlap:
///   * true  → full-screen overlay with the radiating pattern
///             (assets/lottie/leaderboard_champion.json)
///   * false → banner sliding in from the top for 3s
///             (assets/lottie/achievement_badge.json)
///
/// The catalogue is read-only to clients; rows are seeded via SQL. Awards live
/// in `member_achievements`, where `member_ach_insert_staff` blocks
/// self-awarding — staff cannot grant achievements to themselves.
class Achievement {
  final String id;
  final String code;
  final String name;
  final String? description;
  final String? icon;
  final int points;
  final bool isMajor;        // TRUE = full-screen overlay; FALSE = banner

  /// Which track it came from: `belonging`, `programme`, `prayer`, `library`
  /// or `standing`. Grouping by this is what stops the Honours screen being one
  /// flat list where a ceremonial title sits in the same row style as a
  /// participation sticker — which devalues the title and inflates the sticker.
  final String category;

  /// What the badge is FOR — `engagement`, `knowledge` or `character`.
  ///
  /// Three different jobs, not three volumes of one voice: come back tomorrow,
  /// then learn something, then be told who you became. The wording follows
  /// from the job.
  final String phase;

  /// Hidden until earned.
  ///
  /// Only the genuine surprises. Locked EARNED badges stay visible on purpose —
  /// "three more to Ten Strong" is the whole engine, and a ladder nobody can
  /// see is a ladder nobody climbs.
  final bool isSecret;

  const Achievement({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.icon,
    required this.points,
    required this.isMajor,
    this.category = 'programme',
    this.phase = 'engagement',
    this.isSecret = false,
  });

  /// Conferred rather than earned — a rank in the organisation, not a score in
  /// the app. You do not collect being Nazim; you hold it.
  bool get isStanding => category == 'standing';

  /// Given for arriving rather than achieving.
  bool get isBelonging => category == 'belonging';

  /// Which Lottie file celebrates this achievement.
  String get lottieAsset => isMajor
      ? 'assets/lottie/leaderboard_champion.json'
      : 'assets/lottie/achievement_badge.json';

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
    id:          json['id'] as String,
    code:        json['code'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    icon:        json['icon'] as String?,
    points:      (json['points'] as num?)?.toInt() ?? 0,
    isMajor:     (json['is_major'] as bool?) ?? false,
    // Defaulted rather than cast: a client running against a database where
    // 99z or 101 has not been applied reads every badge as an ordinary
    // programme badge instead of throwing on a missing column.
    category:    json['category'] as String? ?? 'programme',
    phase:       json['phase'] as String? ?? 'engagement',
    isSecret:    (json['is_secret'] as bool?) ?? false,
  );
}
