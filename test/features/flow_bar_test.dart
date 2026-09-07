import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/finance/finance_dashboard.dart';

/// The Finance flow bar's segment weights.
///
/// ⚠️ AN EMPTY MONTH DREW A BAR THAT WAS ENTIRELY RED.
///
/// The bar is a Row of two `Expanded`s weighted by `flowInShare`. While that
/// returned 0.0 for a month with no movement, the OUTFLOW weight came out as
/// `1 - 0 = 1` and red took the whole width. A hairline "empty" segment had
/// been added for precisely this case and never showed, because it carried
/// flex 1 against the outflow's 1000.
///
/// So the screen said "Net this month · PKR 0" over a full red bar — what a
/// new organisation sees the first time it opens Finance, and what THIS
/// organisation showed when the walkthrough rendered it.
///
/// ⚠️ THIS IMPORTS THE REAL FUNCTION. An earlier draft of this file copied the
/// two lines of arithmetic and tested the copy, which is the defect this
/// project keeps rediscovering: a test written from the code's expectations
/// agrees with the bug. The function was extracted so there is one of it.
void main() {
  test('a month with no movement has no share at all', () {
    expect(flowInShare(inflow: 0, outflow: 0), isNull,
        reason: 'null is what tells the bar to draw itself empty. 0.0 here is '
            'indistinguishable from "all outflow", which is the bug.');
  });

  test('income only fills the bar with inflow', () {
    expect(flowInShare(inflow: 5000, outflow: 0), 1.0);
  });

  test('spending only fills the bar with outflow', () {
    expect(flowInShare(inflow: 0, outflow: 5000), 0.0);
  });

  test('a normal month splits proportionally', () {
    expect(flowInShare(inflow: 3000, outflow: 1000), 0.75);
  });

  test('a nonsensical negative total reads as empty, not as a reversed bar',
      () {
    expect(flowInShare(inflow: -100, outflow: 0), isNull);
  });
}
