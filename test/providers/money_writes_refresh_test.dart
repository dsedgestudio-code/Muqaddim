import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every money write must refresh the summaries — audit A25, device item 1/6.
///
/// ⚠️ THIS WAS FOUND LIVE, LONG AFTER THE ITEM WAS BELIEVED FIXED. Six of the
/// eight write methods in `collection_provider.dart` called
/// `_refreshSummaries()`. The two that did not were `logAanat` and
/// `logAanatMonths` — the branch's **main** collection stream — so logging
/// Aanat left the balance, carry-forward, collection rate and health score
/// showing the figure from before the payment until the app was restarted.
///
/// That is exactly the symptom the owner reported as "writes don't appear until
/// app restart", still live in the one place most likely to be used, with a
/// clean analyze and a green suite.
///
/// The lesson is the project's structural one: **cache invalidation is a
/// per-writer courtesy when no layer owns the table**, so it is forgotten one
/// method at a time. Until a repository owns these writes, this test is what
/// notices.
void main() {
  test('every money write in collection_provider refreshes the summaries', () {
    final source = File('lib/providers/collection_provider.dart')
        .readAsStringSync()
        // `core.autocrlf=true` gives CRLF on Windows, and a scan keyed to '\n'
        // silently matches nothing — how an earlier guard here cried wolf.
        .replaceAll('\r\n', '\n');

    // The class body only; the models above it also contain `Future<void>`.
    final actions = source.substring(source.indexOf('class CollectionActions'));

    // Each write method and everything up to the next one.
    final starts = RegExp(r'\n  Future<void> (\w+)\(')
        .allMatches(actions)
        .toList();

    // Writes that legitimately touch no money total. `updateMuawein` and the
    // member/muawein admin methods edit WHO pays, not what was paid — the
    // summaries are unaffected, and invalidating them there would be noise.
    const notMoney = {
      'updateMuawein',
      'setMuaweinActive',
      'addMuawein',
      'addFinanceMember',
      'setFinanceMemberActive',
    };

    final offenders = <String>[];

    for (var i = 0; i < starts.length; i++) {
      final name = starts[i].group(1)!;
      if (notMoney.contains(name)) continue;

      final from = starts[i].start;
      final to = i + 1 < starts.length ? starts[i + 1].start : actions.length;
      final body = actions.substring(from, to);

      // A money write is one that touches a collection table.
      final touchesMoney = RegExp(
        r"from\('(aanat_collection|fund_collection|zaati_aanat_collection|special_cause_collections)'\)",
      ).hasMatch(body);
      if (!touchesMoney) continue;

      if (!body.contains('_refreshSummaries()')) offenders.add(name);
    }

    expect(offenders, isEmpty,
        reason: 'these write to a collection table and never refresh the '
            'summaries, so the balance, carry-forward and collection rate keep '
            'showing the figure from before the payment until the app is '
            'restarted:\n  ${offenders.join('\n  ')}');
  });
}
