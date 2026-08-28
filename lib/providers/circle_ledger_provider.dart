import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';

part 'circle_ledger_provider.g.dart';

/// Finance, organised by CIRCLE rather than by instrument.
///
/// Every other finance provider answers "how much Aanat / Fund / Zakat".
/// This one answers the question the owner actually asks at the end of a
/// month: which circle carries this org, and which one spends more than it
/// brings in. Pockets belong to circles, so pocket spend rolls up into its
/// parent circle — the pocket is never the unit of account.
///
/// Backed by the `circle_ledger` view (99r), which reconciles exactly against
/// `finance_monthly_summary`. That is the whole reason the view exists rather
/// than four client-side group-bys: the moment a circle breakdown disagrees
/// with the headline balance, both numbers stop being believed.

double _num(dynamic v) => (v as num?)?.toDouble() ?? 0;

class CircleLedgerRow {
  /// Null for the org-level bucket: Zakat, Markaz, and Bazm/Nazim/direct
  /// spend, plus any donation not yet credited to a circle.
  final String? circleId;
  final String? circleName;

  final double inAanat;
  final double inZaati;
  final double inFund;
  final double inZakat;
  final double totalIn;

  final double outExpenses;
  final double outZakat;
  final double outMarkaz;
  final double totalOut;

  final double net;

  const CircleLedgerRow({
    required this.circleId,
    required this.circleName,
    required this.inAanat,
    required this.inZaati,
    required this.inFund,
    required this.inZakat,
    required this.totalIn,
    required this.outExpenses,
    required this.outZakat,
    required this.outMarkaz,
    required this.totalOut,
    required this.net,
  });

  factory CircleLedgerRow.fromJson(Map<String, dynamic> j) => CircleLedgerRow(
        circleId: j['circle_id'] as String?,
        circleName: j['circle_name'] as String?,
        inAanat: _num(j['in_aanat']),
        inZaati: _num(j['in_zaati']),
        inFund: _num(j['in_fund']),
        inZakat: _num(j['in_zakat']),
        totalIn: _num(j['total_in']),
        outExpenses: _num(j['out_expenses']),
        outZakat: _num(j['out_zakat']),
        outMarkaz: _num(j['out_markaz']),
        totalOut: _num(j['total_out']),
        net: _num(j['net']),
      );

  bool get isOrgLevel => circleId == null;
  bool get isPositive => net >= 0;

  CircleLedgerRow _plus(CircleLedgerRow o) => CircleLedgerRow(
        circleId: circleId,
        circleName: circleName,
        inAanat: inAanat + o.inAanat,
        inZaati: inZaati + o.inZaati,
        inFund: inFund + o.inFund,
        inZakat: inZakat + o.inZakat,
        totalIn: totalIn + o.totalIn,
        outExpenses: outExpenses + o.outExpenses,
        outZakat: outZakat + o.outZakat,
        outMarkaz: outMarkaz + o.outMarkaz,
        totalOut: totalOut + o.totalOut,
        net: net + o.net,
      );
}

/// One period's ledger, biggest contributor first.
///
/// `month == null` means the whole year. The view stores one row per circle
/// per month, so a year is at most 12 × (circles + 1) rows — small enough that
/// folding them in Dart beats twelve round trips or a second view.
@riverpod
Future<List<CircleLedgerRow>> circleLedger(
    Ref ref, int year, int? month) async {
  var q = supabase.from('circle_ledger').select('*').eq('year', year);
  if (month != null) q = q.eq('month', month);

  final rows = (await q as List)
      .map((e) => CircleLedgerRow.fromJson(e as Map<String, dynamic>));

  // Keyed on a sentinel rather than on `circleId` directly, because the
  // org-level bucket's id IS null and a null key would collide with nothing
  // in a Map<String, _> — it would simply be dropped.
  final merged = <String, CircleLedgerRow>{};
  for (final r in rows) {
    final key = r.circleId ?? '__org__';
    final existing = merged[key];
    merged[key] = existing == null ? r : existing._plus(r);
  }

  final out = merged.values.toList()
    // Largest contributor first; the org-level bucket always sits last, since
    // it is context rather than a circle anyone is accountable for.
    ..sort((a, b) {
      if (a.isOrgLevel != b.isOrgLevel) return a.isOrgLevel ? 1 : -1;
      return b.totalIn.compareTo(a.totalIn);
    });
  return out;
}

/// Spend per category for one month, biggest first.
///
/// Reads `expense_category_totals` (99f:168), which has existed since the
/// month-close patch and which nothing in the app has ever selected from. It
/// is the only place that unpacks a SPLIT expense correctly: a split row is
/// excluded from the parent table and its lines counted individually, so a
/// client-side `groupBy(category)` over `expenses` would attribute the whole
/// amount to the parent's category and quietly overstate it.
@riverpod
Future<List<({String category, double total})>> categoryTotals(
    Ref ref, int year, int month) async {
  final data = await supabase
      .from('expense_category_totals')
      .select('category, total')
      .eq('year', year)
      .eq('month', month);

  final rows = [
    for (final r in (data as List).cast<Map<String, dynamic>>())
      (category: r['category'] as String, total: _num(r['total'])),
  ]..sort((a, b) => b.total.compareTo(a.total));
  return rows;
}

/// One muawein's Aanat across a whole year — the twelve-month picture the
/// month-at-a-time collection screen cannot show.
///
/// Returns month → amount. A month with no row is a gap, and the gap is the
/// point: this is the screen used to chase collection, so what is missing
/// matters more than what is present.
@riverpod
Future<Map<int, double>> muaweinYear(
    Ref ref, String muaweinId, int year) async {
  final data = await supabase
      .from('aanat_collection')
      .select('month, amount')
      .eq('muawein_id', muaweinId)
      .eq('year', year);

  return {
    for (final row in (data as List).cast<Map<String, dynamic>>())
      (row['month'] as num).toInt(): _num(row['amount']),
  };
}
