import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/finance_report.dart';
import 'package:muqaddim/providers/month_close_provider.dart';

/// The monthly statement is the one screen where a parsing mistake is a WRONG
/// NUMBER on a permanent financial record rather than a blank page.
///
/// It shipped with eight. Three breakdowns were cast to a Map when the RPC
/// returns arrays — that crashed, loudly, and was the half anybody could see.
/// The other five were keys that simply do not exist (`aanat` for
/// `total_aanat`, and so on). A missing key is null and `_num(null)` is 0, so
/// fixing only the crash would have produced a clean, plausible report showing
/// zero Aanat, zero Fund, zero Zaati and zero Markaz.
void main() {
  /// The exact body `monthly_report_full` returned from the live project,
  /// including the two real expense rows. Copied, not invented — a fixture
  /// written from the Dart's expectations would agree with the bug.
  final live = json.decode('''
{"opening_balance": 1500, "total_aanat": 8000, "total_fund": 2500,
 "total_zaati_rufaqa": 900, "total_zaati_karkunan": 600,
 "zakat_received": 400, "zakat_submitted": 300, "markaz_submitted": 1200,
 "expenses_by_category": [{"category":"Markaz","total":1200.00},
                          {"category":"Refreshments","total":100.00}],
 "aanat_by_circle": [{"circle_name":"circle jama","total":5000}],
 "special_causes": [{"name":"Flood relief","total":750}]}
''') as Map<String, dynamic>;

  MonthlyReport build([Map<String, dynamic>? d]) => monthlyReportFromRpc(
        d ?? live,
        areaName: 'Test',
        year: 2026,
        month: 8,
        financeName: 'Finance',
      );

  test('every scalar figure survives the trip', () {
    final r = build();
    expect(r.openingBalance, 1500);
    // These five are the ones that silently read zero.
    expect(r.aanat, 8000, reason: 'total_aanat, not aanat');
    expect(r.fund, 2500, reason: 'total_fund, not fund');
    expect(r.zaatiRufaqa, 900);
    expect(r.zaatiKarkunan, 600);
    expect(r.markaz, 1200, reason: 'markaz_submitted, not markaz');
    expect(r.zakatReceived, 400);
    expect(r.zakatSubmitted, 300);
  });

  test('the breakdown arrays become maps instead of throwing', () {
    final r = build();
    expect(r.expensesByCategory, {'Markaz': 1200.0, 'Refreshments': 100.0});
    expect(r.aanatByCircle, {'circle jama': 5000.0});
    expect(r.specialCauses, {'Flood relief': 750.0});
  });

  test('the totals it prints are arithmetic on real figures', () {
    final r = build();
    // ⚠️ ZAKAT AND MARKAZ ARE OUTSIDE BOTH TOTALS NOW. This used to add the
    // 400 received into inflow and the 300 sent plus 1200 Markaz into outflow.
    // The rule is the one special causes already followed: money that passes
    // through the branch's hands is reported on its own lines and totalled
    // nowhere.
    expect(r.totalInflow, 8000 + 2500 + 900 + 600); // no zakat
    expect(r.totalOutflow, 1300); // expenses alone
    expect(r.closingBalance, 1500 + r.totalInflow - r.totalOutflow);
    // Still parsed and still reported, just not in a total.
    expect(r.zakatReceived, 400);
    expect(r.zakatSubmitted, 300);
    expect(r.markaz, 1200);
    // Special causes are held for their cause and are NOT the branch's money.
    expect(r.causesTotal, 750);
  });

  test('an empty month is zeros, not a crash', () {
    final r = build({
      'opening_balance': 0,
      'expenses_by_category': [],
      'aanat_by_circle': [],
      'special_causes': [],
    });
    expect(r.totalInflow, 0);
    expect(r.expensesByCategory, isEmpty);
  });

  test('a malformed breakdown is ignored rather than fatal', () {
    final r = build({
      ...live,
      'expenses_by_category': [
        {'category': 'Good', 'total': 5},
        {'no_category_here': 1},
        'not even a row',
      ],
    });
    expect(r.expensesByCategory, {'Good': 5.0});
  });

  /// ⚠️ THE ONE THAT WOULD HAVE CAUGHT ALL EIGHT.
  ///
  /// Reads the key names straight out of `json_build_object` in the patch and
  /// asserts the Dart asks for exactly those. A renamed key in a future patch
  /// fails here instead of printing a zero on somebody's financial record.
  test('every key the Dart reads exists in the SQL function', () {
    final sql = File('supabase/99m_aggregation_rpcs.sql').readAsStringSync();

    // ⚠️ SCOPE TO THE FUNCTION FIRST. `99m` defines several RPCs and more than
    // one of them ends in `json_build_object`, so a file-wide search reads a
    // different function's keys and reports a drift that is not there. It did
    // exactly that on the first run of this test.
    final start = sql.indexOf('FUNCTION monthly_report_full');
    expect(start, isNot(-1), reason: 'monthly_report_full has moved');

    final body = RegExp(r'RETURN json_build_object\(([\s\S]*?)\);')
        .firstMatch(sql.substring(start))
        ?.group(1);
    expect(body, isNotNull,
        reason: 'monthly_report_full no longer returns json_build_object');

    final sqlKeys =
        RegExp("'([a-z_]+)'").allMatches(body!).map((m) => m.group(1)!).toSet();

    const dartKeys = {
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
    };

    expect(dartKeys.difference(sqlKeys), isEmpty,
        reason: 'the Dart reads a key the function does not return — it will '
            'be null, and null reads as zero on a financial report');
    expect(sqlKeys.difference(dartKeys), isEmpty,
        reason: 'the function returns a figure the report ignores');
  });
}
