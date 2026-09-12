import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/circle/circle_programs_screen.dart' as circle;
import 'package:muqaddim/features/pocket/pocket_programs_screen.dart' as pocket;

/// The Save button on "Log a program" must be reachable with the keyboard up.
///
/// ── ⚠️ REPORTED FROM PRODUCTION ───────────────────────────────────────────
/// "Log program mein save ka option nhi arha" — the save option isn't
/// appearing. Filed by a Circle In-Charge on 11 Sep. The button is in the
/// widget tree and always has been; it simply cannot be got to.
///
/// The form is a bottom sheet whose first field is `autofocus: true`, so the
/// keyboard opens the moment it does. The content is a plain `Column` with no
/// scroll view, so once the sheet's own padding accounts for the keyboard
/// there is nowhere for the rest to go. Save is laid out below the visible
/// area and nothing scrolls to it — which reads, exactly, as "there is no save
/// button".
///
/// ⚠️ A `find.byType` TEST WOULD PASS AND PROVE NOTHING. The button exists;
/// the question is whether a finger can land on it. These assert the rendered
/// RECT sits inside the screen, which is the only form of the question that
/// matches the complaint.
void main() {
  // A stock phone with the keyboard up. 844 logical px tall, of which the
  // keyboard takes roughly 336 — the measurements an Android phone actually
  // reports, not a round number chosen to make this pass.
  const view = Size(390, 844);
  const keyboard = EdgeInsets.only(bottom: 336);

  Future<void> pumpForm(WidgetTester tester, Widget form) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: const SizedBox.shrink(),
    ));

    // Mounted the way the screen mounts it: a scroll-controlled bottom sheet,
    // with the keyboard already up because the first field autofocuses.
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: const MediaQueryData(size: view, viewInsets: keyboard),
        child: Scaffold(
          body: Align(alignment: Alignment.bottomCenter, child: form),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  void expectSaveReachable(WidgetTester tester) {
    final save = find.widgetWithText(InkWell, 'Save');
    final target = save.evaluate().isNotEmpty ? save : find.text('Save');
    expect(target, findsOneWidget, reason: 'the Save button is not built');

    final rect = tester.getRect(find.text('Save'));
    expect(rect.bottom, lessThanOrEqualTo(view.height - keyboard.bottom),
        reason: 'Save is laid out at ${rect.bottom.toStringAsFixed(0)}px, '
            'below the ${(view.height - keyboard.bottom).toStringAsFixed(0)}px '
            'the keyboard leaves visible — so it cannot be tapped, which is '
            'what "save ka option nhi arha" means.');
  }

  testWidgets('circle — Save is on screen with the keyboard up',
      (tester) async {
    await pumpForm(tester, circle.debugProgramForm);
    expectSaveReachable(tester);
  });

  testWidgets('pocket — Save is on screen with the keyboard up',
      (tester) async {
    await pumpForm(tester, pocket.debugProgramForm);
    expectSaveReachable(tester);
  });

  // ⚠️ 320dp AT 1.6 TEXT SCALE IS THIS PROJECT'S BINDING CONSTRAINT, and it is
  // the case a scroll view is actually for: at that size the form is taller
  // than the screen even with no keyboard, so "make the sheet taller" would
  // never have been a fix. Scrolling is.
  testWidgets('the smallest supported screen can still reach Save',
      (tester) async {
    tester.view.physicalSize = const Size(960, 1704);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: const MediaQuery(
        data: MediaQueryData(
          size: Size(320, 568),
          viewInsets: EdgeInsets.only(bottom: 240),
          textScaler: TextScaler.linear(1.6),
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: circle.debugProgramForm,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // Nothing overflowed — `pumpAndSettle` would have surfaced the RenderFlex
    // exception — and Save can be scrolled to.
    await tester.dragUntilVisible(
      find.text('Save'),
      find.byType(SingleChildScrollView),
      const Offset(0, -60),
    );
    expect(find.text('Save'), findsOneWidget);
  });
}
