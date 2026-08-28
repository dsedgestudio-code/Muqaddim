import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/widgets/rename_sheet.dart';

/// [showRenameSheet]'s contract is "null means do not write".
///
/// Every caller fires its update unconditionally on a non-null result, so a
/// wrong null here either sends a pointless write or — worse for a NOT NULL,
/// UNIQUE column — sends a blank name. There are four ways out of the sheet and
/// only one of them may return a value.

/// Opens the sheet over a bare scaffold and exposes what it resolved to.
///
/// [done] separates "returned null" from "never returned", which a plain null
/// check cannot tell apart.
class _Harness {
  String? result;
  bool done = false;

  Future<void> open(WidgetTester tester, {required String initial}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showRenameSheet(
                context: context,
                title: 'Rename',
                label: 'Name',
                initial: initial,
              );
              done = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('a changed name comes back trimmed', (tester) async {
    final h = _Harness();
    await h.open(tester, initial: 'North Circle');

    await tester.enterText(find.byType(TextField), '  South Circle  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(h.done, isTrue);
    expect(h.result, 'South Circle');
  });

  testWidgets('the existing name comes back as null — no write', (tester) async {
    final h = _Harness();
    await h.open(tester, initial: 'North Circle');

    // Retyped identically, down to whitespace the user did not mean.
    await tester.enterText(find.byType(TextField), 'North Circle ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(h.done, isTrue);
    expect(h.result, isNull);
  });

  testWidgets('an emptied field comes back as null — never a blank name',
      (tester) async {
    final h = _Harness();
    await h.open(tester, initial: 'Gulshan');

    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(h.done, isTrue);
    expect(h.result, isNull);
  });

  testWidgets('dismissing the sheet discards the edit', (tester) async {
    final h = _Harness();
    await h.open(tester, initial: 'Gulshan');

    // A real change typed, then backed out of anyway.
    await tester.enterText(find.byType(TextField), 'Renamed');
    await tester.tapAt(const Offset(400, 40)); // the scrim above the sheet
    await tester.pumpAndSettle();

    expect(h.done, isTrue);
    expect(h.result, isNull);
  });
}
