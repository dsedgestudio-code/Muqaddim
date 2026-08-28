import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/book_loan.dart';

/// Overdue drives the red on the dashboard, the count on the tile and the
/// order of the chase list. Two ways to get it wrong, both quiet: a returned
/// book that still reads as late, and a loan with no due date that reads as
/// late forever.

BookLoan _loan({
  String? due,
  String? returned,
  bool isReturned = false,
  String issued = '2026-08-01',
}) =>
    BookLoan.fromJson({
      'id': 'l-1',
      'book_id': 'b-1',
      'books': {'title': 'Tafheem'},
      'borrower_type': 'org_member',
      'borrower_id': 'om-1',
      'borrower_name': 'Bilal Ahmed',
      'issued_by': 'p-1',
      'issued_at': issued,
      'due_date': due,
      'returned_at': returned,
      'is_returned': isReturned,
      'created_at': '2026-08-01T10:00:00Z',
    });

void main() {
  group('isOverdue', () {
    test('a past due date on an open loan is overdue', () {
      expect(_loan(due: '2020-01-01').isOverdue, isTrue);
    });

    test('a returned book is never overdue, however late it was', () {
      // Otherwise the chase list keeps books that are already back on the
      // shelf, and the librarian learns to ignore it.
      expect(
        _loan(due: '2020-01-01', returned: '2026-08-20', isReturned: true)
            .isOverdue,
        isFalse,
      );
    });

    test('no due date is never overdue', () {
      // due_date is nullable — an indefinite loan is a real thing, and
      // treating a missing date as "due at the epoch" would flag every one.
      expect(_loan().isOverdue, isFalse);
      expect(_loan(due: null).isOverdue, isFalse);
    });

    test('a future due date is not overdue', () {
      final future = DateTime.now().add(const Duration(days: 30));
      expect(
        _loan(due: future.toIso8601String().split('T').first).isOverdue,
        isFalse,
      );
    });
  });

  group('daysOverdue', () {
    test('is zero when not overdue, so callers need no guard', () {
      expect(_loan().daysOverdue, 0);
      expect(_loan(due: '2099-01-01').daysOverdue, 0);
      expect(
        _loan(due: '2020-01-01', returned: '2026-08-20', isReturned: true)
            .daysOverdue,
        0,
      );
    });

    test('counts days past the due date', () {
      final due = DateTime.now().subtract(const Duration(days: 5));
      final l = _loan(due: due.toIso8601String().split('T').first);
      // Day boundaries make this 4 or 5 depending on the clock; the point is
      // that it is a small positive number, not zero and not a huge one.
      expect(l.daysOverdue, inInclusiveRange(4, 5));
    });
  });

  group('borrower', () {
    test('an org_member without an app account still holds a loan', () {
      // Rule 20: most pocket members have no profile. The loan is to the
      // person on the roster either way, and borrower_name is denormalised so
      // the record survives them being deactivated.
      final l = _loan();
      expect(l.borrowerType, 'org_member');
      expect(l.borrowerHasAccount, isFalse);
      expect(l.borrowerName, 'Bilal Ahmed');
    });
  });
}
