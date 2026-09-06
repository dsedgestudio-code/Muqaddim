import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/ordinal.dart';

/// The six cases named in the brief, plus the ones that prove the 11–13
/// exception is genuinely a "last two digits" rule and not a hardcoded list
/// of three numbers that happens to work for 11/12/13 alone.
void main() {
  group('ordinal', () {
    test('1st', () => expect(ordinal(1), '1st'));
    test('2nd', () => expect(ordinal(2), '2nd'));
    test('3rd', () => expect(ordinal(3), '3rd'));
    test('4th', () => expect(ordinal(4), '4th'));

    // The exception: these end in 1/2/3 but must still take "th".
    test('11th', () => expect(ordinal(11), '11th'));
    test('12th', () => expect(ordinal(12), '12th'));
    test('13th', () => expect(ordinal(13), '13th'));

    // The rule repeats every decade — 21st looks like 1st again, and the
    // 11-13 exception recurs at 111-113, not just once at the start.
    test('21st', () => expect(ordinal(21), '21st'));
    test('22nd', () => expect(ordinal(22), '22nd'));
    test('23rd', () => expect(ordinal(23), '23rd'));
    test('101st', () => expect(ordinal(101), '101st'));
    test('111th (the exception recurs, not just at 11-13)',
        () => expect(ordinal(111), '111th'));
  });
}
