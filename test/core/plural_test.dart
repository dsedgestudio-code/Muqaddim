import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/core/plural.dart';

/// "1 members · 1 programmes this month" was on the circle dashboard header,
/// which is the first line a Circle In-Charge reads every morning.
///
/// The app already had the fix written out by hand in a dozen places —
/// `'$n member${n == 1 ? '' : 's'}'` — and missing in twenty-three others.
/// This is that expression, once, so the next count string cannot get it wrong.
void main() {
  test('one takes the singular, everything else the plural', () {
    expect(plural(1, 'member'), '1 member');
    expect(plural(2, 'member'), '2 members');
  });

  test('zero is plural in English', () {
    // "0 member" is the mistake the naive `n > 1` check makes.
    expect(plural(0, 'member'), '0 members');
  });

  test('an irregular plural is given, not guessed', () {
    expect(plural(1, 'category', 'categories'), '1 category');
    expect(plural(3, 'category', 'categories'), '3 categories');
    expect(plural(2, 'copy', 'copies'), '2 copies');
  });
}
