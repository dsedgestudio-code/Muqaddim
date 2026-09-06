import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/repositories/organization_repository.dart';
import '../models/expense.dart';
import '../models/pocket.dart';
import 'members_provider.dart';
import 'pockets_provider.dart';
import '../core/provider_cache.dart';

part 'bazm_provider.g.dart';

/// Providers for the Bazm In-Charge, who manages ALL pockets.
///
/// Two boundaries this file exists to respect:
///
///  * Bazm authority covers pockets ONLY. Circles are a parallel track with
///    zero interaction, so nothing here touches circle members, circle
///    programs or circle Rudad.
///  * Pockets are grouped by circle for DISPLAY only. That grouping is
///    geographic and confers no authority on the Circle In-Charge
///    (CLAUDE.md rules 17 and 29) — see [pocketsGroupedByCircle].

/// Pocket expenses awaiting Bazm review.
///
/// This is the gate in front of Finance: an expense is invisible to Finance
/// until `submitted_to_finance` is TRUE (rule 19), and the Bazm In-Charge is
/// the only one who can flip it. Once reviewed, the row leaves this list and
/// appears in Finance's.
@riverpod
Future<List<Expense>> pendingPocketExpenses(
    PendingPocketExpensesRef ref) async {
  final repo = ref.watch(organizationRepositoryProvider);
  final data = await repo.fetchPendingPocketExpenses();
  return data.map((e) => Expense.fromJson(e)).toList();
}

/// Pockets keyed by circle id, for the grouped list.
///
/// Display grouping only — a header showing a circle name must never imply the
/// Circle In-Charge can act on the pockets beneath it.
@riverpod
Future<Map<String, List<Pocket>>> pocketsGroupedByCircle(
    PocketsGroupedByCircleRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final pockets = await ref.watch(pocketsNotifierProvider.future);
  final grouped = <String, List<Pocket>>{};
  for (final p in pockets) {
    grouped.putIfAbsent(p.circleId, () => []).add(p);
  }
  return grouped;
}

/// Headline numbers for the Bazm dashboard hero card and cockpit grid.
@riverpod
Future<BazmSummary> bazmSummary(BazmSummaryRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final repo = ref.watch(organizationRepositoryProvider);
  final data = await repo.fetchBazmSummary();

  return BazmSummary(
    totalPockets: (data['total_pockets'] as num?)?.toInt() ?? 0,
    totalMembers: (data['total_members'] as num?)?.toInt() ?? 0,
    // ⚠️ `pending_count` / `pending_total`, NOT `pending_expense_*`.
    //
    // These two read the wrong keys. A key the function does not return is
    // null, and null becomes 0 here — so the Bazm dashboard reported NO
    // pocket expenses waiting for review, always, however many were queued.
    // Reviewing them is the whole of rule 19 and the reason this role exists,
    // and the one number that would have said so was silently zero.
    //
    // Found by calling `bazm_dashboard_summary` against the live project and
    // reading its keys, not by reading the SQL — the same way the eight
    // mismatches in `monthly_report_full` were found. Nazim, circle and pocket
    // summaries were checked the same way and are correct.
    pendingExpenseCount: (data['pending_count'] as num?)?.toInt() ?? 0,
    pendingExpenseTotal: (data['pending_total'] as num?)?.toDouble() ?? 0.0,
  );
}

class BazmSummary {
  final int totalPockets;
  final int totalMembers;
  final int pendingExpenseCount;
  final double pendingExpenseTotal;

  const BazmSummary({
    required this.totalPockets,
    required this.totalMembers,
    required this.pendingExpenseCount,
    required this.pendingExpenseTotal,
  });

  bool get hasPendingReview => pendingExpenseCount > 0;
}

/// Bazm actions that write.
@riverpod
class BazmNotifier extends _$BazmNotifier {
  @override
  void build() {}

  /// Forward a reviewed pocket expense to Finance.
  ///
  /// `exp_update_scoped` permits this only for a Bazm In-Charge on a
  /// pocket/bazm expense, so a wrong id fails at the database rather than here.
  Future<void> approveExpense(String expenseId) async {
    final repo = ref.read(organizationRepositoryProvider);
    await repo.approveExpense(expenseId);
    ref.invalidate(pendingPocketExpensesProvider);
    ref.invalidate(bazmSummaryProvider);
  }

  /// Move a member between pockets. Bazm authority spans every pocket, so no
  /// scope argument is needed — but `om_update_scoped` still checks it.
  Future<void> reassignMemberToPocket({
    required String memberId,
    required String toPocketId,
  }) async {
    final repo = ref.read(organizationRepositoryProvider);
    await repo.reassignMemberToPocket(memberId, toPocketId);
    ref.invalidate(membersNotifierProvider);
    ref.invalidate(pocketsNotifierProvider);
  }

  // Promotion to a circle lives in `promotions_provider.dart` — it is the one
  // flow that spans both tracks, so neither side's provider owns it.
}
