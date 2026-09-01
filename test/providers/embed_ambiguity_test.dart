import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Fails when a PostgREST embed could be read two ways.
///
/// ── Why this test exists ──────────────────────────────────────────────────
///
/// `99u` added `wall_post_responses`, whose primary key is `(post_id,
/// user_id)` — a foreign key to `wall_posts` and one to `profiles`, and
/// nothing else. PostgREST reads that as a many-to-many bridge, so a
/// `wall_posts -> profiles(...)` embed that had worked for months suddenly had
/// TWO paths, and PostgREST refuses an ambiguous embed outright: `PGRST201`,
/// the whole query, not just the column. Every wall in the app went dark.
///
/// The queries in `wall_provider.dart` were hinted when that was found. One in
/// `bazm_pocket_detail.dart` was missed, because it lives in a screen file and
/// a search of the provider did not reach it — so the Bazm In-Charge's wall
/// tab stayed broken afterwards, silently, on a tab few people open.
///
/// The lesson is not "remember to hint embeds". It is that **adding an
/// ordinary junction table breaks queries written long before it, in files
/// nobody is editing at the time.** No amount of care at the call site
/// prevents that. This does: it reads the real foreign keys out of the real
/// schema and checks every embed in the app against them, so the next junction
/// table fails here rather than on somebody's screen.
///
/// ── The rule it implements ────────────────────────────────────────────────
///
/// An unhinted embed `X(...)` on table T is ambiguous when more than one
/// relationship path exists between T and X:
///
///   1. T has two or more foreign keys to X, or
///   2. some table J holds foreign keys to both T and X, AND those columns
///      together form a primary key or unique constraint on J.
///
/// Condition 2's second half is what stops this test crying wolf.
/// `attendance_records` points at both `programs` and `profiles`, but its
/// primary key is a surrogate `id` and its unique constraint does not include
/// `marked_by` — so it is not a bridge, and `programs -> profiles(full_name)`
/// is unambiguous, which is why it has always worked.
void main() {
  test('no PostgREST embed in the app is ambiguous', () {
    final schema = _Schema.fromSql(_readAll('supabase'));
    expect(schema.foreignKeys, greaterThan(40),
        reason: 'the SQL parse found almost no foreign keys — the patch '
            'format probably changed and this test is no longer looking at '
            'anything');

    final problems = <String>[];

    for (final file in _dartFiles('lib')) {
      final lines = File(file).readAsLinesSync();

      for (var i = 0; i < lines.length; i++) {
        final sel = RegExp(r"\.select\(\s*'([^']*)'").firstMatch(lines[i]);
        if (sel == null || !sel.group(1)!.contains('(')) continue;

        // The nearest `.from('x')` at or above this line owns the select.
        String? source;
        for (var j = i; j >= 0 && j >= i - 12; j--) {
          final f = RegExp(r"\.from\(\s*'(\w+)'").firstMatch(lines[j]);
          if (f != null) {
            source = f.group(1);
            break;
          }
        }
        if (source == null) continue;

        for (final m in RegExp(r'(?:^|,)\s*(?:\w+:)?(\w+)(![a-z_]+)?\s*\(')
            .allMatches(sel.group(1)!)) {
          final embed = m.group(1)!;
          final hint = m.group(2);
          // An explicit `!fk_name` names the path. `!left` only changes the
          // join type and disambiguates nothing.
          if (hint != null && hint != '!left') continue;

          final paths = schema.pathsBetween(source, embed);
          if (paths.length > 1) {
            problems.add(
              '${file.replaceAll(r'\', '/')}:${i + 1}\n'
              "    $source -> $embed(...) has ${paths.length} paths: "
              '${paths.join(", ")}\n'
              '    Hint it: $embed!<foreign_key_name>(...)',
            );
          }
        }
      }
    }

    expect(problems, isEmpty,
        reason: '\n\nAmbiguous embeds will fail at runtime with PGRST201, '
            'taking the WHOLE query down:\n\n${problems.join("\n\n")}\n');
  });
}

String _readAll(String dir) => Directory(dir)
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.sql'))
    .map((f) => f.readAsStringSync())
    .join('\n');

List<String> _dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .map((f) => f.path)
    .where((p) => p.endsWith('.dart') && !p.endsWith('.g.dart'))
    .toList();

/// Just enough of the schema to answer "how many ways can these two tables be
/// joined".
class _Schema {
  /// table -> referenced table -> the columns pointing at it.
  final Map<String, Map<String, List<String>>> _fks;

  /// table -> the column sets that are unique (primary keys included).
  final Map<String, List<List<String>>> _unique;

  _Schema(this._fks, this._unique);

  int get foreignKeys =>
      _fks.values.fold(0, (n, m) => n + m.values.fold(0, (a, c) => a + c.length));

  static _Schema fromSql(String sql) {
    final fks = <String, Map<String, List<String>>>{};
    final unique = <String, List<List<String>>>{};

    void addFk(String src, String col, String ref) {
      final byRef = fks.putIfAbsent(src, () => {});
      final cols = byRef.putIfAbsent(ref, () => []);
      if (!cols.contains(col)) cols.add(col);
    }

    for (final t in RegExp(
      r'CREATE TABLE (?:IF NOT EXISTS )?(\w+)\s*\(([\s\S]*?)\n\);',
      caseSensitive: false,
    ).allMatches(sql)) {
      final table = t.group(1)!;
      final body = t.group(2)!;

      for (final f in RegExp(r'^\s*(\w+)[^,\n]*?REFERENCES\s+(\w+)',
              caseSensitive: false, multiLine: true)
          .allMatches(body)) {
        addFk(table, f.group(1)!, f.group(2)!);
      }

      final sets = unique.putIfAbsent(table, () => []);
      for (final u in RegExp(r'\b(?:PRIMARY KEY|UNIQUE)\s*\(([^)]*)\)',
              caseSensitive: false)
          .allMatches(body)) {
        sets.add(u.group(1)!.split(',').map((c) => c.trim()).toList());
      }
    }

    for (final a in RegExp(
      r'ALTER TABLE (\w+)[\s\S]{0,200}?FOREIGN KEY\s*\((\w+)\)\s*REFERENCES\s+(\w+)',
      caseSensitive: false,
    ).allMatches(sql)) {
      addFk(a.group(1)!, a.group(2)!, a.group(3)!);
    }

    for (final u in RegExp(r'CREATE UNIQUE INDEX[^;]*?\bON\s+(\w+)\s*\(([^)]*)\)',
            caseSensitive: false)
        .allMatches(sql)) {
      unique
          .putIfAbsent(u.group(1)!, () => [])
          .add(u.group(2)!.split(',').map((c) => c.trim()).toList());
    }

    return _Schema(fks, unique);
  }

  bool _isUnique(String table, List<String> cols) =>
      (_unique[table] ?? const []).any((s) =>
          s.length == cols.length && cols.every((c) => s.contains(c)));

  /// Every way PostgREST could join [from] to [to], described for the message.
  List<String> pathsBetween(String from, String to) {
    final paths = <String>[];

    for (final col in _fks[from]?[to] ?? const <String>[]) {
      paths.add('$from.$col');
    }

    _fks.forEach((junction, byRef) {
      final toFrom = byRef[from];
      final toTo = byRef[to];
      if (toFrom == null || toTo == null) return;
      // Only a real junction bridges: the two FKs must together be unique.
      if (!_isUnique(junction, [...toFrom, ...toTo])) return;
      paths.add('via $junction');
    });

    return paths;
  }
}
