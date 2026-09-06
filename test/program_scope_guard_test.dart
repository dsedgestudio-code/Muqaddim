import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every programme insert must set `scope`.
///
/// ⚠️ THIS IS THE TEST THAT WOULD HAVE CAUGHT A LIVE, TOTAL OUTAGE.
///
/// Patch 129 added `programs.scope` with a DEFAULT of `'org'` and the CHECK
/// constraint `programs_scope_matches_ids`, which forbids `'org'` alongside a
/// `circle_id` or a `pocket_id`. Both app-side row builders were written
/// before 129 and never learned about the column, so from the day 129 shipped:
///
///   • a Circle In-Charge logging a programme → 23514
///   • a Pocket In-Charge logging a programme → 23514
///
/// Only the Nazim's organisation-wide programme — the one case with no ids —
/// still inserted. Nothing in the app reported the cause; the screens showed a
/// generic save failure, and `flutter analyze` and 807 green unit tests were
/// all perfectly happy, because the contract that broke lives in Postgres.
///
/// A guard, not a mock: the fact is in the repository, so the test reads the
/// repository. No database, no credentials, runs in the default suite.
void main() {
  test('every programme insert sets scope', () {
    final offenders = <String>[];
    var found = 0;

    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))) {
      final src = f.readAsStringSync();
      if (!src.contains("from('programs').insert")) continue;
      found++;
      // The row map is built a few lines above the insert, so the check is
      // per FILE rather than per statement. A file that inserts programmes
      // and never mentions the column is the defect; anything finer would be
      // parsing Dart to catch a one-line omission.
      if (!src.contains("'scope'")) offenders.add(f.path);
    }

    expect(found, greaterThan(0),
        reason: "no programme inserts found — has `from('programs').insert` "
            'been renamed or wrapped? If so this guard is now inert, which is '
            'the failure mode it exists to prevent.');
    expect(offenders, isEmpty,
        reason: 'These files insert into `programs` without setting `scope`. '
            "The column defaults to 'org' and "
            '`programs_scope_matches_ids` rejects any row that carries an id '
            'with it, so every insert from these files fails with 23514.');
  });
}
