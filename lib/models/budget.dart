/// Budgets: a spending ceiling per circle, per pocket, or for the Bazm as a
/// whole, for one month.
///
/// A ceiling, never a lock — see the header of `99q_budgets.sql`. Nothing in
/// the app refuses an expense for exceeding a budget; going over raises a flag
/// and lets the In-Charge ask the Nazim for more.
library;

/// Which kind of thing a budget is attached to.
enum BudgetScope {
  circle('circle', 'Circle'),
  pocket('pocket', 'Pocket'),
  bazm('bazm', 'Bazm');

  final String wire;
  final String label;
  const BudgetScope(this.wire, this.label);

  /// ⚠️ FALLS BACK RATHER THAN THROWING, AND THAT IS DELIBERATE.
  ///
  /// The audit flagged this: a scope added in SQL and not modelled here renders
  /// as "Circle", silently and plausibly, on a screen about money. That is a
  /// real cost.
  ///
  /// It is still the right trade, and `budget_test.dart`'s "an unknown scope
  /// does not crash the list" is the decision written down. Throwing here takes
  /// out the WHOLE budget list for one unrecognised row — every scope the app
  /// does understand goes with it. A mislabelled row is visible and reportable;
  /// a blank screen is neither.
  ///
  /// The real fix is not in this function: it is that adding a scope to
  /// `budgets.scope`'s CHECK constraint must add it here in the same change.
  static BudgetScope fromWire(String value) =>
      BudgetScope.values.firstWhere((s) => s.wire == value,
          orElse: () => BudgetScope.circle);
}

/// A row of the `budget_status` view: the ceiling and what has been spent
/// against it, both computed in Postgres.
class BudgetStatus {
  final String id;
  final BudgetScope scope;

  /// Null for [BudgetScope.bazm], which is a singleton.
  final String? scopeId;

  /// Already joined by the view — a list of twenty must not do twenty lookups.
  final String scopeName;

  final int year;
  final int month;

  final double budget;
  final double spent;
  final double remaining;

  /// How many expenses make up [spent]. Zero is meaningful: it separates
  /// "nothing spent" from "no budget set".
  final int entries;

  /// 0–100+, rounded in SQL. Can exceed 100 when over.
  final int usedPct;

  final bool isOver;
  final String? note;

  const BudgetStatus({
    required this.id,
    required this.scope,
    required this.scopeId,
    required this.scopeName,
    required this.year,
    required this.month,
    required this.budget,
    required this.spent,
    required this.remaining,
    required this.entries,
    required this.usedPct,
    required this.isOver,
    this.note,
  });

  /// Getting close, but not over. The threshold the UI turns amber at.
  bool get isTight => !isOver && usedPct >= 80;

  factory BudgetStatus.fromJson(Map<String, dynamic> json) => BudgetStatus(
        id: json['id'] as String,
        scope: BudgetScope.fromWire(json['scope'] as String),
        scopeId: json['scope_id'] as String?,
        scopeName: json['scope_name'] as String? ?? '—',
        year: (json['year'] as num).toInt(),
        month: (json['month'] as num).toInt(),
        budget: _num(json['budget']),
        spent: _num(json['spent']),
        remaining: _num(json['remaining']),
        entries: (json['entries'] as num?)?.toInt() ?? 0,
        usedPct: (json['used_pct'] as num?)?.toInt() ?? 0,
        isOver: (json['is_over'] as bool?) ?? false,
        note: json['note'] as String?,
      );
}

/// An In-Charge asking the Nazim to raise a ceiling.
class BudgetExtensionRequest {
  final String id;
  final BudgetScope scope;
  final String? scopeId;
  final String scopeName;
  final int year;
  final int month;

  final String requestedBy;
  final String requestedByName;

  /// The ceiling AS IT STOOD when the request was made. Snapshotted in SQL so
  /// a decision taken next week is judged against what was actually asked.
  final double currentAmount;
  final double requestedAmount;

  final String reason;
  final String status;
  final String? decisionNote;
  final DateTime createdAt;

  const BudgetExtensionRequest({
    required this.id,
    required this.scope,
    required this.scopeId,
    required this.scopeName,
    required this.year,
    required this.month,
    required this.requestedBy,
    required this.requestedByName,
    required this.currentAmount,
    required this.requestedAmount,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.decisionNote,
  });

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';

  /// What the raise is worth, for the "+PKR 5,000" line on the decision card.
  double get increase => requestedAmount - currentAmount;

  factory BudgetExtensionRequest.fromJson(Map<String, dynamic> json) =>
      BudgetExtensionRequest(
        id: json['id'] as String,
        scope: BudgetScope.fromWire(json['scope'] as String),
        scopeId: json['scope_id'] as String?,
        // The join is optional on this one — the requests list is short, and a
        // pending request whose circle was renamed still has to render.
        scopeName: json['scope_name'] as String? ??
            (json['circles']?['name'] as String?) ??
            (json['pockets']?['name'] as String?) ??
            'Bazm (all pockets)',
        year: (json['year'] as num).toInt(),
        month: (json['month'] as num).toInt(),
        requestedBy: json['requested_by'] as String,
        requestedByName:
            (json['profiles']?['full_name'] as String?) ?? 'Unknown',
        currentAmount: _num(json['current_amount']),
        requestedAmount: _num(json['requested_amount']),
        reason: json['reason'] as String? ?? '',
        status: json['status'] as String? ?? 'pending',
        decisionNote: json['decision_note'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

/// PostgREST sends NUMERIC as a String to avoid the precision loss that a
/// JSON double would cause on a money column.
double _num(Object? v) => switch (v) {
      num n => n.toDouble(),
      String s => double.tryParse(s) ?? 0,
      _ => 0,
    };
