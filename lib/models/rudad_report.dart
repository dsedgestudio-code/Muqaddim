/// Maps to the `rudad_reports` table.
///
/// This IS the reporting system — there is no separate generic reports table
/// (CLAUDE.md rule 28). One row is one Rudad for one scope for one month.
///
/// [canvasData] holds the filled Rudad form as JSONB, posted by the WebView
/// canvas in BUILD_13. The template itself is a fixed replica of the paper
/// form and must never be restructured (rule 24), so the keys in this map are
/// the form's own field names.
///
/// ── Reading this model ─────────────────────────────────────────────────────
/// Two sources, and neither is complete on its own:
///
///   `rudad_reports` + embeds  →  full detail, but no program counts
///       select('*, profiles(full_name), circles(name), pockets(name)')
///       All three are real foreign keys, so PostgREST resolves them.
///
///   `rudad_summary` view      →  program_count / total_attendance, but the
///       view does NOT expose created_at, submitted_by, circle_id, pocket_id,
///       canvas_data or is_auto_aggregated.
///
/// [fromJson] therefore accepts BOTH shapes: nested embeds and the view's flat
/// `submitted_by_name` / `circle_name` / `pocket_name` columns. Where the view
/// omits a field, the model degrades rather than throwing — see [createdAt].
///
/// Use the table for the canvas screen and the view for list screens, or
/// extend `rudad_summary` to carry the missing columns and use it for both.
class RudadReport {
  final String id;
  final String reportType;      // 'circle' | 'pocket' | 'bazm_summary'
  final String submittedBy;
  final String submittedByName; // joined
  final String? circleId;
  final String? circleName;
  final String? pocketId;
  final String? pocketName;
  final int month;
  final int year;
  final Map<String, dynamic>? canvasData;
  final String status;          // 'draft' | 'submitted' | 'seen'
  /// TRUE when this row began life as an aggregate of other reports — a Bazm
  /// summary built from its pockets, or a yearly report built from 12 months.
  ///
  /// It does NOT mean the figures went unchecked. The in-charge reviews and
  /// edits the pre-filled form before submitting; this flag records where the
  /// starting numbers came from, so a reviewer knows to read them as a rollup.
  final bool isAutoAggregated;

  /// How much of the form was filled, as the canvas counts it. Stored so the
  /// month list can show a completeness bar without opening the report.
  final int completenessPct;

  /// The Nazim's private note. NEVER shown to the submitter.
  final String? nazimAnnotation;

  /// A yearly report rather than a monthly one. Yearly rows take `month = 0`.
  final bool isYearly;

  final bool nazimAcknowledged;

  /// Set when the Nazim acknowledges a yearly report; the 10-day countdown to
  /// deleting that year's monthly reports runs from here. NULL means the
  /// monthlies stay — nothing is ever swept without an acknowledgement.
  final DateTime? deletionScheduledAt;

  final DateTime? submittedAt;
  final DateTime createdAt;
  // Computed from the programs join (rudad_summary only)
  final int programCount;
  final int totalAttendance;

  const RudadReport({
    required this.id,
    required this.reportType,
    required this.submittedBy,
    required this.submittedByName,
    this.circleId,
    this.circleName,
    this.pocketId,
    this.pocketName,
    required this.month,
    required this.year,
    this.canvasData,
    required this.status,
    required this.isAutoAggregated,
    this.completenessPct = 0,
    this.nazimAnnotation,
    this.isYearly = false,
    this.nazimAcknowledged = false,
    this.deletionScheduledAt,
    this.submittedAt,
    required this.createdAt,
    this.programCount = 0,
    this.totalAttendance = 0,
  });

  bool get isDraft     => status == 'draft';
  bool get isSubmitted => status == 'submitted';
  bool get isSeen      => status == 'seen';

  bool get isCircleReport => reportType == 'circle';
  bool get isPocketReport => reportType == 'pocket';
  bool get isBazmSummary  => reportType == 'bazm_summary';

  /// A submitted report is a record: only drafts stay editable by their author.
  /// The `rudad_update_own` policy enforces this server-side.
  bool get isEditable => isDraft;

  /// Whichever scope this report belongs to, for display.
  String get scopeName => circleName ?? pocketName ?? '';

  String get periodLabel => '$month/$year';

  static DateTime? _date(dynamic v) =>
      v == null ? null : DateTime.parse(v as String);

  factory RudadReport.fromJson(Map<String, dynamic> json) => RudadReport(
    id:          json['id'] as String,
    reportType:  json['report_type'] as String,
    // The view omits submitted_by (it exposes only the name), so this falls
    // back to empty rather than throwing on a list row.
    submittedBy: json['submitted_by'] as String? ?? '',
    submittedByName: (json['profiles'] as Map?)?['full_name'] as String?
                     ?? json['submitted_by_name'] as String?
                     ?? '',
    circleId:    json['circle_id'] as String?,
    circleName:  (json['circles'] as Map?)?['name'] as String?
                 ?? json['circle_name'] as String?,
    pocketId:    json['pocket_id'] as String?,
    pocketName:  (json['pockets'] as Map?)?['name'] as String?
                 ?? json['pocket_name'] as String?,
    month:       json['month'] as int,
    year:        json['year'] as int,
    // JSONB can decode as Map<dynamic, dynamic>; cast rather than assume.
    canvasData:  (json['canvas_data'] as Map?)?.cast<String, dynamic>(),
    status:      json['status'] as String,
    isAutoAggregated: (json['is_auto_aggregated'] as bool?) ?? false,
    completenessPct: (json['completeness_pct'] as num?)?.toInt() ?? 0,
    nazimAnnotation: json['nazim_annotation'] as String?,
    isYearly: (json['is_yearly'] as bool?) ?? false,
    nazimAcknowledged: (json['nazim_acknowledged'] as bool?) ?? false,
    deletionScheduledAt: _date(json['deletion_scheduled_at']),
    submittedAt: _date(json['submitted_at']),
    // rudad_summary does not expose created_at. Fall back to submitted_at so a
    // list row still sorts and renders; only the table gives the true value.
    createdAt:   _date(json['created_at'])
                 ?? _date(json['submitted_at'])
                 ?? DateTime.fromMillisecondsSinceEpoch(0),
    programCount:    (json['program_count'] as num?)?.toInt() ?? 0,
    totalAttendance: (json['total_attendance'] as num?)?.toInt() ?? 0,
  );

  /// Insert/update payload.
  ///
  /// `submitted_by` must equal the caller's uid, and the scope must match the
  /// caller's role — `rudad_insert` rejects a Pocket In-Charge submitting a
  /// circle report, and rejects any scope outside their own.
  ///
  /// Join-derived names, program counts, `id` and `created_at` are never
  /// written back.
  Map<String, dynamic> toJson() => {
    'report_type':        reportType,
    'submitted_by':       submittedBy,
    'circle_id':          circleId,
    'pocket_id':          pocketId,
    'month':              month,
    'year':               year,
    'canvas_data':        canvasData,
    'status':             status,
    'is_auto_aggregated': isAutoAggregated,
    'completeness_pct':   completenessPct,
    'is_yearly':          isYearly,
    'submitted_at':       submittedAt?.toIso8601String(),
  };
}
