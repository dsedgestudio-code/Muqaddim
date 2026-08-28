import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/finance_report.dart';
import 'package:muqaddim/providers/month_close_provider.dart';

/// The closing balance is the figure every following month carries forward
/// from. Get it wrong once and every month after it is wrong too, silently,
/// until the year-end fails to reconcile against the cash box.
///
/// The PDF layout is not tested — it needs an asset bundle and a font, and a
/// wrong margin is visible on sight. The arithmetic behind both formats is.

MonthlyReport _report({
  double opening = 0,
  double aanat = 0,
  double fund = 0,
  double rufaqa = 0,
  double karkunan = 0,
  double zakatIn = 0,
  double zakatOut = 0,
  double markaz = 0,
  Map<String, double> categories = const {},
  Map<String, double> causes = const {},
}) =>
    MonthlyReport(
      areaName: 'Muqaddim',
      year: 2026,
      month: 8,
      monthName: 'Aug',
      financeName: 'Finance Roufka',
      openingBalance: opening,
      aanat: aanat,
      fund: fund,
      zaatiRufaqa: rufaqa,
      zaatiKarkunan: karkunan,
      zakatReceived: zakatIn,
      zakatSubmitted: zakatOut,
      markaz: markaz,
      expensesByCategory: categories,
      specialCauses: causes,
    );

void main() {
  group('MonthlyReport arithmetic', () {
    test('closing balance is opening plus in minus out', () {
      final r = _report(
        opening: 4500,
        aanat: 18200,
        fund: 9000,
        rufaqa: 3000,
        karkunan: 2400,
        zakatIn: 72000,
        categories: {'Transport': 20000, 'Stationary': 25500},
        zakatOut: 72000,
        markaz: 8000,
      );

      expect(r.zaatiAanat, 5400);
      expect(r.totalInflow, 104600);
      expect(r.generalExpenses, 45500);
      expect(r.totalOutflow, 125500);
      expect(r.closingBalance, 4500 + 104600 - 125500);
    });

    test('special causes are NOT in the total or the balance', () {
      // The rule the whole Finance module turns on: money raised for a named
      // cause belongs to that cause. Counting it as inflow would let a
      // Palestine appeal make the branch look solvent.
      final without = _report(opening: 1000, aanat: 5000);
      final with_ = _report(
        opening: 1000,
        aanat: 5000,
        causes: {'Palestine Fund': 250000},
      );

      expect(with_.totalInflow, without.totalInflow);
      expect(with_.closingBalance, without.closingBalance);
      // Still reported, just separately.
      expect(with_.causesTotal, 250000);
    });

    test('an empty month closes at its opening balance', () {
      final r = _report(opening: 20985);
      expect(r.totalInflow, 0);
      expect(r.totalOutflow, 0);
      expect(r.closingBalance, 20985);
    });

    test('a month that overspends closes negative', () {
      final r = _report(opening: 1000, categories: {'Event': 4000});
      expect(r.closingBalance, -3000);
    });

    test('Markaz and Zakat sent both count as outflow', () {
      // Neither is a general expense, so both sit outside generalExpenses —
      // but both leave the branch and must reduce the balance.
      final r = _report(opening: 0, zakatOut: 5000, markaz: 3000);
      expect(r.generalExpenses, 0);
      expect(r.totalOutflow, 8000);
      expect(r.closingBalance, -8000);
    });
  });

  group('reportCsvRows', () {
    test('every row is a label and a value', () {
      final rows = reportCsvRows(_report(opening: 100, aanat: 50));
      for (final r in rows) {
        expect(r.length, 2, reason: 'a row broke the two-column shape');
      }
    });

    test('carries the category breakdown, one line each', () {
      final rows = reportCsvRows(_report(
        categories: {'Transport': 200, 'Utility': 300},
      ));
      final labels = rows.map((r) => r.first.toString().trim()).toList();
      expect(labels, contains('Transport'));
      expect(labels, contains('Utility'));
      expect(labels, contains('TOTAL GENERAL EXPENSES'));
    });

    test('omits the special causes block when there are none', () {
      final labels = reportCsvRows(_report())
          .map((r) => r.first.toString())
          .join('\n');
      expect(labels, isNot(contains('SPECIAL CAUSES')));
    });

    test('includes the block, and its disclaimer, when there are', () {
      final labels = reportCsvRows(_report(causes: {'Relief': 100}))
          .map((r) => r.first.toString())
          .join('\n');
      expect(labels, contains('SPECIAL CAUSES'));
      expect(labels, contains('not in the balance'));
    });
  });

  group('PreCloseReport', () {
    PreCloseCheck check({bool passed = true, bool blocking = false}) =>
        PreCloseCheck(
          label: 'x',
          detail: 'y',
          passed: passed,
          blocking: blocking,
        );

    test('a failed warning does not stop the close', () {
      // Unsettled Zakat, no Markaz, open flags — all real problems, none of
      // which become unfixable once the month is locked.
      final r = PreCloseReport([
        check(),
        check(passed: false),
        check(passed: false),
      ]);
      expect(r.canClose, isTrue);
      expect(r.warnings, 2);
      expect(r.allClear, isFalse);
    });

    test('a failed blocking check does stop it', () {
      // Unsubmitted pocket expenses. Once the month is locked the Bazm
      // In-Charge cannot submit them at all, so this one cannot be waived.
      final r = PreCloseReport([check(), check(passed: false, blocking: true)]);
      expect(r.canClose, isFalse);
    });

    test('everything passing is all clear', () {
      final r = PreCloseReport([check(), check(), check()]);
      expect(r.canClose, isTrue);
      expect(r.warnings, 0);
      expect(r.allClear, isTrue);
    });
  });

  group('isPendingPocketError', () {
    test('recognises close_month refusing on pending pocket expenses', () {
      expect(
        isPendingPocketError(Exception(
            '3 pocket expense(s) are still with the Bazm In-Charge. They must '
            'be submitted before this month can be closed.')),
        isTrue,
      );
    });

    test('does not match an unrelated failure', () {
      expect(isPendingPocketError(Exception('Month 2026-8 is already closed')),
          isFalse);
    });
  });
}
