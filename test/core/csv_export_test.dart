import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/csv_export.dart';
import 'package:muqaddim/models/org_member.dart';

/// The export is the one place app data leaves the app, so two things matter:
/// the columns must match their headers, and the fields the org actually uses —
/// Urdu names, addresses with commas, notes with quotes — must survive.
///
/// [exportCsv] itself touches the filesystem and the share sheet, so it is not
/// tested here. [orgMemberCsvRows] is the part that decides what goes out.

OrgMember _member({
  String name = 'Bilal Ahmed',
  String? phone,
  String? address,
  String? profileId,
  int streak = 0,
  int longestStreak = 0,
  DateTime? lastAttended,
  DateTime? joinedDate,
}) =>
    OrgMember(
      id: 'om-1',
      profileId: profileId,
      memberType: 'pocket',
      pocketId: 'pk-1',
      fullName: name,
      phone: phone,
      address: address,
      isActive: true,
      streak: streak,
      longestStreak: longestStreak,
      lastAttended: lastAttended,
      joinedDate: joinedDate,
    );

void main() {
  group('orgMemberCsvRows', () {
    test('every data row has exactly as many cells as the header', () {
      final rows = orgMemberCsvRows([
        _member(),
        _member(name: 'Ayesha', phone: '0300', address: 'Block C'),
      ]);

      expect(rows.length, 3); // header + 2
      final width = rows.first.length;
      for (final r in rows.skip(1)) {
        expect(r.length, width,
            reason: 'a row drifted out of step with the header');
      }
    });

    test('nulls become empty cells, never the string "null"', () {
      final rows = orgMemberCsvRows([_member()]);
      final row = rows[1];

      // phone, address and both dates are unset on this member.
      expect(row, isNot(contains('null')));
      expect(row[1], '');
      expect(row[2], '');
      expect(row[6], '');
      expect(row[7], '');
    });

    test('an account-less member exports as No, not as blank', () {
      // Rule 20: no app account is the normal case for a pocket member. A
      // blank cell here would read as missing data rather than a stated fact.
      expect(orgMemberCsvRows([_member()])[1][3], 'No');
      expect(orgMemberCsvRows([_member(profileId: 'p1')])[1][3], 'Yes');
    });

    test('dates export ISO so a spreadsheet sorts them', () {
      final rows = orgMemberCsvRows([
        _member(
          lastAttended: DateTime(2026, 8, 9),
          joinedDate: DateTime(2026, 1, 12),
        )
      ]);
      // Not 9/8/2026 — that sorts alphabetically and puts 9 after 10.
      expect(rows[1][6], '2026-08-09');
      expect(rows[1][7], '2026-01-12');
    });

    test('streaks export as numbers, not text', () {
      // A quoted "5" will not SUM in a spreadsheet, and the whole point of the
      // streak columns is totalling them.
      final rows = orgMemberCsvRows([_member(streak: 5, longestStreak: 12)]);
      expect(rows[1][4], isA<int>());
      expect(rows[1][5], 12);
    });

    test('a name or address with a comma stays one cell', () {
      // Not escaping — that is the csv package's job — but proof the value is
      // handed over whole rather than pre-split.
      final rows = orgMemberCsvRows([
        _member(name: 'Ahmed, Bilal', address: 'House 4, Block C'),
      ]);
      expect(rows[1][0], 'Ahmed, Bilal');
      expect(rows[1][2], 'House 4, Block C');
    });
  });

  group('csvDate', () {
    test('null is an empty cell', () => expect(csvDate(null), ''));
    test('drops the time part', () {
      expect(csvDate(DateTime(2026, 8, 26, 14, 30)), '2026-08-26');
    });
  });

  group('csvFileName', () {
    test('stamps the date and keeps the .csv extension', () {
      final name = csvFileName('pocket-members');
      expect(name, startsWith('pocket-members-'));
      expect(name, endsWith('.csv'));
      expect(RegExp(r'\d{4}-\d{2}-\d{2}\.csv$').hasMatch(name), isTrue);
    });
  });
}
