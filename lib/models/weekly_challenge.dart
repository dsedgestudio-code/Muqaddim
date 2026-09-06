/// One week's challenge, with the reader's own progress against it.
///
/// ⚠️ THERE IS NO POINTS FIELD AND THERE MUST NEVER BE ONE. The table carried
/// a `reward_points` column from the day it was created; patch 142 dropped it
/// because rule 21 keeps points private "always, including from the person who
/// earned them". This class is the second wall, in the same style as
/// [LeaderboardStanding] and `LeaderboardDetail`: a points value that somehow
/// arrived from the database would have nowhere to land.
///
/// [progress] is the CALLER'S own attendance inside the week, counted by
/// `current_weekly_challenge()` rather than stored. Nobody sees anybody else's.
class WeeklyChallenge {
  final String id;
  final String title;
  final String? description;

  /// Programmes to attend inside the week. Always > 0 (`wc_target_positive`).
  final int target;

  final DateTime weekStart;
  final DateTime weekEnd;

  /// How many the reader has attended so far. Not clamped to [target] — a
  /// member who attended four against a target of two has done four, and the
  /// bar is what clamps, not the number.
  final int progress;

  final bool isComplete;

  const WeeklyChallenge({
    required this.id,
    required this.title,
    this.description,
    required this.target,
    required this.weekStart,
    required this.weekEnd,
    required this.progress,
    required this.isComplete,
  });

  factory WeeklyChallenge.fromJson(Map<String, dynamic> j) => WeeklyChallenge(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        description: j['description'] as String?,
        target: (j['target'] as num?)?.toInt() ?? 1,
        weekStart: DateTime.parse(j['week_start'] as String),
        weekEnd: DateTime.parse(j['week_end'] as String),
        progress: (j['progress'] as num?)?.toInt() ?? 0,
        // Recomputed rather than trusted: it comes from the same row as
        // `progress`, so a disagreement would mean the RPC changed under us —
        // and the honest answer is the one the numbers support.
        isComplete: ((j['progress'] as num?)?.toInt() ?? 0) >=
            ((j['target'] as num?)?.toInt() ?? 1),
      );

  /// 0.0–1.0 for a progress bar. Clamped, because attending more than the
  /// target is allowed and a bar past its own width is not.
  double get fraction =>
      target <= 0 ? 1 : (progress / target).clamp(0.0, 1.0);

  int get remaining => (target - progress).clamp(0, target);
}
