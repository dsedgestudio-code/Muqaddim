@Tags(['integration'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// Does the database send what the Dart reads?
///
/// Read-only, and it covers the class that has produced more shipped bugs than
/// anything else in this project. Three of them were live in the same week:
///
///   · `monthly_report_full` returned `total_aanat`; the Dart read `aanat`.
///   · `bazm_dashboard_summary` returned `pending_count`; the Dart read
///     `pending_expense_count`.
///   · `circle_leaderboard` returned `rank_position`; the Dart read `position`.
///
/// Every one failed the same way: a key that does not exist reads as null, the
/// provider turns null into 0, and the screen shows a confident wrong number.
/// No exception, no empty state, nothing in the logs.
///
/// `rpc_shape_test.dart` checks the Dart against the SQL FILES offline. This
/// checks it against the DATABASE — which matters, because those two had
/// themselves drifted: `99d` declared `position` while the deployed function
/// returned `rank_position`, and only calling it could tell.
void main() {
  /// The keys one RPC actually returns.
  Future<Set<String>> keysOf(Session s, String fn,
      [Map<String, dynamic> params = const {}]) async {
    final body = await s.rpc(fn, params);
    final first = body is List ? (body.isEmpty ? null : body.first) : body;
    if (first is! Map) return {};
    return first.keys.cast<String>().toSet();
  }

  void shapeTest(
    String role,
    String fn,
    Set<String> mustContain, {
    Map<String, dynamic> params = const {},
  }) {
    test('$fn returns the keys the app reads', () async {
      final s = await Session.forRole(role);
      if (s == null) {
        markTestSkipped('no $role account in .env.local');
        return;
      }

      final keys = await keysOf(s, fn, params);
      if (keys.isEmpty) {
        markTestSkipped('$fn returned no rows for this account');
        return;
      }

      expect(
        mustContain.difference(keys),
        isEmpty,
        reason: '\n$fn actually returns: ${keys.toList()..sort()}\n'
            'A key the Dart reads but the function does not return is null, '
            'and null becomes 0. The screen will show a confident zero.',
      );
    });
  }

  // The keys below are the ones the providers read, copied from the Dart.
  shapeTest('nazim', 'nazim_summary', {
    'circle_count',
    'pocket_count',
    'member_count',
    'roofka_count',
    'programs_this_month',
    'expected_rudad',
    'filed_rudad',
    'finance_balance',
  });

  shapeTest('circle', 'circle_summary',
      {'member_count', 'programs_this_month', 'pending_requests'});

  shapeTest('pocket', 'pocket_summary', {
    'member_count',
    'programs_this_month',
    'last_program_id',
    'last_program_name',
    'last_program_on',
  });

  shapeTest('bazm', 'bazm_dashboard_summary',
      {'total_pockets', 'total_members', 'pending_count', 'pending_total'});

  // The member board the app actually reads. This replaced `circle_leaderboard`,
  // deleted in patch 164 as a duplicate member ranking that nothing rendered
  // and that used RANK(), so two members on the same streak shared a place.
  shapeTest('member', 'leaderboard_members', {
    'rank_position',
    'prev_rank_position',
    'entity_id',
    'display_name',
    'avatar_url',
    'streak',
    'consistency',
    'is_ranked',
    'is_mine',
  });

  shapeTest('finance', 'monthly_report_full', {
    'opening_balance',
    'total_aanat',
    'total_fund',
    'total_zaati_rufaqa',
    'total_zaati_karkunan',
    'zakat_received',
    'zakat_submitted',
    'markaz_submitted',
    'expenses_by_category',
    'aanat_by_circle',
    'special_causes',
  }, params: {'p_year': 2026, 'p_month': 8});

  /// The three breakdowns are ARRAYS. Reading them as maps is what crashed the
  /// monthly statement outright — the only one of the eight mismatches loud
  /// enough to be noticed.
  test('monthly_report_full breakdowns are arrays, not objects', () async {
    final s = await Session.forRole('finance');
    if (s == null) {
      markTestSkipped('no finance account in .env.local');
      return;
    }

    final r = await s.rpc(
        'monthly_report_full', {'p_year': 2026, 'p_month': 8}) as Map;

    for (final k in const [
      'expenses_by_category',
      'aanat_by_circle',
      'special_causes'
    ]) {
      expect(r[k], isA<List>(),
          reason: '$k is built with json_agg and arrives as a list. Casting '
              'it to Map<String, dynamic> throws and takes the screen down.');
    }
  });

  /// `library_summary` feeds the library dashboard's every figure.
  test('library_summary returns the keys LibrarySummary reads', () async {
    final s = await Session.forRole('nazim');
    if (s == null) {
      markTestSkipped('no nazim account in .env.local');
      return;
    }

    final rows = await s.rows('library_summary?select=*');
    expect(rows, isNotEmpty, reason: 'the view should return exactly one row');
    expect(
      {
        'titles',
        'total_copies',
        'on_loan',
        'returned',
        'total_loans',
        'available',
        'overdue',
      }.difference(rows.first.keys.toSet()),
      isEmpty,
    );
  });

  /// The librarian's ONLY seam into the roster (`99i` §2). A renamed column
  /// here means they cannot issue a book to anybody.
  test('search_borrowers returns the keys the picker reads', () async {
    final s = await Session.forRole('nazim');
    if (s == null) {
      markTestSkipped('no nazim account in .env.local');
      return;
    }

    // ⚠️ Two characters minimum — the function requires it. A one-character
    // query returns nothing, which looks exactly like a broken search.
    final res = await s.rpc('search_borrowers', {'p_query': 'ro'}) as List;
    if (res.isEmpty) {
      markTestSkipped('no borrower matched "ro" in this project');
      return;
    }
    expect((res.first as Map).keys.toSet(),
        containsAll({'borrower_id', 'borrower_type', 'borrower_name'}));
  });
}
