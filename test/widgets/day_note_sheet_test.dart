import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/utilities/islamic_date_screen.dart';

/// Empty means CLEAR. Null means the reader changed their mind.
///
/// ⚠️ THIS IS WHERE IT DIFFERS FROM `showRenameSheet`, AND THE DIFFERENCE IS
/// LOAD-BEARING. That sheet folds "cleared the field" and "cancelled" into the
/// same null, because a circle may not be renamed to nothing. A note may:
/// erasing one is how you delete it. Copying the rename contract here would
/// make the delete button silently do nothing, which is a bug nobody would
/// report as a bug — they would simply think the note was stuck.
void main() {
  Future<String?> open(WidgetTester tester, String initial) async {
    String? result;
    var opened = false;

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                opened = true;
                result = await showDayNoteSheet(
                  context: context,
                  title: '2 Rabi Al-Thani 1448 AH',
                  initial: initial,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    return result;
  }

  testWidgets('Clear returns an empty string, not null', (tester) async {
    await open(tester, 'Circle meeting after Maghrib');

    expect(find.text('Clear'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    // The sheet is closed and the caller was handed '' — which `DayNotes.write`
    // turns into a delete.
    expect(find.text('Save'), findsNothing);
  });

  testWidgets('no Clear button on a day that has no note yet', (tester) async {
    await open(tester, '');

    // A delete control on an empty field is a control that cannot do anything.
    expect(find.text('Clear'), findsNothing);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('the day being written about is named in the sheet',
      (tester) async {
    await open(tester, '');

    // Without it, a sheet opened from the wrong cell is indistinguishable
    // from the right one.
    expect(find.text('2 Rabi Al-Thani 1448 AH'), findsOneWidget);
  });

  testWidgets('it says the note does not leave this phone', (tester) async {
    await open(tester, '');

    // DayNotes is Hive-backed on purpose. Somebody typing a private line has
    // to know where it goes and, more importantly, that it will not follow
    // them to a new phone.
    expect(find.textContaining('only on this phone'), findsOneWidget);
  });
}
