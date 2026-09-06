/// One dated thing that happened to somebody in a year.
///
/// Comes out of `my_year_in_review().moments`, already sorted oldest-first by
/// the database — the slideshow walks the list as given rather than sorting a
/// second time in Dart, where the ordering could quietly disagree.
class YearMoment {
  /// `joined`, `first`, `achievement`, `medal` or `book`.
  final String kind;
  final DateTime on;
  final String label;

  /// 1, 2 or 3 — set only when [kind] is `medal`.
  final int? medal;

  const YearMoment({
    required this.kind,
    required this.on,
    required this.label,
    this.medal,
  });

  factory YearMoment.fromJson(Map<String, dynamic> j) => YearMoment(
        kind: j['kind'] as String? ?? '',
        on: DateTime.parse(j['on'] as String),
        label: j['label'] as String? ?? '',
        medal: (j['medal'] as num?)?.toInt(),
      );
}

/// A member's own year, assembled by `my_year_in_review()`.
///
/// ⚠️ THIS IS PRIVATE DATA AND THERE IS NO VERSION OF IT FOR ANYBODY ELSE. The
/// RPC behind it takes no profile argument — it reads `auth.uid()` — so there
/// is no way to construct another person's. It carries prayer counts, which
/// are private even from the Circle In-Charge, and it must never be rendered
/// on a screen somebody else can see.
class YearInReview {
  final int year;
  final DateTime joinedOn;
  final bool joinedThisYear;

  final int gatherings;
  final DateTime? firstGathering;
  final DateTime? lastGathering;

  /// 1–12, or null when nothing was attended.
  final int? busiestMonth;

  final int prayers;
  final int fajr;

  /// Distinct days with at least one prayer logged — a truer picture than the
  /// raw total, which five-a-day inflates.
  final int prayerDays;

  final int books;
  final int achievements;

  /// All-time longest run, not this year's. See the RPC's own note.
  final int bestStreak;

  /// Medal tier to how many times won, this year only.
  final Map<int, int> medals;

  final List<YearMoment> moments;

  const YearInReview({
    required this.year,
    required this.joinedOn,
    required this.joinedThisYear,
    required this.gatherings,
    this.firstGathering,
    this.lastGathering,
    this.busiestMonth,
    required this.prayers,
    required this.fajr,
    required this.prayerDays,
    required this.books,
    required this.achievements,
    required this.bestStreak,
    required this.medals,
    required this.moments,
  });

  static DateTime? _date(Object? v) =>
      v == null ? null : DateTime.parse(v as String);

  factory YearInReview.fromJson(Map<String, dynamic> j) => YearInReview(
        year: (j['year'] as num).toInt(),
        joinedOn: DateTime.parse(j['joined_on'] as String),
        joinedThisYear: j['joined_this_year'] as bool? ?? false,
        gatherings: (j['gatherings'] as num?)?.toInt() ?? 0,
        firstGathering: _date(j['first_gathering']),
        lastGathering: _date(j['last_gathering']),
        busiestMonth: (j['busiest_month'] as num?)?.toInt(),
        prayers: (j['prayers'] as num?)?.toInt() ?? 0,
        fajr: (j['fajr'] as num?)?.toInt() ?? 0,
        prayerDays: (j['prayer_days'] as num?)?.toInt() ?? 0,
        books: (j['books'] as num?)?.toInt() ?? 0,
        achievements: (j['achievements'] as num?)?.toInt() ?? 0,
        bestStreak: (j['best_streak'] as num?)?.toInt() ?? 0,
        medals: {
          for (final e in ((j['medals'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): (e.value as num).toInt(),
        },
        moments: [
          for (final m in ((j['moments'] as List?) ?? const []))
            YearMoment.fromJson(m as Map<String, dynamic>),
        ],
      );

  /// ⚠️ A YEAR WITH NOTHING IN IT IS A REAL OUTCOME. Somebody who joined in
  /// December and attended nothing has a true and empty story, and telling it
  /// to them with a ceremony is worse than not inviting them.
  /// `announce_year_in_review` already declines to notify these people; this
  /// is the second wall, for anyone who reaches the screen another way.
  bool get isEmpty =>
      gatherings == 0 && prayers == 0 && books == 0 && achievements == 0;
}
