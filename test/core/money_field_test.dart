import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/money.dart';

/// What an editable amount field is seeded with.
///
/// ⚠️ THE OLD SEED DESTROYED PAISA, IN FIVE PLACES — bugv2 FEAT-A-01.
///
/// Every amount field in Finance accepts decimals, so 1500.50 is a real entry.
/// Every sheet that pre-filled one for editing used `.toStringAsFixed(0)` and
/// showed "1501". Reopening an entry to fix an unrelated field and pressing
/// Save wrote the rounded figure back — the fraction gone, silently, for good.
///
/// The round trip is the property that matters: whatever the field is seeded
/// with must parse back to the number it came from. That is what the last test
/// here checks, and it is the one a display formatter fails.
void main() {
  group('moneyFieldText', () {
    test('keeps the paisa', () {
      expect(moneyFieldText(1500.50), '1500.50');
      expect(moneyFieldText(333.33), '333.33');
    });

    test('a whole amount has no trailing decimals', () {
      // "1500.00" in a field is noise, and typing over it is how a deliberate
      // whole number becomes a typo.
      expect(moneyFieldText(1500), '1500');
      expect(moneyFieldText(1500.0), '1500');
    });

    test('empty rather than a zero to delete first', () {
      expect(moneyFieldText(null), '');
      expect(moneyFieldText(0), '');
    });

    test('rounds float noise to the currency, not past it', () {
      // A third of 1000 in a split. Two places is the rupee's resolution;
      // anything beyond it is arithmetic, not something anybody typed.
      expect(moneyFieldText(333.3333333333333), '333.33');
    });

    test('⚠️ NEVER thousands separators — the field has to parse back', () {
      // `pkr()` and `amountOnly()` produce "1,500.50", which fails
      // `double.parse` on the way back in and silently empties the field.
      final seeded = moneyFieldText(1500.50);
      expect(seeded.contains(','), isFalse);
      expect(double.tryParse(seeded), 1500.50);
    });

    test('what a field is seeded with parses back to what it held', () {
      for (final v in [0.5, 1, 99.99, 1500.50, 1000000, 12345.67]) {
        final seeded = moneyFieldText(v);
        expect(double.tryParse(seeded), v,
            reason: '$v seeded the field as "$seeded", which does not read '
                'back as $v — so saving without touching the amount would '
                'change it.');
      }
    });
  });
}
