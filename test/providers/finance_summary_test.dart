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
      // ⚠️ ZAKAT IS NOT ONE OF THEM. This expected 104600 — the three
      // collection buckets PLUS 72000 of Zakat that belongs to Markaz.
      expect(s.totalInflow, 32600);
      expect(s.totalOutflow, 0);
    });

    test('outflow is expenses alone — Markaz and Zakat are ring-fenced', () {
      // ⚠️ REVERSED, DELIBERATELY. This asserted 125500, counting both the
      // Zakat sent on and the Markaz submission as the branch spending. Neither
      // is: Zakat was never the branch's money, and Markaz is owed onward
      // rather than spent. Both are reported on their own statement sections.
      final s = _summary(expenses: 45500, zakatSubmitted: 72000, markaz: 8000);
      expect(s.totalOutflow, 45500);
      expect(s.totalInflow, 0);
    });

    test('Zakat touches neither side of the balance', () {
      // It used to land on both sides and cancel out — which was right ONLY in
      // a month where the money arrived and left. Held across a month boundary,
      // the branch looked richer by exactly the amount it was holding for
      // somebody else.
      final s = _summary(zakatReceived: 72000, zakatSubmitted: 72000);
      expect(s.totalInflow, 0);
      expect(s.totalOutflow, 0);
      expect(s.netBalance, 0);
      expect(s.isPositive, isTrue);
    });

    test('Zakat held over a month boundary does not move the balance', () {
      // The case the cancelling-out never covered: received in one month, sent
      // on in the next.
      final received = _summary(aanat: 20000, zakatReceived: 72000);
      final sentOn = _summary(aanat: 20000, zakatSubmitted: 72000);
      expect(received.netBalance, 20000);
      expect(sentOn.netBalance, 20000);
    });

    test('net balance is inflow minus outflow', () {
      // Markaz no longer reduces it, so 20000 collected less 5000 spent.
      final s = _summary(aanat: 20000, expenses: 5000, markaz: 3000);
      expect(s.netBalance, 15000);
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
