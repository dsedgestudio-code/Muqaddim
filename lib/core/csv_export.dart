import 'dart:io';

import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/org_member.dart';

/// Turn rows into a CSV file and hand it to the system share sheet.
///
/// CLAUDE.md rule 4 puts an export button on every list screen, so this is the
/// one implementation behind all of them. Callers pass plain values; the `csv`
/// package handles quoting, embedded commas, newlines and quotes-inside-quotes,
/// which is exactly the part that is tedious to get right by hand.
///
/// [rows] must include the header row as `rows.first` — keeping the header
/// with the data means a caller cannot accidentally emit columns in one order
/// and label them in another.
///
/// Returns false when there was nothing to export.
Future<bool> exportCsv({
  required String fileName,
  required List<List<Object?>> rows,
  String? shareText,
}) async {
  // A file with only headers is worse than no file — the button is disabled for
  // this case, but a race (last row deleted mid-tap) can still land here.
  if (rows.length < 2) return false;

  // Excel and Google Sheets both read \r\n reliably; a bare \n makes some
  // Windows tools show the whole file as one line.
  final csv = const ListToCsvConverter(eol: '\r\n').convert(rows);

  // Temporary, not documents: this is a hand-off to another app, not a file the
  // user manages inside Muqaddim. The OS reclaims it.
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${_safeName(fileName)}');
  // The BOM is what makes Excel open UTF-8 as UTF-8. Without it, Urdu names and
  // the app's own en-dashes arrive as mojibake — and the export is mostly names.
  await file.writeAsString('﻿$csv');

  // share_plus 9.x API. The `SharePlus.instance.share(ShareParams(...))` form
  // is 10.0+ and does not exist here — see pubspec.lock before changing this.
  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'text/csv')],
    text: shareText,
  );
  return true;
}

/// A date stamp for export filenames: `members-2026-08-26.csv`.
String csvFileName(String prefix) {
  final d = DateTime.now();
  final mm = d.month.toString().padLeft(2, '0');
  final dd = d.day.toString().padLeft(2, '0');
  return '$prefix-${d.year}-$mm-$dd.csv';
}

/// Pocket and circle names reach filenames, and they are free text — a slash
/// would silently write into a different directory, or fail.
String _safeName(String name) =>
    name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');

/// Rows for an `org_members` export, header included.
///
/// One shape for pocket and circle rosters both, so the two exports cannot
/// drift into different column orders for the same data.
///
/// `dormant_email` is deliberately absent: it is a reserved login handle, not
/// contact detail, and a shared spreadsheet is the wrong place for it.
/// `necki_points` is absent because it is private (CLAUDE.md rule 21) and
/// `org_members_view` does not even expose the column.
List<List<Object?>> orgMemberCsvRows(List<OrgMember> members) => [
      const [
        'Name',
        'Phone',
        'Address',
        'Has app account',
        'Streak',
        'Longest streak',
        'Last attended',
        'Joined',
      ],
      for (final m in members)
        [
          m.fullName,
          m.phone ?? '',
          m.address ?? '',
          m.hasAppAccount ? 'Yes' : 'No',
          m.streak,
          m.longestStreak,
          csvDate(m.lastAttended),
          csvDate(m.joinedDate),
        ],
    ];

/// ISO, not the display format: a spreadsheet sorts `2026-08-26` correctly and
/// `26/8/2026` alphabetically.
String csvDate(DateTime? d) =>
    d == null ? '' : d.toIso8601String().split('T').first;
