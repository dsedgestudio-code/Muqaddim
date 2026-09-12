/// The office somebody has just been given, and the figures that describe it.
///
/// Comes out of `my_office_overview()` (patch 177), which reads `auth.uid()`
/// and takes no arguments — so there is no way to ask for somebody else's
/// office, the same shape as `my_year_in_review()`.
///
/// ⚠️ FIGURES, NOT SENTENCES. The RPC returns numbers and names; the words and
/// the chapters live in the widget, where the design language governs them.
/// That is also why [figures] is a loose map rather than six typed subclasses:
/// each office answers a different set of questions, and a class per office
/// would put the content model in two places and let them disagree.
class OfficeOverview {
  /// `nazim`, `nazim_ilaqa`, `circle_incharge`, `bazm_incharge`,
  /// `pocket_incharge`, `finance` or `library`.
  final String office;

  /// The circle, pocket, bazm or halqa the office is over. Null for the two
  /// department offices, which are over the whole branch.
  final String? scopeName;

  final String holderName;

  /// Who held it before. Null for the first holder of a new office, and null
  /// for anybody appointed before patch 176 started writing the audit row.
  final String? predecessorName;

  /// When the predecessor himself took it — null when he predates the audit
  /// trail, which is most people today.
  final DateTime? predecessorSince;

  final Map<String, Object?> figures;

  const OfficeOverview({
    required this.office,
    required this.scopeName,
    required this.holderName,
    required this.predecessorName,
    required this.predecessorSince,
    required this.figures,
  });

  factory OfficeOverview.fromJson(Map<String, dynamic> j) => OfficeOverview(
        office: j['office'] as String,
        scopeName: j['scope_name'] as String?,
        holderName: (j['holder_name'] as String?) ?? '',
        predecessorName: j['predecessor_name'] as String?,
        predecessorSince: j['predecessor_since'] == null
            ? null
            : DateTime.parse(j['predecessor_since'] as String),
        figures: Map<String, Object?>.from(
            (j['figures'] as Map?) ?? const <String, Object?>{}),
      );

  /// A figure, or null when this office does not carry it.
  ///
  /// ⚠️ NULL AND ZERO ARE DIFFERENT HERE. Null means the office has no such
  /// figure at all and its chapter is dropped; zero means the figure exists and
  /// is zero, which is worth saying — "nothing waiting" is useful to somebody
  /// starting. The owner's ruling: show it minus the history, not with noughts
  /// standing in for absent data.
  int? count(String key) {
    final v = figures[key];
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  String? text(String key) => figures[key]?.toString();

  /// ⚠️ MONEY IS NEVER AN `int`. Postgres `numeric` arrives as a string over
  /// PostgREST to keep its precision, and parsing it as an int silently drops
  /// the paisa on every balance the Nazim and Finance are shown.
  num? money(String key) {
    final v = figures[key];
    if (v == null) return null;
    if (v is num) return v;
    return num.tryParse(v.toString());
  }

  bool get hasPredecessor =>
      predecessorName != null && predecessorName!.trim().isNotEmpty;

  /// A stable name for "this person, in this office, over this thing" — what
  /// the gate remembers so the orientation fires once per appointment rather
  /// than once per person. Somebody moved from one circle to another is a new
  /// office and gets it again.
  String get signature => '$office:${scopeName ?? '-'}';
}
