import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No subscription may ask to be woken by every halqa in the country.
///
/// ── ⚠️ WHAT THIS GUARDS, AND WHY A COMMENT COULD NOT ──────────────────────
///
/// Supabase authorises every Postgres Changes event against every subscriber
/// SEPARATELY: one insert with N subscribers costs N authorisation reads, on a
/// single thread, so more compute does not help. Supabase's own guidance is to
/// leave Postgres Changes behind past roughly 3,000 subscribers on the same
/// change.
///
/// A halqa is hundreds of people. Every halqa at once is not. So the whole
/// question of whether this app can use the realtime mechanism it is built on
/// comes down to one property — that no subscription is unfiltered — and that
/// property is invisible at every call site, because an unfiltered
/// subscription behaves perfectly until the second tenant arrives.
///
/// Six of these were written deliberately, with comments explaining that the
/// list was org-wide and had no scope to filter by. Every one of those
/// comments was true when there was one halqa. None survived the tier ladder,
/// and nothing failed when they stopped being true.
void main() {
  final exempt = <String, String>{
    // The owner's rule: everything is isolated EXCEPT the library. A librarian
    // works a queue that crosses halqas on purpose, so scoping this one would
    // break the feature rather than protect it.
    'book_requests': 'the library is cross-tenant by the owner\'s rule',
    // ⚠️ NOT AN EXEMPTION SO MUCH AS A DEBT. `org_settings` is a flat
    // key/value table with NO halqa_id, so there is nothing to filter on. It
    // also carries `ramadan_start`, `eid_ul_fitr`, `eid_ul_adha` and the
    // prayer coordinates — which means one Nazim's declaration currently
    // reaches every halqa in the country. Scoping the subscription is the
    // small half of that problem; the table needs a halqa_id.
    'org_settings': 'no halqa_id column exists to filter on — see the note',
  };

  test('every realtime subscription is scoped to one tenant', () {
    final offenders = <String>[];

    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))) {
      final source = file.readAsStringSync();

      // Whole call, however it is wrapped — these span one to four lines.
      for (final m in RegExp(r'refreshOnChange\(\s*ref\s*,(.*?)\);',
              dotAll: true)
          .allMatches(source)) {
        final args = m.group(1)!;
        final table = RegExp(r"table:\s*'([a-z_]+)'").firstMatch(args)?.group(1);
        if (table == null) continue;
        if (exempt.containsKey(table)) continue;
        if (args.contains('filter:')) continue;

        final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
        offenders.add('${file.path}:$line subscribes to all of "$table"');
      }
    }

    expect(offenders, isEmpty,
        reason: 'An unfiltered subscription is woken by every halqa in the '
            'country, and each wake-up costs one authorisation read PER '
            'SUBSCRIBER on a single thread.\n\n'
            'Use refreshOnMyHalqaChange(ref, table: ...) instead, or pass a '
            'filter whose column is already tenant-unique (circle_id, '
            'pocket_id, program_id, an id). If the table genuinely has no '
            'halqa_id, add it to `exempt` above WITH the reason.\n\n'
            '${offenders.join('\n')}');
  });
}
