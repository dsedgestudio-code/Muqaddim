import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// The floating nav capsule hovers OVER the page — `RoleShell` sets
/// `extendBody: true` — so any scroll view inside the shell must pad its
/// content past `navCapsuleHeight` or its LAST ROW is permanently invisible.
///
/// This shipped: every one of the seven More screens padded `spaceXL` (32pt)
/// against a 76pt capsule, and "Sign out" is the final row on all of them. No
/// role in the app could sign out. `collection_screen` carried a comment
/// explaining the hazard and then used 8pt, which is the same bug with a
/// footnote.
///
/// A widget test cannot catch this — the row is laid out, just covered — so
/// this is a source check. It is crude on purpose: the failure mode is someone
/// typing a bottom inset without thinking about the bar, and reading the
/// source is what catches that.
void main() {
  test('scroll views inside RoleShell clear the floating nav capsule', () {
    final offenders = <String>[];

    for (final file in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = file.readAsStringSync();

      // Only screens that actually sit inside the shell wear the capsule.
      if (!src.contains('RoleShell(')) continue;

      // A *scroll* padding is one attached to a list/grid/scroll view. The
      // `bottom:`-only form is the one that gets this wrong; a padding that
      // already names navCapsuleHeight is fine by construction.
      final pattern = RegExp(
        r'padding:\s*const EdgeInsets\.only\(bottom:\s*([A-Za-z0-9_. +]+)\)',
      );

      for (final m in pattern.allMatches(src)) {
        final expr = m.group(1)!.trim();
        if (expr.contains('navCapsuleHeight')) continue;

        // A bare numeric literal big enough to clear the bar is acceptable.
        final literal = double.tryParse(expr);
        if (literal != null && literal >= 76) continue;

        // Anything else attached to a scroll view is suspect. Narrow to the
        // ones that are: look back for a scrolling widget just above.
        final before = src.substring(0, m.start);
        // 1200, not 400: these call sites carry multi-line explanatory
        // comments between the widget and its padding, and a short window
        // scrolled the `ListView(` out of view — which made an earlier version
        // of this test pass while the bug was present.
        final tail = before.length < 1200
            ? before
            : before.substring(before.length - 1200);
        final isScroll = RegExp(r'(ListView|GridView|CustomScrollView|'
                r'SingleChildScrollView)[.(]')
            .hasMatch(tail);
        if (!isScroll) continue;

        final line = '\n'.allMatches(before).length + 1;
        offenders.add('${file.path.replaceAll(r'\', '/')}:$line  ($expr)');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'These scroll views sit inside RoleShell and do not pad past the '
          'floating nav capsule (navCapsuleHeight = 76). Their last row is '
          'hidden behind the bar:\n  ${offenders.join('\n  ')}',
    );
  });
}
