import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/finance_provider.dart';

/// What counts as inflow and what counts as outflow.
///
/// The Final Summary card is read against the org's existing hand-kept Excel
/// sheet, so a bucket landing on the wrong side is not a display bug — it is a
/// balance that disagrees with the cash box.
///
/// The rule that matters most and is easiest to get wrong: **Markaz is
/// OUTFLOW**. It is money sent away, and it sits under a heading of its own on
/// the card, which makes it look like a third category rather than a payment.

MonthlySummary _summary({
  double aanat = 0,
  double fund = 0,
  double zaatiAanat = 0,
  double zakatReceived = 0,
  double expenses = 0,
  double zakatSubmitted = 0,
  double markaz = 0,
}) =>
    MonthlySummary(
      year: 2026,
      month: 8,
      aanat: aanat,
      fund: fund,
      zaatiAanat: zaatiAanat,
      zakatReceived: zakatReceived,
      expenses: expenses,
      zakatSubmitted: zakatSubmitted,
      markaz: markaz,
    );

void main() {
  group('MonthlySummary totals', () {
    test('inflow is the four collection buckets', () {
      final s = _summary(
        aanat: 18200,
        fund: 9000,
        zaatiAanat: 5400,
        zakatReceived: 72000,
      );
      expect(s.totalInflow, 104600);
      expect(s.totalOutflow, 0);
    });

    test('outflow includes Markaz and Zakat sent on', () {
      final s = _summary(expenses: 45500, zakatSubmitted: 72000, markaz: 8000);
      expect(s.totalOutflow, 125500);
      expect(s.totalInflow, 0);
    });

    test('Zakat in and out land on opposite sides', () {
      // Zakat passes through: received then submitted to Markaz. If both
      // counted as inflow the balance would double-count charity money the
      // branch never gets to keep.
      final s = _summary(zakatReceived: 72000, zakatSubmitted: 72000);
      expect(s.totalInflow, 72000);
      expect(s.totalOutflow, 72000);
      expect(s.netBalance, 0);
      expect(s.isPositive, isTrue);
    });

    test('net balance is inflow minus outflow', () {
      final s = _summary(aanat: 20000, expenses: 5000, markaz: 3000);
      expect(s.netBalance, 12000);
      expect(s.isPositive, isTrue);
    });

    test('spending more than was collected reads negative', () {
      final s = _summary(aanat: 1000, expenses: 4000);
      expect(s.netBalance, -3000);
      expect(s.isPositive, isFalse);
    });

    test('an untouched month is zeroes, not an error', () {
      final s = MonthlySummary.empty(2026, 12);
      expect(s.totalInflow, 0);
      expect(s.totalOutflow, 0);
      expect(s.netBalance, 0);
      expect(s.month, 12);
    });

    test('a view row with null buckets parses as zero', () {
      // FILTER-ed aggregates come back null when a month has rows for some
      // buckets and none for others.
      final s = MonthlySummary.fromJson({
        'year': 2026,
        'month': 8,
        'total_aanat': 500,
        'total_fund': null,
        'total_zaati_aanat': null,
        'total_zakat_received': null,
        'total_expenses': null,
        'total_zakat_submitted': null,
        'total_markaz': null,
      });
      expect(s.aanat, 500);
      expect(s.totalInflow, 500);
      expect(s.totalOutflow, 0);
    });
  });

  group('CarryForward', () {
    test('starts from the opening balance', () {
      const cf = CarryForward(
        openingBalance: 4500,
        inflowToDate: 61985,
        outflowToDate: 45500,
      );
      expect(cf.currentBalance, 20985);
      expect(cf.isPositive, isTrue);
    });

    test('a missing opening balance understates the balance, not breaks it', () {
      // The card calls this out in a footnote rather than guessing — a zero
      // here is almost always an unrecorded handover.
      const cf = CarryForward(
        openingBalance: 0,
        inflowToDate: 61985,
        outflowToDate: 45500,
      );
      expect(cf.currentBalance, 16485);
    });

    test('a deficit handover is allowed to be negative', () {
      const cf = CarryForward(
        openingBalance: -2000,
        inflowToDate: 1000,
        outflowToDate: 0,
      );
      expect(cf.currentBalance, -1000);
      expect(cf.isPositive, isFalse);
    });
  });
}
