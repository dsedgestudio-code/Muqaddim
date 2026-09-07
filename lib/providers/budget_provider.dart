import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/budget.dart';
import 'auth_provider.dart';

part 'budget_provider.g.dart';

/// Budgets per circle / pocket / bazm — `99q_budgets.sql`.
///
/// Everything here READS the `budget_status` view and WRITES through RPCs.
/// The tables carry no insert or update policy at all, because setting a
/// ceiling and approving an extension each have to write an `audit_log` row in
/// the same transaction, and a client-side write cannot be made to do that.
///
/// Period-scoped, never paged: one month of budgets is at most one row per
/// circle plus one per pocket plus one — bounded by how big the organisation
/// IS, not by how long it has existed. See `core/paged.dart`.

/// Every budget for one month, with spend already rolled up.
///
/// RLS decides what comes back: the Nazim and Finance see all of them, an
/// In-Charge sees only their own.
@riverpod
Future<List<BudgetStatus>> budgetsForMonth(Ref ref, int year, int month) async {
  final data = await supabase
      .from('budget_status')
      .select('*')
      .eq('year', year)
      .eq('month', month)
      .order('scope')
      .order('scope_name');

  return (data as List)
      .map((e) => BudgetStatus.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// The caller's OWN budget for a month, or null if the Nazim has not set one.
///
/// Reuses [budgetsForMonth] rather than issuing a second query — RLS has
/// already narrowed that list to what this person may see, so for an In-Charge
/// it is either empty or exactly their row.
@riverpod
Future<BudgetStatus?> myBudget(Ref ref, int year, int month) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null || profile.isNazim || profile.isFinanceRoofka) {
    return null;
  }

  final all = await ref.watch(budgetsForMonthProvider(year, month).future);
  if (all.isEmpty) return null;

  return all.where((b) {
    return switch (b.scope) {
      BudgetScope.circle => b.scopeId == profile.circleId,
      BudgetScope.pocket => b.scopeId == profile.pocketId,
      BudgetScope.bazm => profile.isBazmIncharge,
    };
  }).firstOrNull;
}

/// Extension requests. Pending first — they are the ones that need a decision.
@riverpod
Future<List<BudgetExtensionRequest>> budgetExtensions(Ref ref) async {
  // ⚠️ THE VIEW, NOT THE TABLE — bugv2 CORE-01. Every pending request read
  // "Bazm (all pockets)", whoever it belonged to, because nothing here asked
  // for a scope name and that literal is the model's LAST fallback. The Nazim
  // was approving a rise in a spending ceiling without being told whose.
  //
  // It cannot be fixed with an embed: `scope_id` is a bare UUID with NO foreign
  // key — it points at a circle, a pocket, or nothing, depending on `scope` —
  // and PostgREST can only embed across a real FK. `budget_extension_status`
  // (patch 151) resolves the three cases in SQL and is `security_invoker`, so
  // it shows exactly what the table's own RLS would have shown.
  final data = await supabase
      .from('budget_extension_status')
      .select(
          '*, profiles!budget_extension_requests_requested_by_fkey(full_name)')
      .order('status')
      .order('created_at', ascending: false)
      // A ledger of decisions, bounded. Nobody scrolls a year of these, and an
      // unbounded select would silently truncate once they piled up.
      .limit(100);

  return (data as List)
      .map((e) => BudgetExtensionRequest.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Just the ones awaiting a decision — for the Nazim's badge and banner.
@riverpod
Future<List<BudgetExtensionRequest>> pendingBudgetExtensions(Ref ref) async {
  final all = await ref.watch(budgetExtensionsProvider.future);
  return all.where((r) => r.isPending).toList();
}

@riverpod
class BudgetActions extends _$BudgetActions {
  @override
  void build() {}

  /// Set or change a ceiling. Nazim only — the RPC refuses anyone else, so the
  /// UI hiding the button is the second line of defence, not the first.
  Future<void> setBudget({
    required BudgetScope scope,
    String? scopeId,
    required int year,
    required int month,
    required double amount,
    String? note,
  }) async {
    await supabase.rpc('set_budget', params: {
      'p_scope': scope.wire,
      'p_scope_id': scope == BudgetScope.bazm ? null : scopeId,
      'p_year': year,
      'p_month': month,
      'p_amount': amount,
      'p_note': note,
    });
    _refresh(year, month);
  }

  /// Ask the Nazim for a higher ceiling. Only the In-Charge of that scope may.
  Future<void> requestExtension({
    required BudgetScope scope,
    String? scopeId,
    required int year,
    required int month,
    required double amount,
    required String reason,
  }) async {
    await supabase.rpc('request_budget_extension', params: {
      'p_scope': scope.wire,
      'p_scope_id': scope == BudgetScope.bazm ? null : scopeId,
      'p_year': year,
      'p_month': month,
      'p_amount': amount,
      'p_reason': reason,
    });
    ref.invalidate(budgetExtensionsProvider);
  }

  /// Approve or decline. On approval the RPC moves the ceiling in the same
  /// transaction, so the decision and the new limit can never disagree.
  Future<void> decide(String requestId, bool approve, {String? note}) async {
    await supabase.rpc('decide_budget_extension', params: {
      'p_request_id': requestId,
      'p_approve': approve,
      'p_note': note,
    });
    ref.invalidate(budgetExtensionsProvider);
    final now = DateTime.now();
    _refresh(now.year, now.month);
  }

  void _refresh(int year, int month) {
    ref.invalidate(budgetsForMonthProvider(year, month));
    ref.invalidate(myBudgetProvider(year, month));
  }
}
