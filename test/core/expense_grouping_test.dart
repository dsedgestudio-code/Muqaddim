import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/finance/finance_expenses_screen.dart';
import 'package:muqaddim/models/expense.dart';

/// The day subtotals in the grouped expense ledger.
///
/// This is money a Finance Roufka reconciles against a cash count, and the
/// failure mode is not a crash — it is a wrong figure that still looks
/// plausible. The subtotal is written back into a header appended BEFORE its
/// entries were known, which is exactly the kind of index arithmetic that
/// silently attributes one day's spend to another.
Expense _e(String id, double amount, DateTime on) => Expense(
      id: id,
      expenseSource: 'finance_direct',
      loggedBy: 'u1',
      loggedByName: 'Adil',
      amount: amount,
      description: 'x',
      category: 'Transport',
      expenseDate: on,
      month: on.month,
      year: on.year,
      submittedToFinance: true,
      createdAt: on,
    );

void main() {
  test('empty month produces no rows at all', () {
    expect(groupExpensesByDay(const []), isEmpty);
  });

  test('every entry keeps its place and each day gets one header', () {
    final rows = groupExpensesByDay([
      _e('a', 100, DateTime(2026, 8, 12)),
      _e('b', 200, DateTime(2026, 8, 12)),
      _e('c', 50, DateTime(2026, 8, 9)),
    ]);

    // header, a, b, header, c
    expect(rows.length, 5);
    expect(rows[0], isA<DayHeader>());
    expect(rows[1], isA<DayEntry>());
    expect(rows[2], isA<DayEntry>());
    expect(rows[3], isA<DayHeader>());
    expect(rows[4], isA<DayEntry>());

    expect(rows.whereType<DayHeader>().length, 2);
    expect(rows.whereType<DayEntry>().length, 3);
  });

  test('each header carries its OWN day, not the previous one', () {
    final rows = groupExpensesByDay([
      _e('a', 100, DateTime(2026, 8, 12)),
      _e('b', 200, DateTime(2026, 8, 12)),
      _e('c', 50, DateTime(2026, 8, 9)),
    ]);

    expect((rows[0] as DayHeader).total, 300);
    expect((rows[3] as DayHeader).total, 50);
  });

  test('the last day is closed — a trailing group is not left at zero', () {
    // The bug this catches: `closeDay()` runs when a NEW day starts, so
    // without the final call after the loop the last group keeps total 0.
    final rows = groupExpensesByDay([
      _e('a', 100, DateTime(2026, 8, 12)),
      _e('c', 999, DateTime(2026, 8, 9)),
    ]);

    expect((rows.last as DayEntry).expense.id, 'c');
    expect((rows[2] as DayHeader).total, 999);
  });

  test('subtotals sum to the month total — the invariant that matters', () {
    final expenses = [
      _e('a', 1200.50, DateTime(2026, 8, 12)),
      _e('b', 800.25, DateTime(2026, 8, 12)),
      _e('c', 4800, DateTime(2026, 8, 11)),
      _e('d', 50, DateTime(2026, 8, 3)),
      _e('e', 3100.75, DateTime(2026, 8, 1)),
    ];

    final rows = groupExpensesByDay(expenses);
    final subtotals = rows
        .whereType<DayHeader>()
        .fold<double>(0, (t, h) => t + h.total);
    final month = expenses.fold<double>(0, (t, e) => t + e.amount);

    // The pinned month total at the bottom of the screen is computed
    // separately from these subtotals. If the two ever disagree the screen
    // contradicts itself, which is worse than either being wrong alone.
    expect(subtotals, closeTo(month, 0.001));
  });

  test('a same-day pair with different times stays ONE group', () {
    // expense_date can carry a time component. Comparing raw DateTimes would
    // open a second group for the same day and halve both subtotals.
    final rows = groupExpensesByDay([
      _e('a', 100, DateTime(2026, 8, 12, 9, 30)),
      _e('b', 200, DateTime(2026, 8, 12, 17, 45)),
    ]);

    expect(rows.whereType<DayHeader>().length, 1);
    expect((rows[0] as DayHeader).total, 300);
  });
}
