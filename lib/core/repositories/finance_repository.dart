import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';

part 'finance_repository.g.dart';

/// Data-layer access for finance: summaries, expenses, carry-forward, health,
/// and month-close operations.
///
/// ⚠️ AGGREGATIONS NOW LIVE SERVER-SIDE. The old providers computed carry-forward,
/// year-to-date, donation velocity, and monthly report data by downloading raw
/// rows and looping in Dart. Those calculations are now PostgreSQL RPCs (see
/// `99m_aggregation_rpcs.sql`), returning pre-computed results in a single round
/// trip. This repository calls those RPCs; the provider layer just caches.
class FinanceRepository {
  final SupabaseClient _client;

  const FinanceRepository(this._client);

  String? get _currentUserId => _client.auth.currentUser?.id;

  // ── Summary (current month) ──────────────────────────────────────────────

  Future<Map<String, dynamic>?> fetchMonthlySummary(int year, int month) =>
      _client
          .from('finance_monthly_summary')
          .select('*')
          .eq('year', year)
          .eq('month', month)
          .maybeSingle();

  // ── Carry Forward (RPC) ──────────────────────────────────────────────────

  /// Returns `{opening_balance, total_inflow, total_outflow}`.
  Future<Map<String, dynamic>> fetchCarryForward(int year) async {
    final result =
        await _client.rpc('carry_forward_summary', params: {'p_year': year});
    return _asMap(result);
  }

  // ── Year-to-Date (RPC) ───────────────────────────────────────────────────

  /// Returns `{collected, spent, markaz, zakat_out}`.
  Future<Map<String, dynamic>> fetchYearToDate(int year) async {
    final result =
        await _client.rpc('year_to_date_summary', params: {'p_year': year});
    return _asMap(result);
  }

  // ── Donation Velocity (RPC) ──────────────────────────────────────────────

  /// Returns `{this_week, last_week}`.
  Future<Map<String, dynamic>> fetchDonationVelocity({int days = 14}) async {
    final result =
        await _client.rpc('donation_velocity', params: {'p_days': days});
    return _asMap(result);
  }

  // ── Aanat Collection Rate ────────────────────────────────────────────────

  Future<Map<String, dynamic>?> fetchAanatRate(int year, int month) =>
      _client
          .from('aanat_collection_rate')
          .select('*')
          .eq('year', year)
          .eq('month', month)
          .maybeSingle();

  // ── Finance Health Score ─────────────────────────────────────────────────

  Future<int> fetchHealthScore() async {
    final data = await _client
        .from('finance_health_score')
        .select('health_score')
        .maybeSingle();
    return (data?['health_score'] as num?)?.toInt() ?? 0;
  }

  // ── Special Cause Totals (RPC) ───────────────────────────────────────────

  /// Returns `[{id, name, total}]`.
  Future<List<Map<String, dynamic>>> fetchSpecialCauseTotals() async {
    final result = await _client.rpc('special_cause_totals_v');
    return result is List ? result.cast<Map<String, dynamic>>() : const [];
  }

  // ── Is Month Closed ──────────────────────────────────────────────────────

  Future<bool> isMonthClosed(int year, int month) async {
    final data = await _client
        .from('month_closes')
        .select('id')
        .eq('year', year)
        .eq('month', month)
        .maybeSingle();
    return data != null;
  }

  /// Every month of one year, for the year strip.
  ///
  /// Twelve rows at most, so it is fetched whole rather than paged — and the
  /// months with no activity simply do not come back, which is why the caller
  /// fills the gaps rather than trusting the row count.
  Future<List<Map<String, dynamic>>> fetchYearMonths(int year) async {
    // The Zakat and Markaz columns come back so the caller can net them out.
    // `total_inflow`/`total_outflow` include both (`99e` §342-344) and the
    // database is deliberately not being changed, so the year strip has to
    // subtract them itself or it would draw bars for money the branch never
    // owned.
    final data = await _client
        .from('finance_monthly_summary')
        .select('month, total_inflow, total_outflow, '
            'total_zakat_received, total_zakat_submitted, total_markaz')
        .eq('year', year)
        .order('month');
    return (data as List).cast<Map<String, dynamic>>();
  }

  // ── Expenses ─────────────────────────────────────────────────────────────
  //
  // Deliberately empty. The expense CRUD that used to live here (`fetchExpenses`
  // and friends, behind `ExpensesNotifier`) had no callers — every screen goes
  // through `expense_admin_provider`, which is month-scoped. `fetchExpenses`
  // selected EVERY expense ever logged with no filter and no range, so it was
  // one growth spurt away from PostgREST's silent 1000-row truncation
  // quietly wronging the totals. Anything added here must be year/month scoped.

  // ── Month Close ──────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchClosedMonths() async {
    final data = await _client
        .from('month_closes')
        .select('year, month, closing_balance, closed_at, report_pdf_url, seen_at')
        .order('year', ascending: false)
        .order('month', ascending: false);
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>?> fetchOpeningBalance(int year) =>
      _client
          .from('opening_balances')
          .select('amount')
          .eq('year', year)
          .maybeSingle();

  Future<dynamic> closeMonth(int year, int month) =>
      _client.rpc('close_month', params: {'p_year': year, 'p_month': month});

  Future<void> reopenMonth(int year, int month, String reason) =>
      _client.rpc('reopen_month', params: {
        'p_year': year,
        'p_month': month,
        'p_reason': reason,
      });

  Future<void> upsertOpeningBalance({
    required int year,
    required double amount,
    String? description,
  }) async {
    final me = _currentUserId;
    if (me == null) throw StateError('Not signed in');

    await _client.from('opening_balances').upsert({
      'roofka_id': me,
      'year': year,
      'amount': amount,
      'description': description,
    }, onConflict: 'year');
  }

  /// Pre-close checks via RPC.
  Future<int> fetchUnsubmittedPocketCount(int year, int month) async {
    final result = await _client.rpc('unsubmitted_pocket_count',
        params: {'p_year': year, 'p_month': month});
    return (result as num?)?.toInt() ?? 0;
  }

  Future<List<Map<String, dynamic>>> fetchFlaggedExpenses(
      int year, int month) async {
    final data = await _client
        .from('expenses')
        .select('id')
        .eq('year', year)
        .eq('month', month)
        .eq('flagged_for_nazim', true);
    return (data as List).cast<Map<String, dynamic>>();
  }

  // ── Monthly Report (full, single RPC) ────────────────────────────────────

  /// Returns the complete data needed for the monthly PDF/CSV report.
  Future<Map<String, dynamic>> fetchMonthlyReportData(
      int year, int month) async {
    final result = await _client
        .rpc('monthly_report_full', params: {'p_year': year, 'p_month': month});
    return _asMap(result);
  }
}

@Riverpod(keepAlive: true)
FinanceRepository financeRepository(Ref ref) =>
    FinanceRepository(ref.watch(supabaseClientProvider));

/// An RPC's JSON object, or an empty map.
///
/// ⚠️ A `RETURNS json` FUNCTION YIELDS SQL NULL WHENEVER ITS QUERY MATCHES
/// NOTHING. Six call sites cast the result straight to `Map<String, dynamic>`,
/// so an empty month or an unseeded year threw
/// `type 'Null' is not a subtype of type 'Map<String, dynamic>'` into the
/// provider — a red screen where the honest answer is zeroes. Every reader
/// below already defaults each field with `_num()` or `?? 0`, so an empty map
/// renders exactly the "nothing yet" state they were written for.
Map<String, dynamic> _asMap(dynamic result) =>
    result is Map<String, dynamic> ? result : const {};
