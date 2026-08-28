import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/expense.dart';
import 'package:muqaddim/providers/expense_admin_provider.dart';
import 'package:muqaddim/providers/zakat_provider.dart';

/// Three pieces of arithmetic that decide whether the books are right.
///
/// A split that does not reconcile puts a hole in the category breakdown the
/// monthly report is built from. A Zakat balance read as a surplus is money
/// spent that belonged to someone else. And an expense filed under the wrong
/// month lands in books that may already be closed.

Expense _expense({
  String source = 'circle',
  int? month,
  int? year,
  String date = '2026-08-26',
}) =>
    Expense.fromJson({
      'id': 'e-1',
      'expense_source': source,
      'logged_by': 'p-1',
      'amount': 500,
      'description': 'Chairs',
      'expense_date': date,
      if (month != null) 'month': month,
      if (year != null) 'year': year,
      'created_at': '2026-08-26T10:00:00Z',
    });

void main() {
  group('splitsReconcile', () {
    test('accepts lines that add up exactly', () {
      expect(
        splitsReconcile(1000, const [
          SplitDraft(category: 'Transport', amount: 600),
          SplitDraft(category: 'Stationary', amount: 400),
        ]),
        isTrue,
      );
    });

    test('rejects lines that do not', () {
      // The parent amount is what hits the balance; the lines are what the
      // report groups by. A gap here is invisible until the categories stop
      // summing to the month's own total.
      expect(
        splitsReconcile(1000, const [
          SplitDraft(category: 'Transport', amount: 600),
          SplitDraft(category: 'Stationary', amount: 300),
        ]),
        isFalse,
      );
    });

    test('tolerates float error below half a paisa', () {
      // 33.33 x 3 is 99.99 in decimal but not in binary floating point. The
      // column is NUMERIC(10,2), so anything under half a paisa is noise the
      // user cannot see and must not be refused for.
      expect(
        splitsReconcile(100, const [
          SplitDraft(category: 'A', amount: 33.33),
          SplitDraft(category: 'B', amount: 33.33),
          SplitDraft(category: 'C', amount: 33.34),
        ]),
        isTrue,
      );
    });

    test('one paisa out is a real mismatch', () {
      expect(
        splitsReconcile(100, const [SplitDraft(category: 'A', amount: 99.99)]),
        isFalse,
      );
    });

    test('no lines never reconciles against a real amount', () {
      expect(splitsReconcile(500, const []), isFalse);
    });
  });

  group('ZakatBalance', () {
    test('outstanding is what has not reached Markaz', () {
      const b = ZakatBalance(received: 72000, submitted: 50000);
      expect(b.outstanding, 22000);
      expect(b.hasOutstanding, isTrue);
      expect(b.isOverSubmitted, isFalse);
    });

    test('settled reads as zero and clears the warning', () {
      const b = ZakatBalance(received: 72000, submitted: 72000);
      expect(b.outstanding, 0);
      expect(b.hasOutstanding, isFalse);
    });

    test('over-submitting never reports a negative debt', () {
      // Paying more to Markaz than came in is possible — branch funds sent as
      // Zakat. It is not "minus 5,000 outstanding", and rendering it as a
      // negative debt would put a red warning on a branch that is ahead.
      const b = ZakatBalance(received: 10000, submitted: 15000);
      expect(b.outstanding, 0);
      expect(b.hasOutstanding, isFalse);
      expect(b.isOverSubmitted, isTrue);
      expect(b.overSubmitted, 5000);
    });

    test('nothing at all is settled, not outstanding', () {
      const b = ZakatBalance(received: 0, submitted: 0);
      expect(b.hasOutstanding, isFalse);
      expect(b.isOverSubmitted, isFalse);
    });
  });

  group('Expense period', () {
    test('uses the stored month and year when present', () {
      // The case that matters: incurred in December, recorded in January.
      final e = _expense(month: 12, year: 2025, date: '2026-01-04');
      expect(e.month, 12);
      expect(e.year, 2025);
      expect(e.expenseDate.month, 1);
    });

    test('falls back to the date for a row written before the columns', () {
      final e = _expense(date: '2026-08-26');
      expect(e.month, 8);
      expect(e.year, 2026);
    });
  });

  group('Expense source', () {
    test('finance entries are finance_direct, not finance', () {
      // 99e settled on the spec's spelling and migrated the interim name.
      expect(_expense(source: 'finance_direct').isFinanceExpense, isTrue);
      expect(_expense(source: 'finance').isFinanceExpense, isFalse);
    });

    test('only unsubmitted pocket rows are awaiting the Bazm In-Charge', () {
      // Circle expenses are also inserted unsubmitted now, but Finance can see
      // them — so they must NOT read as awaiting submission.
      expect(_expense(source: 'pocket').awaitingSubmission, isTrue);
      expect(_expense(source: 'circle').awaitingSubmission, isFalse);
      expect(_expense(source: 'bazm').awaitingSubmission, isFalse);
    });

    test('every source has a readable badge', () {
      for (final s in ['circle', 'pocket', 'bazm', 'nazim', 'finance_direct']) {
        final label = _expense(source: s).sourceLabel;
        expect(label, isNotEmpty);
        expect(label, isNot(contains('_')));
      }
    });
  });
}
