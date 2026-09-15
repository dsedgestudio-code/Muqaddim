import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Menus wear the three lines, never the three dots.
///
/// ── ⚠️ THE FAILURE THIS GUARDS AGAINST ────────────────────────────────────
///
/// The owner's rule is one line long and he is emphatic about it: the overflow
/// menu is `Icons.menu_rounded`, and the three-dot ⋮ is not used anywhere. He
/// calls it disgusting.
///
/// It has been broken four times, and **not once did anybody type the wrong
/// icon.** `PopupMenuButton` defaults to `more_vert` when no `icon:` is given,
/// so the violation is the absence of a line rather than the presence of one —
/// invisible in a diff, invisible in review, and only ever caught by looking
/// at the rendered screen. It was found on 2026-09-15 by rendering the
/// Nazim-e-Ilaqa board for the first time, and three more turned up beside it
/// in `circle_detail`, `pocket_detail` and `book_detail`.
///
/// A rule that depends on remembering to opt out of a framework default needs
/// a test, not a note.
void main() {
  /// `PopupMenuButton` and `MenuAnchor` both fall back to the three dots.
  final popup = RegExp(r'PopupMenuButton\s*<[^>]*>\s*\(|PopupMenuButton\s*\(');

  test('⚠️ every PopupMenuButton sets its own icon', () {
    final offenders = <String>[];

    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = file.readAsStringSync();
      for (final m in popup.allMatches(src)) {
        // The constructor's arguments, up to the closing of its own call.
        // Reading ahead a fixed window is enough: `icon:` is written first in
        // this codebase's style, and a menu that sets it 60 lines down is one
        // nobody can see is compliant either.
        final window = src.substring(
            m.end, (m.end + 400).clamp(0, src.length));
        if (window.contains('icon:')) continue;

        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        offenders.add('${file.path}:$line');
      }
    }

    expect(offenders, isEmpty,
        reason: 'PopupMenuButton defaults to the three-dot more_vert. Pass '
            'icon: Icon(Icons.menu_rounded, …) — the three lines.');
  });

  test('⚠️ nothing reaches for the overflow three-dot by name', () {
    // ⚠️ `more_vert` ONLY, AND THE DIFFERENCE IS REAL. The rule is about the
    // OVERFLOW MENU — the vertical ⋮ that opens a list of actions. The bottom
    // nav's "More" tab uses `more_horiz_rounded`, which is a destination and
    // not a menu, is labelled in words beside the glyph, and is deliberate:
    // `app_bottom_nav.dart` names it in seven tab configurations and explains
    // itself. An earlier draft of this test banned both and failed on all
    // seven, which is a guard inventing a rule the owner never gave.
    final offenders = <String>[];
    final banned = RegExp(r'Icons\.more_vert');

    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = file.readAsStringSync();
      for (final m in banned.allMatches(src)) {
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        offenders.add('${file.path}:$line  ${m.group(0)}');
      }
    }

    expect(offenders, isEmpty,
        reason: 'The three dots are not this app\'s menu, in any orientation');
  });
}
