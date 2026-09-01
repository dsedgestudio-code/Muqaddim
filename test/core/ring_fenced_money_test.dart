import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/finance_report.dart';
import 'package:muqaddim/providers/finance_provider.dart';

/// Zakat and Markaz are held or owed onward — never the branch's money.
///
/// ⚠️ THE DATABASE STILL COUNTS BOTH, ON PURPOSE.
/// `finance_monthly_summary.total_inflow` includes `zakat_received` and
/// `total_outflow` includes `zakat_submitted` AND `markaz` (`99e` §342-344).
/// The owner's decision was to leave the SQL alone and ring-fence in Dart, so
/// the netting lives in two places — `MonthlySummary` for the dashboard and
/// `MonthlyReport` for the statement.
///
/// **Two implementations of one rule is exactly how a money model drifts.**
/// The Markaz redirect bug and the eight `monthly_report_full` key mismatches
/// were both this shape: a figure that was right in one place and wrong in
/// another, with nothing comparing them. This file is that comparison.
void main() {
  group('MonthlySummary — the dashboard side', () {
    const s = MonthlySummary(
      year: 2026,
      month: 8,
      aanat: 30000,
      fund: 10000,
      zaatiAanat: 5000,
      zakatReceived: 12000,
      expenses: 20000,
      zakatSubmitted: 9000,
      markaz: 8000,
    );

    test('inflow excludes Zakat', () {
      expect(s.totalInflow, 45000); // 30000 + 10000 + 5000, no zakat
    });

    test('outflow excludes both Zakat and Markaz', () {
      expect(s.totalOutflow, 20000); // expenses alone
    });

    test('the balance is branch money only', () {
      expect(s.netBalance, 25000); // 45000 - 20000
    });

    test('what is held this month is still reported, just not totalled', () {
      expect(s.zakatHeldThisMonth, 3000); // 12000 in, 9000 on
    });

    test('a month that only passes on old Zakat holds a negative', () {
      const passOn = MonthlySummary(
        year: 2026,
        month: 9,
        zakatReceived: 0,
        zakatSubmitted: 12000,
      );
      expect(passOn.zakatHeldThisMonth, -12000);
      // ...and none of it touches the balance.
      expect(passOn.netBalance, 0);
    });
  });

  group('MonthlyReport — the statement side', () {
    MonthlyReport report({
      double zakatReceived = 12000,
      double zakatSubmitted = 9000,
      double allTimeIn = 40000,
      double allTimeOut = 37000,
    }) =>
        MonthlyReport(
          areaName: 'Test',
          year: 2026,
          month: 8,
          monthName: 'August',
          financeName: 'Finance',
          openingBalance: 10000,
          aanat: 30000,
          fund: 10000,
          zaatiRufaqa: 3000,
          zaatiKarkunan: 2000,
          zakatReceived: zakatReceived,
          expensesByCategory: const {'Programmes': 20000},
          zakatSubmitted: zakatSubmitted,
          markaz: 8000,
          zakatReceivedAllTime: allTimeIn,
          zakatSubmittedAllTime: allTimeOut,
        );

    test('inflow excludes Zakat', () {
      expect(report().totalInflow, 45000);
    });

    test('outflow is general expenses alone', () {
      expect(report().totalOutflow, 20000);
    });

    test('closing balance carries neither Zakat nor Markaz', () {
      // 10000 opening + 45000 in - 20000 out
      expect(report().closingBalance, 35000);
    });

    test('outstanding is cumulative, not this month', () {
      // 40000 received ever, 37000 sent ever — the month's 12000/9000 is a
      // movement inside that, not the obligation itself.
      expect(report().zakatOutstanding, 3000);
      expect(report().zakatFullyPassedOn, isFalse);
    });

    test('everything passed on reads as settled, never as a negative debt', () {
      final settled = report(allTimeIn: 40000, allTimeOut: 40000);
      expect(settled.zakatOutstanding, 0);
      expect(settled.zakatOverSent, 0);
      expect(settled.zakatFullyPassedOn, isTrue);
    });

    test('over-sending is reported as over-sent, not as a negative debt', () {
      // Branch money went to Markaz as Zakat. That is worth showing plainly,
      // and it is NOT an outstanding obligation.
      final over = report(allTimeIn: 40000, allTimeOut: 45000);
      expect(over.zakatOutstanding, 0);
      expect(over.zakatOverSent, 5000);
      expect(over.zakatFullyPassedOn, isTrue);
    });
  });

  group('the two sides agree', () {
    // ⚠️ THE POINT OF THIS FILE. Same figures through both paths.
    const aanat = 30000.0;
    const fund = 10000.0;
    const zaati = 5000.0;
    const expenses = 20000.0;
    const zakatIn = 12000.0;
    const zakatOut = 9000.0;
    const markaz = 8000.0;

    const summary = MonthlySummary(
      year: 2026,
      month: 8,
      aanat: aanat,
      fund: fund,
      zaatiAanat: zaati,
      zakatReceived: zakatIn,
      expenses: expenses,
      zakatSubmitted: zakatOut,
      markaz: markaz,
    );

    const statement = MonthlyReport(
      areaName: 'Test',
      year: 2026,
      month: 8,
      monthName: 'August',
      financeName: 'Finance',
      openingBalance: 0,
      aanat: aanat,
      fund: fund,
      zaatiRufaqa: zaati,
      zaatiKarkunan: 0,
      zakatReceived: zakatIn,
      expensesByCategory: {'Programmes': expenses},
      zakatSubmitted: zakatOut,
      markaz: markaz,
    );

    test('inflow matches', () {
      expect(statement.totalInflow, summary.totalInflow);
    });

    test('outflow matches', () {
      expect(statement.totalOutflow, summary.totalOutflow);
    });

    test('with no opening balance, the bottom line matches', () {
      expect(statement.closingBalance, summary.netBalance);
    });
  });

  group('the CSV states the ring-fenced sections', () {
    final rows = reportCsvRows(const MonthlyReport(
      areaName: 'Test',
      year: 2026,
      month: 8,
      monthName: 'August',
      financeName: 'Finance',
      openingBalance: 0,
      aanat: 30000,
      fund: 0,
      zaatiRufaqa: 0,
      zaatiKarkunan: 0,
      zakatReceived: 12000,
      expensesByCategory: {'Programmes': 20000},
      zakatSubmitted: 9000,
      markaz: 8000,
      zakatReceivedAllTime: 40000,
      zakatSubmittedAllTime: 37000,
    ));

    String labelsJoined() => rows.map((r) => r.first.toString()).join('\n');

    test('has a Zakat section and a Markaz section', () {
      expect(labelsJoined(), contains('ZAKAT'));
      expect(labelsJoined(), contains('MARKAZ'));
    });

    test('both say they are outside the balance', () {
      final zakatHeader =
          rows.firstWhere((r) => r.first.toString().startsWith('ZAKAT'));
      final markazHeader =
          rows.firstWhere((r) => r.first.toString().startsWith('MARKAZ'));
      expect(zakatHeader.first.toString(), contains('not part of the balance'));
      expect(markazHeader.first.toString(), contains('not part of the balance'));
    });

    test('the outstanding line carries the cumulative figure', () {
      final line =
          rows.firstWhere((r) => r.first.toString().contains('STILL TO SEND'));
      expect(line[1], 3000); // 40000 - 37000, not the month's 12000 - 9000
    });

    test('amounts are numbers, not pre-formatted strings', () {
      // ⚠️ This is what made the old CSV unusable: every figure went through
      // `amountOnly()` and reached the spreadsheet as the text "61,985", so no
      // column could be summed, sorted or charted.
      final total =
          rows.firstWhere((r) => r.first.toString() == 'TOTAL INFLOW');
      expect(total[1], isA<num>());
    });

    test('no line claims Zakat or Markaz is part of the outflow total', () {
      expect(labelsJoined(), isNot(contains('Zakat Submitted to Markaz')));
      expect(labelsJoined(), isNot(contains('  Markaz Submission')));
    });
  });
}
