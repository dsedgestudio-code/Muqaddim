/// Maps to the `expenses` table.
///
/// [expenseSource] is 'circle' | 'pocket' | 'bazm' | 'nazim' | 'finance_direct'.
/// The last one is Finance's own entries — the org's finance keeper logs
/// expenses directly, the branches log only their own.
///
/// ⚠️ It is `finance_direct`, NOT `finance`. An earlier patch briefly used the
/// shorter name; `99e_finance.sql` §2 settled on the spec's spelling and
/// migrated any row that had it.
///
/// ── The submission flow ────────────────────────────────────────────────────
/// `submitted_to_finance` means "the Bazm In-Charge passed it on", not "Finance
/// may look". Only POCKET expenses are hidden until it is true (CLAUDE.md rule
/// 19); circle, bazm, nazim and finance_direct entries are visible to Finance
/// the moment they are logged, and the author may still correct their own row
/// while it is unsubmitted.
///
/// ── month / year ───────────────────────────────────────────────────────────
/// [month] and [year] are NOT derived from [expenseDate]. An expense incurred
/// in December but recorded in January belongs in December's books, and the
/// form offers both a month picker and a date picker for exactly that. A
/// trigger fills them from the date only when the client omits them.
class Expense {
  final String id;
  final String expenseSource;
  final String loggedBy;
  final String loggedByName;
  final String? circleId;
  final String? pocketId;
  final double amount;
  final String description;
  final String? category;
  final DateTime expenseDate;

  /// The accounting period. See the note above — not the same as [expenseDate].
  final int month;
  final int year;

  final bool submittedToFinance;
  final DateTime? submittedAt;

  /// Set when the expense belongs to a specific program, so the monthly report
  /// can say what the money was actually spent on.
  final String? linkedProgramId;
  final String? linkedProgramName; // joined for display

  /// True when the amount is broken across categories in `expense_splits`. The
  /// parent [amount] stays authoritative; the parts must add up to it.
  final bool isSplit;

  final String? reviewedByBazm;

  /// Finance raises this for the Nazim's attention — an unusual entry, a
  /// missing receipt. It is a question, not a rejection.
  final bool flaggedForNazim;
  final String? flaggedNote;

  final String? notes;
  final DateTime createdAt;

  const Expense({
    required this.id,
    required this.expenseSource,
    required this.loggedBy,
    required this.loggedByName,
    this.circleId,
    this.pocketId,
    required this.amount,
    required this.description,
    this.category,
    required this.expenseDate,
    required this.month,
    required this.year,
    required this.submittedToFinance,
    this.submittedAt,
    this.linkedProgramId,
    this.linkedProgramName,
    this.isSplit = false,
    this.reviewedByBazm,
    this.flaggedForNazim = false,
    this.flaggedNote,
    this.notes,
    required this.createdAt,
  });

  bool get isCircleExpense => expenseSource == 'circle';
  bool get isPocketExpense => expenseSource == 'pocket';
  bool get isBazmExpense => expenseSource == 'bazm';
  bool get isNazimExpense => expenseSource == 'nazim';
  bool get isFinanceExpense => expenseSource == 'finance_direct';

  /// A pocket expense still awaiting the Bazm In-Charge's review. The only
  /// state Finance cannot see.
  bool get awaitingSubmission => isPocketExpense && !submittedToFinance;

  /// Whether the author can still correct this themselves — `exp_update_scoped`
  /// allows it only while unsubmitted.
  bool get isAuthorEditable => !submittedToFinance;

  /// Label for the source badge.
  String get sourceLabel => switch (expenseSource) {
        'circle' => 'Circle',
        'pocket' => 'Pocket',
        'bazm' => 'Bazm',
        'nazim' => 'Nazim',
        'finance_direct' => 'Direct',
        _ => expenseSource,
      };

  factory Expense.fromJson(Map<String, dynamic> json) {
    final date = DateTime.parse(json['expense_date'] as String);
    return Expense(
      id: json['id'] as String,
      expenseSource: json['expense_source'] as String,
      loggedBy: json['logged_by'] as String,
      loggedByName: (json['profiles'] as Map?)?['full_name'] as String? ??
          json['logged_by_name'] as String? ??
          '',
      circleId: json['circle_id'] as String?,
      pocketId: json['pocket_id'] as String?,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      description: json['description'] as String,
      category: json['category'] as String?,
      expenseDate: date,
      // Fall back to the date for a row written before these columns existed —
      // the same rule the backfill used, so old and new rows agree.
      month: (json['month'] as num?)?.toInt() ?? date.month,
      year: (json['year'] as num?)?.toInt() ?? date.year,
      submittedToFinance: (json['submitted_to_finance'] as bool?) ?? false,
      submittedAt: json['submitted_at'] != null
          ? DateTime.parse(json['submitted_at'] as String)
          : null,
      linkedProgramId: json['linked_program_id'] as String?,
      linkedProgramName: (json['programs'] as Map?)?['name'] as String?,
      isSplit: (json['is_split'] as bool?) ?? false,
      reviewedByBazm: json['reviewed_by_bazm'] as String?,
      flaggedForNazim: (json['flagged_for_nazim'] as bool?) ?? false,
      flaggedNote: json['flagged_note'] as String?,
      notes: json['notes'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  /// Insert payload. `id`, `created_at` and the joined display names are
  /// server-owned and never written back.
  Map<String, dynamic> toJson() => {
        'expense_source': expenseSource,
        'logged_by': loggedBy,
        'circle_id': circleId,
        'pocket_id': pocketId,
        'amount': amount,
        'description': description,
        'category': category,
        'expense_date': expenseDate.toIso8601String().split('T').first,
        'month': month,
        'year': year,
        'submitted_to_finance': submittedToFinance,
        'submitted_at': submittedAt?.toIso8601String(),
        'linked_program_id': linkedProgramId,
        'is_split': isSplit,
        'flagged_for_nazim': flaggedForNazim,
        'flagged_note': flaggedNote,
        'notes': notes,
      };
}

/// One line of a split expense. Lives in `expense_splits`.
class ExpenseSplit {
  final String id;
  final String expenseId;
  final String category;
  final double amount;
  final String? description;

  const ExpenseSplit({
    required this.id,
    required this.expenseId,
    required this.category,
    required this.amount,
    this.description,
  });

  factory ExpenseSplit.fromJson(Map<String, dynamic> json) => ExpenseSplit(
        id: json['id'] as String,
        expenseId: json['expense_id'] as String,
        category: json['category'] as String,
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        description: json['description'] as String?,
      );
}
