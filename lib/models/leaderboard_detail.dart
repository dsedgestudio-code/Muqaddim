/// The breakdown behind one circle's or pocket's place on the board — what
/// `leaderboard_standing_detail()` (patch 125) returns.
///
/// ⚠️ THERE IS NO SCORE FIELD AND THERE MUST NEVER BE ONE. Rule 21, enforced
/// in three places: the composite score is absent from `leaderboard_standings`
/// entirely, absent from this RPC's `RETURNS TABLE`, and has no home here.
/// `programsHeld`, `attendances` and `activeMembers` are activity counts — the
/// same class of figure as `consistency`, which every board has returned since
/// 118. A reader may see what a circle DID; the number those inputs multiply
/// out to stays private.
///
/// ⚠️ THESE ARE THE SEALED FIGURES, NOT LIVE ONES. They are written into the
/// snapshot in the same INSERT that fixes the rank, so the breakdown always
/// explains the rank shown above it rather than drifting away from it over the
/// ten days a board is sealed. A circle that held three more programmes since
/// the reveal still shows the count it was ranked on — that is correct, and
/// "the numbers look stale" is not a bug report about this class.
class LeaderboardDetail {
  /// Repeated from the standing so the sheet can prove it is describing the
  /// same row the reader tapped. If this ever disagrees with the podium, the
  /// snapshot moved between the board read and the detail read — a real
  /// reveal, not a defect.
  final int rankPosition;

  final int programsHeld;
  final int attendances;

  /// Members still on the roster when the snapshot sealed — the headcount the
  /// three-member ranking floor is judged on, NOT the pro-rata
  /// `effective_members` the score divides by. Showing the pro-rata figure
  /// would put "4.7 members" in front of a reader.
  final int activeMembers;

  /// Share of members with a live streak, 0–1.
  final double consistency;

  final bool isRanked;
  final int seasonYear;
  final int periodIndex;

  const LeaderboardDetail({
    required this.rankPosition,
    required this.programsHeld,
    required this.attendances,
    required this.activeMembers,
    required this.consistency,
    required this.isRanked,
    required this.seasonYear,
    required this.periodIndex,
  });

  /// Average turnout per programme — derived here rather than stored, because
  /// it is the two counts divided and a stored copy could disagree with them.
  ///
  /// Zero programmes gives zero, not a division by infinity: a circle that has
  /// held nothing has no average to show, and the sheet omits the line rather
  /// than printing "0.0 per programme" as though that were a measurement.
  double get attendancePerProgram =>
      programsHeld == 0 ? 0 : attendances / programsHeld;

  /// True when there is nothing worth explaining. Pre-125 snapshots carry
  /// zeros (the columns did not exist when they sealed) and so does a circle
  /// that genuinely held nothing — the sheet treats both the same way, because
  /// to a reader they are the same: there is no story here yet.
  bool get isEmpty => programsHeld == 0 && attendances == 0;

  factory LeaderboardDetail.fromJson(Map<String, dynamic> json) =>
      LeaderboardDetail(
        rankPosition: (json['rank_position'] as num?)?.toInt() ?? 0,
        programsHeld: (json['programs_held'] as num?)?.toInt() ?? 0,
        attendances: (json['attendances'] as num?)?.toInt() ?? 0,
        activeMembers: (json['active_members'] as num?)?.toInt() ?? 0,
        // `consistency` is NUMERIC in 118, and PostgREST sends NUMERIC as a
        // JSON String to avoid the precision loss a double would cause — the
        // same handling `LeaderboardStanding` documents. A naive
        // `as num` cast throws on the first real row.
        consistency: switch (json['consistency']) {
          num n => n.toDouble(),
          String s => double.tryParse(s) ?? 0,
          _ => 0,
        },
        isRanked: (json['is_ranked'] as bool?) ?? false,
        seasonYear: (json['season_year'] as num?)?.toInt() ?? 0,
        periodIndex: (json['period_index'] as num?)?.toInt() ?? 0,
      );
}
