import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/library/books_screen.dart';
import 'package:muqaddim/models/book.dart';

/// [BookFormSheet]'s draft is what `saveBookDraft` writes, so anything wrong
/// in it lands in the database.
///
/// Two rules matter. Format is chosen once — offering it on an existing book
/// would let a stale draft flip a lent-out physical book into a file. And a
/// PDF must never carry a copies number: the field is not rendered for one, so
/// its controller still holds whatever it was seeded with, and passing that
/// through would give a file the scarcity 99j exists to remove.

Book _pdf() => Book.fromJson({
      'id': 'b-1',
      'title': 'Tafheem-ul-Quran',
      'total_copies': 1,
      'format': 'pdf',
      'pdf_url': 'https://x/b-1-3f9a2b7c1d.pdf',
      'created_at': '2026-08-26T10:00:00Z',
    });

Book _physical() => Book.fromJson({
      'id': 'b-2',
      'title': 'Seerat',
      'total_copies': 4,
      'copies_on_loan': 2,
      'copies_available': 2,
      'created_at': '2026-08-26T10:00:00Z',
    });

/// Opens the sheet over a bare scaffold and keeps what it resolved to.
class _Harness {
  BookDraft? result;

  Future<void> open(WidgetTester tester, {Book? existing}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showModalBottomSheet<BookDraft>(
                context: context,
                isScrollControlled: true,
                builder: (_) => BookFormSheet(existing: existing),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// The sheet is taller than the 800x600 test surface, so Save has to be
  /// scrolled to before it can be tapped.
  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('a new book starts physical and asks for a copy count',
      (tester) async {
    final h = _Harness();
    await h.open(tester);

    expect(find.text('Copies held'), findsOneWidget);
    expect(find.text('On the shelf'), findsOneWidget);
  });

  testWidgets('choosing PDF drops the copies field for the file field',
      (tester) async {
    final h = _Harness();
    await h.open(tester);

    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();

    // Absent, not disabled: a greyed-out "1" invites the question of what it
    // means for a file.
    expect(find.text('Copies held'), findsNothing);
    expect(find.text('No file yet'), findsOneWidget);
  });

  testWidgets('a PDF draft carries one copy, never the seeded field',
      (tester) async {
    final h = _Harness();
    await h.open(tester);

    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Fiqh');
    await h.save(tester);

    expect(h.result, isNotNull);
    expect(h.result!.format, 'pdf');
    expect(h.result!.totalCopies, 1);
  });

  testWidgets('an existing book cannot change format', (tester) async {
    final h = _Harness();
    await h.open(tester, existing: _pdf());

    expect(find.byType(SegmentedButton<String>), findsNothing);
    expect(find.text('PDF book'), findsOneWidget);

    await h.save(tester);
    expect(h.result!.format, 'pdf');
  });

  testWidgets('copies cannot drop below what is already out', (tester) async {
    final h = _Harness();
    await h.open(tester, existing: _physical());

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Copies held'), '1');
    await h.save(tester);

    // Two are on loan, so the sheet must refuse and stay open.
    expect(h.result, isNull);
    expect(find.textContaining('2 currently on loan'), findsOneWidget);
  });
}
