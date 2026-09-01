import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';

part 'zakat_repository.g.dart';

/// Data-layer access for Zakat transactions and Markaz submissions.
///
/// ⚠️ ZAKAT IS HELD, NOT OWNED. Every rupee received has to reach Markaz.
/// The balance calculation is now a PostgreSQL RPC (`zakat_balance_for_year`)
/// instead of client-side looping.
class ZakatRepository {
  final SupabaseClient _client;

  const ZakatRepository(this._client);

  String? get _currentUserId => _client.auth.currentUser?.id;

  // ── Zakat Transactions ───────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchZakatForYear(int year) async {
    final from = DateTime(year, 1, 1).toIso8601String().split('T').first;
    final to = DateTime(year + 1, 1, 1).toIso8601String().split('T').first;

    final data = await _client
        .from('zakat_transactions')
        .select('*')
        .gte('transaction_date', from)
        .lt('transaction_date', to)
        .order('transaction_date', ascending: false);
    return (data as List).cast<Map<String, dynamic>>();
  }

  /// Returns `{received, submitted}` — server-side SUM.
  Future<Map<String, dynamic>> fetchZakatBalance(int year) async {
    final result =
        await _client.rpc('zakat_balance_for_year', params: {'p_year': year});
    return _asMap(result);
  }

  /// Every Zakat transaction ever, reduced to two figures.
  ///
  /// ⚠️ THE OUTSTANDING FIGURE IS CUMULATIVE, SO A YEAR IS NOT ENOUGH.
  /// "How much Zakat are we still holding" spans years: money received in
  /// December and sent on in January belongs to one obligation, not two.
  /// `zakat_balance_for_year` cannot answer it and the database is deliberately
  /// not being changed, so the sum is done here.
  ///
  /// ⚠️ PAGED, AND IT HAS TO BE. PostgREST caps a response at 1000 rows and
  /// TRUNCATES SILENTLY, so a plain select would quietly start understating the
  /// debt once the branch had logged its thousandth transaction — the figure
  /// would simply stop growing and nothing would say why. Two columns per row,
  /// pulled in 1000-row windows until a short page ends it. The stable order is
  /// what keeps the windows from overlapping or skipping.
  Future<({double received, double submitted})> fetchZakatTotalsAllTime() async {
    const window = 1000;
    var received = 0.0;
    var submitted = 0.0;

    for (var from = 0;; from += window) {
      final data = await _client
          .from('zakat_transactions')
          .select('transaction_type, amount')
          .order('transaction_date')
          .order('id')
          .range(from, from + window - 1);

      final rows = (data as List).cast<Map<String, dynamic>>();
      for (final r in rows) {
        final amount = (r['amount'] as num?)?.toDouble() ?? 0;
        if (r['transaction_type'] == 'received') {
          received += amount;
        } else {
          submitted += amount;
        }
      }
      if (rows.length < window) break;
    }

    return (received: received, submitted: submitted);
  }

  Future<void> insertZakat({
    required String type,
    required String donorOrPayee,
    required double amount,
    DateTime? date,
    String? notes,
  }) async {
    final me = _currentUserId;
    if (me == null) throw StateError('Not signed in');
    final on = date ?? DateTime.now();

    await _client.from('zakat_transactions').insert({
      'roofka_id': me,
      'transaction_type': type,
      'donor_or_payee': donorOrPayee,
      'amount': amount,
      'transaction_date': on.toIso8601String().split('T').first,
      'notes': notes,
    });
  }

  Future<void> updateZakat(String id, Map<String, dynamic> patch) =>
      _client.from('zakat_transactions').update(patch).eq('id', id);

  Future<void> deleteZakat(String id) =>
      _client.from('zakat_transactions').delete().eq('id', id);

  // ── Markaz Submissions ───────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchMarkazSubmissions() async {
    final data = await _client
        .from('markaz_submissions')
        .select('*')
        .order('year', ascending: false)
        .order('month', ascending: false);
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<void> insertMarkaz({
    required int year,
    required int month,
    required double amount,
    DateTime? date,
    String? description,
  }) async {
    final me = _currentUserId;
    if (me == null) throw StateError('Not signed in');

    await _client.from('markaz_submissions').insert({
      'roofka_id': me,
      'year': year,
      'month': month,
      'amount': amount,
      'submitted_on':
          (date ?? DateTime.now()).toIso8601String().split('T').first,
      'description': description,
    });
  }

  Future<void> deleteMarkaz(String id) =>
      _client.from('markaz_submissions').delete().eq('id', id);
}

@Riverpod(keepAlive: true)
ZakatRepository zakatRepository(Ref ref) =>
    ZakatRepository(ref.watch(supabaseClientProvider));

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
