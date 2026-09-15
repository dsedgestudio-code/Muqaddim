import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `'org'` always meant *halqa* — a name one rung off since the beginning.
///
/// ── ⚠️ THE RENAME WAS FREE EXACTLY ONCE ───────────────────────────────────
///
/// `wall_posts.wall_type` and `programs.scope` both carried `'org'` for what
/// the UI called "Jamiat". Measured against production on 2026-09-15: **zero
/// live rows used it** — one wall post existed and it was a circle post. So
/// the migration was empty, and every week of real use would have made it
/// dearer.
///
/// That window is now closed behind us, and this file is what keeps it shut:
/// the next person to add a halqa-wide wall post or programme will copy the
/// nearest example, and the nearest example must not say `'org'`.
void main() {
  test('⚠️ no Dart file sends the old scope value', () {
    final offenders = <String>[];

    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsStringSync().split('\n');
      for (var i = 0; i < lines.length; i++) {
        final code = lines[i].trimLeft();
        // A comment may quote the old name while explaining the rename.
        if (code.startsWith('//')) continue;
        if (code.contains("'org'")) {
          offenders.add('${f.path}:${i + 1}  ${code.trim()}');
        }
      }
    }

    expect(offenders, isEmpty,
        reason: "'org' is the old name for the halqa scope. Use 'halqa'.");
  });

  test('patch 198 exists and names all three enums', () {
    final f = File('supabase/198_org_means_halqa.sql');
    expect(f.existsSync(), isTrue,
        reason: 'the rename patch is the thing this file guards');

    final sql = f.readAsStringSync();
    for (final table in const ['wall_posts', 'programs', 'tasks']) {
      expect(sql, contains(table),
          reason: '$table carries a scope that said org');
    }
    expect(sql, contains("'halqa'"));
  });
}
