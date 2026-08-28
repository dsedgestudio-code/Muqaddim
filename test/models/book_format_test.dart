import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/book.dart';

/// A PDF has no scarcity, and that one difference is where a shared model goes
/// wrong: lend the same file to six people and physical arithmetic reports
/// MINUS FIVE copies available. The view refuses to subtract for a PDF; these
/// pin the same rule on the client, so a UI change cannot bring it back.

Book _book({
  String format = 'physical',
  int total = 3,
  int onLoan = 0,
  int? available,
  String? pdfUrl,
}) =>
    Book.fromJson({
      'id': 'b-1',
      'title': 'Tafheem-ul-Quran',
      'author': 'Maududi',
      'total_copies': total,
      'copies_on_loan': onLoan,
      // The view never returns a negative for a PDF; passing one here proves
      // the client does not depend on the view being right.
      'copies_available': available ?? (total - onLoan),
      'format': format,
      'pdf_url': pdfUrl,
      'created_at': '2026-08-26T10:00:00Z',
    });

void main() {
  group('physical books have scarcity', () {
    test('availability counts down as copies go out', () {
      final b = _book(total: 3, onLoan: 1);
      expect(b.copiesAvailable, 2);
      expect(b.hasAvailableCopies, isTrue);
      expect(b.isFullyLoaned, isFalse);
      expect(b.availabilityLabel, '2 of 3 available');
    });

    test('every copy out means none can be issued', () {
      final b = _book(total: 2, onLoan: 2);
      expect(b.hasAvailableCopies, isFalse);
      expect(b.isFullyLoaned, isTrue);
      expect(b.availabilityLabel, 'All 2 copies out');
    });
  });

  group('PDFs have none', () {
    test('lending one never uses it up', () {
      // Six people hold it; a seventh can still be given it.
      final b = _book(format: 'pdf', total: 1, onLoan: 6, pdfUrl: 'https://x/y.pdf');
      expect(b.hasAvailableCopies, isTrue);
      expect(b.isFullyLoaned, isFalse);
      expect(b.availabilityLabel, 'PDF — unlimited');
    });

    test('a negative from the view is still never "fully loaned"', () {
      // Belt and braces: if the view were ever reverted to plain subtraction,
      // the client must not start refusing to lend a file.
      final b = _book(
        format: 'pdf',
        total: 1,
        onLoan: 6,
        available: -5,
        pdfUrl: 'https://x/y.pdf',
      );
      expect(b.isFullyLoaned, isFalse);
      expect(b.hasAvailableCopies, isTrue);
    });

    test('a PDF with no file uploaded cannot be lent', () {
      // The row legitimately exists in this state between insert and upload —
      // it is a catalogue entry nobody can open, and issuing it would send
      // someone a loan with nothing at the end of it.
      final b = _book(format: 'pdf', pdfUrl: null);
      expect(b.isPdfWithoutFile, isTrue);
      expect(b.hasAvailableCopies, isFalse);
      expect(b.availabilityLabel, 'PDF — no file uploaded');
    });

    test('an empty url counts as no file, not as a file', () {
      expect(_book(format: 'pdf', pdfUrl: '').isPdfWithoutFile, isTrue);
    });
  });

  group('format', () {
    test('defaults to physical when the column is missing', () {
      // A row read before 99j ran, or from the raw table.
      final b = Book.fromJson({
        'id': 'b-1',
        'title': 'x',
        'total_copies': 1,
        'created_at': '2026-08-26T10:00:00Z',
      });
      expect(b.isPhysical, isTrue);
      expect(b.isPdf, isFalse);
    });

    test('the two formats are mutually exclusive', () {
      expect(_book(format: 'pdf', pdfUrl: 'u').isPhysical, isFalse);
      expect(_book().isPdf, isFalse);
    });
  });
}
