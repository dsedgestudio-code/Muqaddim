import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/collection_provider.dart';
import 'package:muqaddim/widgets/month_chips.dart';

/// Collection is filed by (month, year), and the two things that can go wrong
/// are both silent:
///
///  * an off-by-one in month naming files December's money under November;
///  * a closed-month rejection read as a generic failure tells the user to
///    "try again" forever on a month that will never accept a write.
///
/// Both are pinned here. The upsert behaviour itself lives in the database
/// (`UNIQUE (muawein_id, month, year)`) and is not re-tested in Dart.

void main() {
  group('MonthChips.nameOf', () {
    test('is 1-based, matching the month column', () {
      // The `month` column is CHECK (month BETWEEN 1 AND 12) and Dart's own
      // DateTime.month is 1-based too. Nothing converts, so nothing may drift.
      expect(MonthChips.nameOf(1), 'Jan');
      expect(MonthChips.nameOf(8), 'Aug');
      expect(MonthChips.nameOf(12), 'Dec');
    });

    test('agrees with DateTime for the current month', () {
      final now = DateTime.now();
      const names = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      expect(MonthChips.nameOf(now.month), names[now.month - 1]);
    });

    test('clamps instead of throwing on a bad index', () {
      // A CHECK constraint stops these reaching the database, but a render
      // crash mid-list is a worse failure than a wrong label.
      expect(MonthChips.nameOf(0), 'Jan');
      expect(MonthChips.nameOf(13), 'Dec');
    });
  });

  group('isClosedMonthError', () {
    test('recognises the guard trigger message', () {
      // Raised by guard_closed_month as:
      //   'Month %-% is closed. Ask the Nazim to unlock it.'
      expect(
        isClosedMonthError(
            Exception('PostgrestException: Month 2026-8 is closed. '
                'Ask the Nazim to unlock it.')),
        isTrue,
      );
    });

    test('does not swallow unrelated failures', () {
      // These must NOT read as "closed month", or a real bug gets reported to
      // the user as a locked period and never investigated.
      expect(isClosedMonthError(Exception('duplicate key value 23505')), isFalse);
      expect(
        isClosedMonthError(Exception('new row violates row-level security')),
        isFalse,
      );
      expect(isClosedMonthError(Exception('SocketException: failed host lookup')),
          isFalse);
    });
  });

  group('Muawein.fromJson', () {
    Map<String, dynamic> row({
      String type = 'aanat',
      Object? circles = const {'name': 'Central Circle'},
      bool active = true,
    }) =>
        {
          'id': 'mu-1',
          'roofka_id': 'prof-1',
          'circle_id': 'c-1',
          'name': 'Bilal Ahmed',
          'type': type,
          'is_active': active,
          'circles': circles,
        };

    test('reads the embedded circle name', () {
      final m = Muawein.fromJson(row());
      expect(m.circleName, 'Central Circle');
      expect(m.collectsAanat, isTrue);
    });

    test('a missing circle embed degrades rather than throwing', () {
      // The roster groups by circle name; a null here must not take the whole
      // Aanat tab down.
      expect(Muawein.fromJson(row(circles: null)).circleName, 'Circle');
    });

    test('only aanat and both collect Aanat', () {
      // A fund-only Muawein must not appear on the Aanat roster, or they show
      // permanently unpaid for something they never collect.
      expect(Muawein.fromJson(row(type: 'aanat')).collectsAanat, isTrue);
      expect(Muawein.fromJson(row(type: 'both')).collectsAanat, isTrue);
      expect(Muawein.fromJson(row(type: 'fund')).collectsAanat, isFalse);
    });
  });

  group('AanatEntry.fromJson', () {
    test('a zero amount is a real record, not a missing one', () {
      // Zero means "asked, nothing came in". That is different from having no
      // row at all, and the roster shows them the same way but the month is
      // done rather than outstanding.
      final e = AanatEntry.fromJson({
        'id': 'a-1',
        'muawein_id': 'mu-1',
        'month': 8,
        'year': 2026,
        'amount': 0,
        'collected_on': '2026-08-26',
      });
      expect(e.amount, 0);
      expect(e.month, 8);
      expect(e.year, 2026);
    });

    test('numeric columns arrive as num and become double', () {
      final e = AanatEntry.fromJson({
        'id': 'a-1',
        'muawein_id': 'mu-1',
        'month': 8,
        'year': 2026,
        'amount': 500,
        'collected_on': '2026-08-26',
      });
      expect(e.amount, isA<double>());
      expect(e.amount, 500.0);
    });
  });

  group('FinanceMember.fromJson', () {
    test('splits Rufaqa from Karkunan', () {
      FinanceMember of(String type) => FinanceMember.fromJson({
            'id': 'fm-1',
            'name': 'Ayesha',
            'member_type': type,
            'is_active': true,
          });
      expect(of('rufaqa').isRufaqa, isTrue);
      expect(of('karkunan').isRufaqa, isFalse);
    });
  });
}
