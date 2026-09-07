/// One row of any of the three leaderboards — circle, pocket, or member.
///
/// ⚠️ THE KEYS ARE `rank_position` AND `prev_rank_position`, NOT `position`.
/// `position` is a reserved word and a built-in Postgres function; patch 107
/// exists because that name was used once and every row read null, which
/// `?? 0` turned into rank 0 on a board nobody could tell was broken.
///
/// There is no points field and there must never be one. Rule 21 is enforced
/// in the RETURNS TABLE of the three leaderboard RPCs (`leaderboard_circles`,
/// `leaderboard_pockets`, `leaderboard_members` in 118), and this class is
/// the second wall: a points value that somehow arrived would have nowhere
/// to land.
class LeaderboardStanding {
  /// Shared rank — two circles on the same score show the same number.
  ///
  /// ⚠️ NULL WHENEVER `isRanked` IS FALSE, REGARDLESS OF WHAT THE RPC SENT.
  /// Spec §4: a below-floor circle "appears below the board as building,
  /// rather than being given a misleading position." `rank_position` on an
  /// unranked row is a `RANK()` window-function artefact — a real integer,
  /// just not a meaningful one — and it has shown up live as `1` on an
  /// unranked circle. Forcing it to null here means a widget CANNOT render a
  /// rank for a building circle even if it forgets to check `isRanked` first
  /// — the same enforcement style as rule 21 (points made unrepresentable in
  /// the RETURNS TABLE) and this file's own `is_ranked` fallback below:
  /// unrepresentable beats "the caller is supposed to remember."
  final int? rankPosition;

  /// Where this row sat at the previous reveal, or null if it is new.
  ///
  /// ⚠️ TWO DIFFERENT MEANINGS DEPENDING ON THE BOARD.
  ///
  /// On the circle and pocket boards this comes from the sealed snapshot:
  /// null genuinely means "first tracked period — no previous position to
  /// show." On the MEMBER board it is `NULL::int` hardcoded on every row,
  /// forever — that board reads live off `member_engagement` rather than a
  /// snapshot (a member's streak changes the moment attendance is marked, and
  /// sealing it behind a snapshot would hide a number they can already see on
  /// their own dashboard), so there is no previous reveal to compare against.
  /// A climb / "NEW" indicator built naively on "is this null" would mark
  /// every member a permanent debut.
  final int? prevRankPosition;

  final String entityId;
  final String displayName;

  /// The In-Charge's photo on a circle or pocket row; the member's own on a
  /// member row. Null is normal and renders as initials.
  final String? avatarUrl;

  /// Populated on the member board only. Circles and pockets hardcode 0 —
  /// there is no single streak for a whole circle.
  final int streak;

  /// Share of members with a live streak, 0–1, on the circle and pocket
  /// boards — a rate, not a score, so showing it does not breach rule 21.
  ///
  /// ⚠️ ON THE MEMBER BOARD THIS IS NOW A REAL MEASUREMENT — patch 166. It
  /// used to be `0::numeric` hardcoded on every row, indistinguishable from
  /// "measured 0%", and this comment said so and warned against building any
  /// UI on it. It is now his **prayer rate**: prayers prayed on time this
  /// period over prayers possible. That is exactly what consistency means for
  /// a person, and it is safe to render.
  final double consistency;

  /// False for a circle below the three-member floor: shown as building,
  /// below the board, rather than given a misleading position. Always true
  /// on the member board.
  final bool isRanked;

  /// The caller's own circle, pocket, or self.
  final bool isMine;

  /// Prayers prayed on time this period. Member board only; null elsewhere.
  ///
  /// Qaza is deliberately absent from this count — it is a record of a prayer
  /// made up late, not a credit. See patch 166.
  final int? prayers;

  /// The member score this position was computed from — `attendance rate +
  /// 3 x prayer rate`. Member board only; null on circles and pockets, which
  /// carry a sealed snapshot rank instead.
  final double? score;

  const LeaderboardStanding({
    required this.rankPosition,
    required this.prevRankPosition,
    required this.entityId,
    required this.displayName,
    required this.avatarUrl,
    required this.streak,
    required this.consistency,
    required this.isRanked,
    required this.isMine,
    this.prayers,
    this.score,
  });

  factory LeaderboardStanding.fromJson(Map<String, dynamic> json) {
    // `is_ranked` is NOT NULL in the SQL, so null should never arrive. If it
    // ever does, default to false (unranked/"building"), not true: a
    // wrongly-ranked row at whatever rank_position came with it is exactly
    // the silent-wrong-data shape this task exists to prevent, and "building"
    // is a state a reader can see and question.
    final isRanked = (json['is_ranked'] as bool?) ?? false;
    return LeaderboardStanding(
      // Forced to null for an unranked row REGARDLESS of what `rank_position`
      // the RPC sent — see the field's doc comment. A below-floor circle must
      // never carry a renderable position, live or not.
      rankPosition:
          isRanked ? (json['rank_position'] as num?)?.toInt() ?? 0 : null,
      prevRankPosition: (json['prev_rank_position'] as num?)?.toInt(),
      entityId: json['entity_id'] as String? ?? '',
      displayName: json['display_name'] as String? ?? 'Unknown',
      avatarUrl: json['avatar_url'] as String?,
      streak: (json['streak'] as num?)?.toInt() ?? 0,
      consistency: _numeric(json['consistency']),
      isRanked: isRanked,
      isMine: (json['is_mine'] as bool?) ?? false,
      prayers: (json['prayers'] as num?)?.toInt(),
      score: json['score'] == null ? null : _numeric(json['score']),
    );
  }
}

/// `consistency` is declared NUMERIC in 118. PostgREST sends NUMERIC as a
/// JSON String, not a number, to avoid the precision loss a JSON double
/// would cause — see `budget.dart`'s `_num` for the same pattern on a money
/// column. A naive `(json['consistency'] as num?)?.toDouble()` throws the
/// first time the client hands back a String instead of quietly returning
/// null, which would be worse: a CastError on every row of a real board
/// rather than a value merely worth documenting.
// ponytail: a malformed numeric silently reads as 0, which is
// indistinguishable from the member board's deliberate hardcoded 0.
// Acceptable because consistency is display-only — ranking comes from the
// SQL, so a bad parse shows a wrong badge, never a wrong position. If this
// ever needs diagnosing, log or assert here rather than widening the type.
double _numeric(Object? v) => switch (v) {
      num n => n.toDouble(),
      String s => double.tryParse(s) ?? 0,
      _ => 0,
    };
