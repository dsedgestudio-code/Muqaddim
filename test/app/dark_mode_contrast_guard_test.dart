// A ratchet on the one known accessibility defect.
//
// ── WHAT IS WRONG ──────────────────────────────────────────────────────────
// Three `AppTextStyles` members bake a colour in: `labelSmall`, `bodyMedium`
// and `overline` all carry `colorTextSecondary` (#5A6E85). A baked colour wins
// over the theme, so every use of them WITHOUT `.copyWith(color: ...)` renders
// that light-mode grey in dark mode too — roughly 3.5:1 on `colorDarkBg`,
// under the 4.5:1 body-text floor DESIGN.md commits to.
//
// Dark mode is not theoretical: `themeModeSettingProvider` is user-toggleable
// from the More screen, so these are real screens real people can open.
//
// ── WHY A RATCHET AND NOT A FIX ────────────────────────────────────────────
// There are 141 of them across 57 files, with no concentration to exploit —
// eight in the worst file. That is a site-by-site sweep, and each site needs a
// `BuildContext` to reach `context.textSecondary`. Doing it as one blind bulk
// edit is how a light-mode regression ships in exchange for a dark-mode fix.
//
// So this test does the one useful thing available cheaply: it stops the
// number growing. 253 sites already do it correctly, so the pattern is
// established and every new site has an example to copy.
//
// ⚠️ IF THIS FAILS BECAUSE THE COUNT WENT UP, fix your new call site rather
// than raising the ceiling:
//
//     Text(x, style: AppTextStyles.labelSmall)
//     Text(x, style: AppTextStyles.labelSmall
//                       .copyWith(color: context.textSecondary))
//
// If it fails because the count went DOWN, that is somebody fixing them —
// lower `_ceiling` to the new number and keep the ratchet tight.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The styles that carry `colorTextSecondary` and therefore override the theme.
const _baked = ['labelSmall', 'bodyMedium', 'overline'];

/// Uses of those styles with no colour of their own, as of 2026-09-08.
const _ceiling = 141;

void main() {
  test('no new text that ignores dark mode', () {
    final uses = RegExp('AppTextStyles\\.(${_baked.join('|')})');
    final fixed = RegExp(
      'AppTextStyles\\.(${_baked.join('|')})\\s*\\.copyWith\\(\\s*color:',
    );

    var bare = 0;
    final worst = <String, int>{};

    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      final n = uses.allMatches(src).length - fixed.allMatches(src).length;
      if (n > 0) {
        bare += n;
        worst[f.path] = n;
      }
    }

    final top = worst.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    expect(
      bare,
      lessThanOrEqualTo(_ceiling),
      reason: 'Text using a colour-baked AppTextStyles member without an '
          'explicit colour renders light-mode grey in dark mode. This was '
          '$_ceiling; it is now $bare.\nWorst files:\n'
          '${top.take(5).map((e) => '  ${e.value}  ${e.key}').join('\n')}',
    );

    // ⚠️ THE OTHER DIRECTION MATTERS TOO. A ratchet nobody tightens is a
    // ratchet that quietly stops meaning anything: once these are fixed, this
    // failing is the reminder to lower the ceiling rather than to delete the
    // test.
    expect(
      bare,
      greaterThanOrEqualTo(_ceiling),
      reason: 'Good — this is down from $_ceiling to $bare. Lower _ceiling to '
          '$bare so the ratchet keeps holding.',
    );
  });
}
