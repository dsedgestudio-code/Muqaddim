// Does the dark-mode sweep actually change what is painted?
//
// ── WHY THIS IS SEPARATE FROM THE GUARD ────────────────────────────────────
// `test/app/dark_mode_contrast_guard_test.dart` is a source scan: it proves
// every colour-baked style has a colour written beside it. That is a statement
// about the TEXT OF THE CODE, and it would keep passing if
// `context.textSecondary` resolved to the wrong value, or to the same value in
// both themes.
//
// It also cannot be checked by the preview goldens. The 138 swept sites and the
// 14 dark preview scenes turn out not to overlap — regenerating every golden
// after the sweep changed exactly zero of them — so "the goldens still pass"
// was evidence of nothing here, in either direction.
//
// This renders a real swept widget under the real dark theme and reads the
// colour off the painted Text.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/widgets/quick_actions_row.dart';

Future<Color?> _labelColourIn(WidgetTester tester, ThemeMode mode) async {
  // ⚠️ TEAR THE OLD TREE DOWN FIRST. Pumping light then dark into the same
  // tester REUSES the element tree, and the first version of this test read a
  // stale style off it — reporting that dark mode still painted the light grey
  // when the widget had simply never rebuilt. The same trap as the reveal
  // wiring test.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();

  await tester.pumpWidget(MaterialApp(
    theme: buildAppTheme(),
    darkTheme: buildDarkTheme(),
    themeMode: mode,
    home: Scaffold(
      body: QuickActionsRow(actions: [
        QuickAction(icon: Icons.add, label: 'Mark', onTap: () {}),
      ]),
    ),
  ));
  await tester.pump();

  // ⚠️ THE LABEL BY ITS TEXT, NOT BY ITS FONT SIZE. The first version of this
  // picked whichever Text matched  and got the streak
  // NUMERAL instead — which carries its own accent colour, so the test failed
  // reporting cyan and looked like the sweep had broken light mode.
  return tester.widget<Text>(find.text('Mark')).style?.color;
}

void main() {
  testWidgets('a swept label follows the theme it is rendered in',
      (tester) async {
    final light = await _labelColourIn(tester, ThemeMode.light);
    final dark = await _labelColourIn(tester, ThemeMode.dark);

    // ⚠️ THE LIGHT VALUE MUST NOT MOVE. The whole sweep is only safe because
    // `context.textSecondary` returns exactly `colorTextSecondary` in light
    // mode — the colour these styles baked in. If that ever stops being true,
    // 138 screens change appearance in the theme almost everybody uses.
    expect(light, colorTextSecondary,
        reason: 'the sweep must be invisible in light mode');

    // And the point of the exercise.
    expect(dark, colorDarkTextSec,
        reason: 'dark mode must not inherit the light-mode grey');

    expect(light, isNot(dark));
  });
}
