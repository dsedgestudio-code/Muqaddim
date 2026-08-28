import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/money.dart';

/// Money formatting is shared by the dashboard, the lists and the monthly
/// report. If it disagrees between them, people stop trusting the balance —
/// so the rules are pinned rather than left to whatever `toString` does.

void main() {
  group('pkr', () {
    test('groups thousands and drops decimals', () {
      expect(pkr(61985), 'PKR 61,985');
      expect(pkr(4500), 'PKR 4,500');
      expect(pkr(0), 'PKR 0');
    });

    test('rounds rather than truncating', () {
      // Stored as NUMERIC(10,2); 0.5 must not silently disappear downward or
      // a column of figures stops adding up to its own total.
      expect(pkr(1234.6), 'PKR 1,235');
      expect(pkr(1234.4), 'PKR 1,234');
    });

    test('a negative balance keeps its sign in front', () {
      // Not accounting parentheses — this is read on a phone by someone who
      // needs "we are short" to be unmissable.
      expect(pkr(-4500), 'PKR -4,500');
    });

    test('null is zero, not a crash', () {
      // Views return null for a month with no rows at all.
      expect(pkr(null), 'PKR 0');
      expect(amountOnly(null), '0');
    });
  });

  group('trend', () {
    test('reports the direction and size of the change', () {
      final up = trend(123, 100);
      expect(up!.isUp, isTrue);
      expect(up.label, '23%');

      final down = trend(88, 100);
      expect(down!.isUp, isFalse);
      expect(down.label, '12%');
    });

    test('no previous week means no trend at all', () {
      // The important case. Last week zero and this week 5,000 is not "up
      // 100%" and is not "up infinity" — it is the first week, and the card
      // shows nothing rather than inventing a number.
      expect(trend(5000, 0), isNull);
      expect(trend(0, 0), isNull);
      expect(trend(5000, -10), isNull);
    });

    test('an unchanged week reads as level, not 0%', () {
      expect(trend(100, 100)!.label, 'level');
    });

    test('a small change still rounds to a whole percent', () {
      expect(trend(101, 100)!.label, '1%');
    });
  });
}
