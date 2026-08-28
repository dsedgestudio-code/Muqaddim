import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/budget.dart';

/// Budgets are a money path, so the parsing and the thresholds get a check.
///
/// The arithmetic itself lives in the `budget_status` view — these guard the
/// Dart side of it: that PostgREST's string NUMERICs survive the trip, and
/// that "over" and "tight" mean what the UI colours assume they mean.
void main() {
  Map<String, dynamic> row({
    Object? budget = '10000.00',
    Object? spent = '5000.00',
    Object? remaining = '5000.00',
    int usedPct = 50,
    bool isOver = false,
    String scope = 'circle',
  }) =>
      {
        'id': 'b1',
        'scope': scope,
        'scope_id': 'c1',
        'scope_name': 'Gulshan',
        'year': 2026,
        'month': 8,
        'budget': budget,
        'spent': spent,
        'remaining': remaining,
        'entries': 3,
        'used_pct': usedPct,
        'is_over': isOver,
        'note': null,
      };

  test('NUMERIC arrives as a String and must not become zero', () {
    // PostgREST sends NUMERIC as a String to protect the precision of a money
    // column. A naive `as num` cast throws; a naive `?? 0` silently reports
    // every budget as empty.
    final b = BudgetStatus.fromJson(row());
    expect(b.budget, 10000);
    expect(b.spent, 5000);
    expect(b.remaining, 5000);
  });

  test('a real number still parses', () {
    final b = BudgetStatus.fromJson(row(budget: 250, spent: 100));
    expect(b.budget, 250);
    expect(b.spent, 100);
  });

  test('tight is 80% and up, but only while not over', () {
    expect(BudgetStatus.fromJson(row(usedPct: 79)).isTight, isFalse);
    expect(BudgetStatus.fromJson(row(usedPct: 80)).isTight, isTrue);
    expect(BudgetStatus.fromJson(row(usedPct: 99)).isTight, isTrue);

    // Over is its own state. If `isTight` stayed true past the ceiling the bar
    // would paint amber for an overspend, which is the one case that has to
    // read as red.
    final over = BudgetStatus.fromJson(row(usedPct: 130, isOver: true));
    expect(over.isOver, isTrue);
    expect(over.isTight, isFalse);
  });

  test('bazm rows carry no scope id', () {
    final json = row(scope: 'bazm')..['scope_id'] = null;
    final b = BudgetStatus.fromJson(json);
    expect(b.scope, BudgetScope.bazm);
    expect(b.scopeId, isNull);
  });

  test('an unknown scope does not crash the list', () {
    // Defensive: a future scope added in SQL before the app ships must render
    // as something rather than throwing and blanking the whole screen.
    final b = BudgetStatus.fromJson(row(scope: 'district'));
    expect(b.scope, BudgetScope.circle);
  });

  test('an extension knows what it is asking for', () {
    final r = BudgetExtensionRequest.fromJson({
      'id': 'r1',
      'scope': 'pocket',
      'scope_id': 'p1',
      'year': 2026,
      'month': 8,
      'requested_by': 'u1',
      'profiles': {'full_name': 'Bilal Ahmed'},
      'current_amount': '4000.00',
      'requested_amount': '6500.00',
      'reason': 'Extra chairs for the annual programme',
      'status': 'pending',
      'created_at': '2026-08-20T10:00:00Z',
    });

    expect(r.requestedByName, 'Bilal Ahmed');
    expect(r.increase, 2500);
    expect(r.isPending, isTrue);
    expect(r.isApproved, isFalse);
  });
}
