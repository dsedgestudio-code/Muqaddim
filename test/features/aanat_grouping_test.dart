import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/finance/aanat_tab.dart';
import 'package:muqaddim/providers/collection_provider.dart';

Muawein _m(String name, String circle) => Muawein(
      id: '$name-$circle',
      circleId: circle,
      circleName: circle,
      name: name,
      type: 'aanat',
      isActive: true,
    );

AanatEntry _e(String muaweinId, double amount) => AanatEntry(
      id: 'e-$muaweinId',
      muaweinId: muaweinId,
      month: 8,
      year: 2026,
      amount: amount,
      collectedOn: DateTime(2026, 8, 15),
    );

/// The arithmetic behind the Aanat roster — SUGGESTIONS 3D-3.
///
/// Extracted from `build` so it can be asserted rather than eyeballed. The
/// grouping is what puts a name under the right circle, and the total is money
/// the Finance Roufka reconciles against a cash count.
void main() {
  group('groupMuawineenByCircle', () {
    test('puts each person under their own circle', () {
      final grouped = groupMuawineenByCircle([
        _m('Ali', 'Gulshan'),
        _m('Bilal', 'Nazimabad'),
        _m('Usman', 'Gulshan'),
      ]);

      expect(grouped.keys.toSet(), {'Gulshan', 'Nazimabad'});
      expect(grouped['Gulshan']!.map((m) => m.name), ['Ali', 'Usman']);
      expect(grouped['Nazimabad']!.map((m) => m.name), ['Bilal']);
    });

    test('keeps roster order within a circle', () {
      // The provider orders by name; grouping must not shuffle that, or the
      // list reorders itself between builds for no visible reason.
      final grouped = groupMuawineenByCircle([
        _m('Zaid', 'Gulshan'),
        _m('Ali', 'Gulshan'),
      ]);
      expect(grouped['Gulshan']!.map((m) => m.name), ['Zaid', 'Ali']);
    });

    test('an empty roster groups to nothing, not to an empty circle', () {
      expect(groupMuawineenByCircle([]), isEmpty);
    });
  });

  group('aanatGrandTotal', () {
    test('sums what was collected', () {
      expect(aanatGrandTotal({'a': _e('a', 500), 'b': _e('b', 700)}), 1200);
    });

    test('a month with nothing logged totals zero, not null', () {
      expect(aanatGrandTotal({}), 0);
    });

    test('a zero entry counts as a record, and adds nothing', () {
      // ⚠️ A ZERO ROW IS A REAL FACT: "asked, nothing came in", which is not
      // the same as never having been asked. It must survive in the roster and
      // contribute nothing to the money.
      final total = aanatGrandTotal({'a': _e('a', 0), 'b': _e('b', 300)});
      expect(total, 300);
    });
  });
}
