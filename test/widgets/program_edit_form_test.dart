import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/circle/circle_programs_screen.dart' as circle;
import 'package:muqaddim/features/pocket/pocket_programs_screen.dart' as pocket;

/// The log form doubles as the edit form, and the two jobs must stay distinct.
///
/// ⚠️ THE ANNOUNCE SWITCH IS THE ONE THAT MATTERS. Announcing posts to the wall
/// and notifies everybody. A correction to a spelling is not news, and a form
/// that re-announced on every edit would turn the wall into something people
/// stop reading — so the switch is absent while editing, and this is what stops
/// it coming back.
void main() {
  Future<void> pump(WidgetTester tester, Widget form) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: form),
      ),
    ));
    await tester.pumpAndSettle();
  }

  for (final (name, logging, editing) in [
    ('circle', circle.debugProgramForm, circle.debugProgramEditForm),
    ('pocket', pocket.debugProgramForm, pocket.debugProgramEditForm),
  ]) {
    testWidgets('$name — logging offers the announce switch', (tester) async {
      await pump(tester, logging);
      expect(find.text('Log a program'), findsOneWidget);
      expect(find.text('Announce it on the wall'), findsOneWidget);
    });

    testWidgets('$name — editing does not', (tester) async {
      await pump(tester, editing);
      expect(find.text('Edit program'), findsOneWidget);
      expect(find.text('Announce it on the wall'), findsNothing);
    });

    testWidgets('$name — editing arrives with the programme already in it',
        (tester) async {
      await pump(tester, editing);
      // ⚠️ AN EMPTY EDIT FORM IS WORSE THAN NO EDIT FORM: it looks like a
      // working form and silently blanks the notes of whatever you save.
      expect(find.text('Dars-e-Quran'), findsOneWidget);
      expect(find.text('Held in the upper hall'), findsOneWidget);
    });
  }
}
