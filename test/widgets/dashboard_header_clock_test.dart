import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `DashboardHeader` must read the clock exactly once, through its `now`.
///
/// ⚠️ THIS WAS FIXED ONCE AND WAS STILL WRONG. Six preview goldens contain this
/// header. The first fix pinned `currentPrayer(times, now)` and stopped there —
/// and the goldens went red again the next morning, because
/// `HijriCalendar.now()` rolls at midnight and `prayerTimesFor` defaults its
/// `date:` to today, so the printed times drift a minute or two a day too.
///
/// The damage from a suite that reddens on its own is not the red. It is that
/// the only way to clear it is `--update-goldens`, which teaches everyone to
/// re-baseline without looking — and that is how a real visual regression gets
/// waved through.
///
/// A grep rather than a render: two renders in the same test run happen at the
/// same wall-clock instant, so they agree whether the clock is pinned or not.
/// The property worth asserting is about the SOURCE — that nothing in here
/// reaches for the current time on its own.
void main() {
  test('DashboardHeader reads the clock only through `now`', () {
    final source = File('lib/widgets/dashboard_header.dart')
        .readAsStringSync()
        // `core.autocrlf=true` gives CRLF on Windows, and a scan keyed to '\n'
        // silently matches nothing — how an earlier guard here cried wolf.
        .replaceAll('\r\n', '\n')
        // ⚠️ COMMENTS STRIPPED FIRST. The field's own doc comment explains the
        // bug by naming `DateTime.now()` in prose, and the first version of
        // this test failed on that sentence — a guard that fires on its own
        // documentation is a guard everyone learns to ignore.
        .split('\n')
        .where((l) => !l.trimLeft().startsWith('//'))
        .join('\n');

    // The single licensed fallback: `now ?? DateTime.now()`, which is what the
    // app passes and what the previews override.
    const fallback = 'now ?? DateTime.now()';
    final withoutFallback = source.replaceAll(fallback, '');

    final offenders = <String>[
      for (final call in const [
        'DateTime.now()',
        'HijriCalendar.now()',
        // Both of these default their date argument to today when it is
        // omitted, so calling them bare is the same bug wearing a longer name.
        'prayerTimesFor(latitude, longitude)',
      ])
        if (withoutFallback.contains(call)) call,
    ];

    expect(offenders, isEmpty,
        reason: 'these read the wall clock directly, so the header renders '
            'differently tomorrow and every preview golden containing it goes '
            'red overnight on nobody\'s change. Derive them from the single '
            '`final at = $fallback;` instead.\n  ${offenders.join('\n  ')}');
  });
}
