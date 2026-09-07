import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every key a summary provider reads must be a column the RPC returns.
///
/// ── WHY THIS EXISTS ───────────────────────────────────────────────────────
///
/// This failure mode has now produced two bugs and ten wrong figures, and both
/// times the app looked completely healthy:
///
///   · `monthly_report_full` — five keys the Dart asked for did not exist, so
///     the monthly statement would have printed zero Aanat, zero Fund, zero
///     Zaati and zero Markaz on a permanent financial record.
///   · `bazm_dashboard_summary` — `pending_expense_count` for `pending_count`,
///     so the Bazm dashboard reported no pocket expenses awaiting review,
///     always. Reviewing them is the entire job of that role.
///
/// A key that does not exist is null, and every one of these providers coerces
/// null to 0. There is no error, no empty state, no log line — just a
/// confident, wrong number. `flutter analyze` cannot see it, and neither can
/// any test that builds its own fixture, because a fixture written from the
/// Dart's expectations agrees with the bug.
///
/// So the SQL is the fixture. This reads the function's declared output columns
/// out of the patch and checks the Dart against them.
void main() {
  /// ⚠️ IN PATCH ORDER, NOT ALPHABETICAL ORDER, AND THE LAST DEFINITION WINS.
  ///
  /// These files are append-only history: `107` redefines a function `99d`
  /// created, and the database ends up with `107`'s version. A check that
  /// reads the FIRST definition it finds is reading history rather than the
  /// schema — this test did exactly that and reported `circle_leaderboard` as
  /// returning `position`, which has not been true since `107`.
  ///
  /// Plain string sort is wrong too: it puts `100` before `99`. The real order
  /// is numeric prefix, then letter suffix — `99` → `99a` → `99z` → `100`.
  int patchRank(String path) {
    final name = path.split(RegExp(r'[\\/]')).last;
    final m = RegExp(r'^(\d+)([a-z]*)').firstMatch(name);
    if (m == null) return 1 << 20; // unnumbered helpers sort last
    final n = int.parse(m.group(1)!);
    final suffix = m.group(2)!;
    final s = suffix.isEmpty ? 0 : suffix.codeUnitAt(0) - 96;
    return n * 100 + s;
  }

  final files = Directory('supabase')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.sql'))
      .toList()
    ..sort((a, b) => patchRank(a.path).compareTo(patchRank(b.path)));

  final sql = files
      .map((f) => f.readAsStringSync().replaceAll('\r\n', '\n'))
      .join('\n');

  /// The LAST definition of a function, which is the one the database has.
  ///
  /// Anchored on `CREATE`, because `REVOKE EXECUTE ON FUNCTION x` and
  /// `GRANT EXECUTE ON FUNCTION x` follow every definition — a bare
  /// `lastIndexOf('FUNCTION x')` lands on the GRANT and reads past the end of
  /// the body into whatever function comes next.
  String fromLastDefinition(String fn) {
    final at =
        sql.lastIndexOf(RegExp('CREATE (?:OR REPLACE )?FUNCTION $fn\\b'));
    expect(at, isNot(-1), reason: '$fn is not defined in supabase/');
    return sql.substring(at);
  }

  /// The column names a `RETURNS TABLE (...)` function declares.
  Set<String> returnsTableColumns(String fn) {
    final block = RegExp(r'RETURNS TABLE\s*\(([\s\S]*?)\)\s*(?:AS|LANGUAGE)')
        .firstMatch(fromLastDefinition(fn))
        ?.group(1);
    expect(block, isNotNull, reason: '$fn no longer RETURNS TABLE');

    // Split on commas, not on lines. `102` declares one column per line and
    // `107` declares all four on one — a line-anchored pattern reads the
    // single-line form as a single column and then reports every other key as
    // missing, which is a false alarm that looks exactly like a real one.
    return block!
        .split(',')
        .map((part) =>
            RegExp(r'([a-z_][a-z0-9_]*)\s+\w').firstMatch(part.trim())?.group(1))
        .whereType<String>()
        .toSet();
  }

  /// The SQL body of a function — between `AS $$` and the closing `$$` — as
  /// opposed to [returnsTableColumns], which only reads the declared shape.
  /// Some contracts are not about which columns exist but about what a
  /// column's VALUE is: `leaderboard_members` and `leaderboard_circles`
  /// declare byte-identical `RETURNS TABLE`s, so the shape check above cannot
  /// tell the live board's hardcoded constants apart from the sealed board's
  /// real figures. Only the body can.
  String functionBody(String fn) {
    final body = RegExp(r'AS \$\$([\s\S]*?)\$\$\s*LANGUAGE')
        .firstMatch(fromLastDefinition(fn))
        ?.group(1);
    expect(body, isNotNull,
        reason: '$fn body not found between AS \$\$ and \$\$ LANGUAGE');
    return body!;
  }

  /// The `['key']` literals a Dart function body reads.
  Set<String> keysReadBy(String file, String marker) {
    // ⚠️ NORMALISE THE LINE ENDINGS FIRST. `git config core.autocrlf` is true
    // on the owner's machine, so a checked-out file may hold CRLF — and the
    // `\n}\n` below then matches NOTHING, `end` comes back -1, and the scan
    // runs to the end of the file picking up every key in it. That is not a
    // parse failure anybody sees: it reports the extra keys as "the Dart reads
    // a column the RPC does not return", which is word for word what a real
    // drift looks like. This test cried wolf on three RPCs that were fine.
    final text = File(file).readAsStringSync().replaceAll('\r\n', '\n');
    final from = text.indexOf(marker);
    expect(from, isNot(-1), reason: '$marker has moved in $file');

    // To the end of that function — the next line that starts at column 0
    // and is not part of the body.
    final rest = text.substring(from);
    final end = rest.indexOf('\n}\n');
    final body = end == -1 ? rest : rest.substring(0, end);

    return RegExp(r"""\[\s*'([a-z_][a-z0-9_]*)'\s*\]""")
        .allMatches(body)
        .map((m) => m.group(1)!)
        .toSet();
  }

  void check(String fn, String file, String marker) {
    test('$fn: the Dart reads only columns it returns', () {
      final declared = returnsTableColumns(fn);
      final read = keysReadBy(file, marker);
      expect(read, isNotEmpty, reason: 'found no keys — the parse is wrong');
      expect(
        read.difference(declared),
        isEmpty,
        reason: '\n$fn returns: ${declared.toList()..sort()}\n'
            'A key it does not return reads as null, and every one of these '
            'providers turns null into 0. The screen shows a confident zero.',
      );
    });
  }

  check('nazim_summary', 'lib/providers/nazim_provider.dart',
      'Future<NazimSummary> nazimSummary');
  // The third one this caught: it returns `rank_position`, and the Dart read
  // `position`, so every row on the member leaderboard ranked zero.
  // `circle_leaderboard` was deleted in patch 164 — a second member ranking
  // that nothing rendered and that used RANK(), so it could tie. The board the
  // app really reads is checked against the live database in
  // `test/integration/shapes_test.dart`, and its parser in
  // `test/providers/leaderboard_test.dart`.
  check('circle_summary', 'lib/providers/circle_ic_provider.dart',
      'Future<CircleSummary> circleSummary');
  check('pocket_summary', 'lib/providers/pocket_ic_provider.dart',
      'Future<PocketSummary> pocketSummary');

  /// `bazm_dashboard_summary` returns a single JSON object rather than a table,
  /// so its keys come from `json_build_object`. It is the one that was wrong.
  test('bazm_dashboard_summary: the Dart reads only keys it returns', () {
    final body = RegExp(r'json_build_object\(([\s\S]*?)\);')
        .firstMatch(fromLastDefinition('bazm_dashboard_summary'))
        ?.group(1);
    expect(body, isNotNull,
        reason: 'bazm_dashboard_summary no longer builds a json object');

    final declared =
        RegExp("'([a-z_]+)'").allMatches(body!).map((m) => m.group(1)!).toSet();
    final read = keysReadBy(
        'lib/providers/bazm_provider.dart', 'Future<BazmSummary> bazmSummary');

    expect(read.difference(declared), isEmpty,
        reason: '\nreturns: ${declared.toList()..sort()}\n'
            'This is the check that would have caught the Bazm dashboard '
            'reporting zero pending expenses forever.');
  });

  group('leaderboard boards', () {
    // Every key LeaderboardStanding.fromJson reads. If 118 is edited and a
    // column renamed, this fails instead of the app silently reading null and
    // coercing it to 0 — the failure mode behind 107, monthly_report_full and
    // bazm_dashboard_summary.
    const keys = {
      'rank_position',
      'prev_rank_position',
      'entity_id',
      'display_name',
      'avatar_url',
      'streak',
      'consistency',
      'is_ranked',
      'is_mine',
    };

    for (final fn in [
      'leaderboard_circles',
      'leaderboard_pockets',
      'leaderboard_members',
    ]) {
      test('$fn returns every key the model reads', () {
        expect(returnsTableColumns(fn), containsAll(keys));
      });

      test('$fn returns no points column', () {
        final cols = returnsTableColumns(fn);
        expect(cols.where((c) => c.contains('point') || c.contains('necki')),
            isEmpty,
            reason: 'CLAUDE.md rule 21 — points are never on a leaderboard');
      });
    }

    // `leaderboard_members` and `leaderboard_circles` declare the exact same
    // nine-column `RETURNS TABLE` — the check above cannot tell them apart.
    // But two of those columns carry opposite meanings depending on which
    // function sent them, and `LeaderboardStanding.fromJson` is board-agnostic
    // (no branch on which board a row came from), so nothing in the Dart
    // enforces this — only the SQL body does. This is that pin.
    test(
        'leaderboard_members hardcodes prev_rank_position and consistency — '
        'a climb or "NEW" indicator built on prevRankPosition would mark '
        'every member a permanent debut, because that column is a constant '
        'on this board, not a debut marker', () {
      final body = functionBody('leaderboard_members');
      expect(body, contains('NULL::int'),
          reason: 'leaderboard_members must keep sending a hardcoded '
              'NULL::int for prev_rank_position — that board is live, not '
              'sealed, so it has no previous reveal to compare against. If '
              'this now selects a real column, every doc comment on '
              'LeaderboardStanding.prevRankPosition describing this as a '
              'permanent constant is wrong, and a climb/"NEW" indicator that '
              'trusted the null would misfire.');
      expect(body, contains('0::numeric'),
          reason: 'leaderboard_members must keep sending a hardcoded '
              '0::numeric for consistency — it is not a measurement on this '
              'board. If this now selects a real column, a consistency badge '
              'built on the member board would show a real rate where the '
              'model documents a constant.');
    });

    test(
        'leaderboard_circles selects real prev_rank_position and consistency '
        'values, not the member board\'s hardcodes', () {
      final body = functionBody('leaderboard_circles');
      expect(body, contains('ls.prev_rank_position'),
          reason: 'leaderboard_circles must read prev_rank_position off the '
              'sealed snapshot (ls.prev_rank_position), not hardcode it — '
              'null on this board genuinely means "first tracked period".');
      expect(body, contains('ls.consistency'),
          reason: 'leaderboard_circles must read consistency off the sealed '
              'snapshot (ls.consistency), not hardcode it — it is a real '
              'share of members with a live streak.');
    });
  });
}
