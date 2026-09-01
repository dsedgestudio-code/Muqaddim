import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every table a provider subscribes to must be in the realtime publication.
///
/// ⚠️ THIS IS THE TEST THAT WOULD HAVE CAUGHT BUILD_18 ITEMS 1 AND 6.
///
/// `refreshOnChange` subscribes to a table and re-runs its provider when the
/// table changes. If that table is NOT in `supabase_realtime`, Postgres never
/// emits the change, Supabase never delivers it, the callback never fires —
/// and NOTHING ANYWHERE REPORTS A PROBLEM. The subscription succeeds. The
/// channel connects. The screen just quietly never updates, which is
/// indistinguishable from "the feature was never written".
///
/// The reverse is what actually happened: five providers subscribed to
/// `wall_posts` and `announcements` (both published, both working), and every
/// other list in the app had no subscription at all. Wiring the rosters and
/// programmes up is only a fix if `109` also publishes the tables — and a
/// typo'd table name in either place fails exactly as silently.
///
/// So this test reads both sides and compares them. No database needed: both
/// facts are in the repository.
void main() {
  test('every refreshOnChange table is in the realtime publication', () {
    final subscribed = _subscribedTables();
    final published = _publishedTables();

    expect(subscribed, isNotEmpty,
        reason: 'no refreshOnChange calls found — has the helper been renamed?');
    expect(published, isNotEmpty,
        reason: 'no ADD TABLE statements found in supabase/');

    final missing = subscribed.difference(published);
    expect(missing, isEmpty,
        reason: 'These tables are subscribed to in Dart but never added to the '
            'supabase_realtime publication, so their change events never '
            'arrive and the screens watching them never refresh: '
            '${missing.join(', ')}');
  });

  test('the roster and programme tables are the ones 109 promised', () {
    // Named explicitly rather than derived, so that deleting a
    // `refreshOnChange` call cannot make this test pass by having less to
    // check. Items 1 and 6 were "the list does not update after a write";
    // these three tables are what those lists read.
    expect(
      _publishedTables(),
      containsAll(<String>['org_members', 'programs', 'attendance_records']),
    );
  });
}

/// Table names passed to `refreshOnChange(ref, table: '...')`.
Set<String> _subscribedTables() {
  final out = <String>{};
  // `table:` is a named argument of exactly one function, so matching the call
  // and then its argument is enough — no Dart parser required.
  final call = RegExp(r"refreshOnChange\(([\s\S]{0,400}?)\)\s*;");
  final arg = RegExp(r"table:\s*'([a-z_]+)'");

  for (final f in _dartFiles(Directory('lib'))) {
    // The helper's own definition and doc comment live here and name no table.
    if (f.path.endsWith('realtime.dart')) continue;
    for (final m in call.allMatches(f.readAsStringSync())) {
      final t = arg.firstMatch(m.group(1)!);
      if (t != null) out.add(t.group(1)!);
    }
  }
  return out;
}

/// Table names added to `supabase_realtime` anywhere in the SQL patches.
Set<String> _publishedTables() {
  final add = RegExp(
      r'ALTER\s+PUBLICATION\s+supabase_realtime\s+ADD\s+TABLE\s+(?:public\.)?([a-z_]+)',
      caseSensitive: false);

  final out = <String>{};
  for (final f in Directory('supabase').listSync().whereType<File>()) {
    if (!f.path.endsWith('.sql')) continue;
    for (final m in add.allMatches(f.readAsStringSync())) {
      out.add(m.group(1)!.toLowerCase());
    }
  }
  return out;
}

Iterable<File> _dartFiles(Directory dir) => dir
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
