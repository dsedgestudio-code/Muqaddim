import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/repositories/zakat_repository.dart';
import 'finance_provider.dart';

part 'zakat_provider.g.dart';

/// Zakat and Markaz — the two ledgers that must balance rather than accumulate.
///
/// ⚠️ ZAKAT IS HELD, NOT OWNED. Every rupee received has to reach Markaz. The
/// outstanding figure is therefore a DEBT, not a surplus, and the tab shows it
/// as a warning that cannot be dismissed until it reaches zero. Treating it as
/// a positive balance is the mistake the whole screen exists to prevent.
///
/// Both tables sit behind the closed-month guard, so writes to a settled period
/// are refused. `isClosedMonthError` in `collection_provider.dart` recognises
/// that message.

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

class ZakatEntry {
  final String id;
  final String type; // received | submitted
  final String donorOrPayee;
  final double amount;
  final DateTime transactionDate;
  final String? notes;

  const ZakatEntry({
    required this.id,
    required this.type,
    required this.donorOrPayee,
    required this.amount,
    required this.transactionDate,
    this.notes,
  });

  bool get isReceived => type == 'received';

  factory ZakatEntry.fromJson(Map<String, dynamic> json) => ZakatEntry(
        id: json['id'] as String,
        type: json['transaction_type'] as String,
        donorOrPayee: json['donor_or_payee'] as String,
        amount: _num(json['amount']),
        transactionDate: DateTime.parse(json['transaction_date'] as String),
        notes: json['notes'] as String?,
      );
}

/// Zakat for one year, both directions.
@riverpod
Future<List<ZakatEntry>> zakatForYear(ZakatForYearRef ref, int year) async {
  final repo = ref.watch(zakatRepositoryProvider);
  final data = await repo.fetchZakatForYear(year);
  return data.map((e) => ZakatEntry.fromJson(e)).toList();
}

/// What is in, what has gone on, and what is still owed.
class ZakatBalance {
  final double received;
  final double submitted;

  const ZakatBalance({required this.received, required this.submitted});

  /// Never negative for display purposes — over-submitting is possible (paying
  /// forward from the branch's own funds) but it is not "outstanding", and a
  /// negative here would render as a warning about a debt that does not exist.
  double get outstanding =>
      (received - submitted) < 0 ? 0 : received - submitted;

  /// True when Zakat has been received and not yet passed on. The tab shows a
  /// warning card in this state that cannot be dismissed.
  bool get hasOutstanding => outstanding > 0;

  /// More was sent on than came in — worth showing plainly rather than hiding,
  /// since it means branch money went to Markaz as Zakat.
  bool get isOverSubmitted => submitted > received;

  double get overSubmitted => isOverSubmitted ? submitted - received : 0;
}

@riverpod
Future<ZakatBalance> zakatBalance(ZakatBalanceRef ref, int year) async {
  final repo = ref.watch(zakatRepositoryProvider);
  final result = await repo.fetchZakatBalance(year);
  return ZakatBalance(
    received: _num(result['received']),
    submitted: _num(result['submitted']),
  );
}

/// Zakat received and sent on since the branch started keeping records.
///
/// The statement's "still to send" line is this, not the year's — an obligation
/// does not reset in January. See [ZakatRepository.fetchZakatTotalsAllTime] for
/// why it is paged.
@riverpod
Future<ZakatBalance> zakatBalanceAllTime(ZakatBalanceAllTimeRef ref) async {
  final repo = ref.watch(zakatRepositoryProvider);
  final totals = await repo.fetchZakatTotalsAllTime();
  return ZakatBalance(
    received: totals.received,
    submitted: totals.submitted,
  );
}

// ═══════════════════════════════════════════════════════════════════════════
// Markaz
// ═══════════════════════════════════════════════════════════════════════════

class MarkazEntry {
  final String id;
  final int month;
  final int year;
  final double amount;
  final DateTime submittedOn;
  final String? description;

  const MarkazEntry({
    required this.id,
    required this.month,
    required this.year,
    required this.amount,
    required this.submittedOn,
    this.description,
  });

  factory MarkazEntry.fromJson(Map<String, dynamic> json) => MarkazEntry(
        id: json['id'] as String,
        month: (json['month'] as num).toInt(),
        year: (json['year'] as num).toInt(),
        amount: _num(json['amount']),
        submittedOn: DateTime.parse(json['submitted_on'] as String),
        description: json['description'] as String?,
      );
}

/// Every Markaz submission ever made, newest first.
///
/// Not filtered by year. "Permanent, never deleted. One tap proof of any
/// submission" — the whole value is that the history is complete, so the screen
/// loads it complete and groups by year for reading.
@riverpod
Future<List<MarkazEntry>> markazSubmissions(MarkazSubmissionsRef ref) async {
  final repo = ref.watch(zakatRepositoryProvider);
  final data = await repo.fetchMarkazSubmissions();
  return data.map((e) => MarkazEntry.fromJson(e)).toList();
}

@riverpod
class ZakatActions extends _$ZakatActions {
  @override
  void build() {}

  Future<void> logZakat({
    required String type,
    required String donorOrPayee,
    required double amount,
    DateTime? date,
    String? notes,
  }) async {
    final repo = ref.read(zakatRepositoryProvider);
    await repo.insertZakat(
      type: type,
      donorOrPayee: donorOrPayee,
      amount: amount,
      date: date,
      notes: notes,
    );
    final on = date ?? DateTime.now();
    _refresh(on.year);
  }

  Future<void> updateZakat({
    required String id,
    required int year,
    required Map<String, dynamic> patch,
  }) async {
    final repo = ref.read(zakatRepositoryProvider);
    await repo.updateZakat(id, patch);
    _refresh(year);
  }

  Future<void> deleteZakat(String id, int year) async {
    final repo = ref.read(zakatRepositoryProvider);
    await repo.deleteZakat(id);
    _refresh(year);
  }

  Future<void> logMarkaz({
    required int year,
    required int month,
    required double amount,
    DateTime? date,
    String? description,
  }) async {
    final repo = ref.read(zakatRepositoryProvider);
    await repo.insertMarkaz(
      year: year,
      month: month,
      amount: amount,
      date: date,
      description: description,
    );
    ref.invalidate(markazSubmissionsProvider);
  }

  Future<void> deleteMarkaz(String id) async {
    final repo = ref.read(zakatRepositoryProvider);
    await repo.deleteMarkaz(id);
    ref.invalidate(markazSubmissionsProvider);
  }

  /// ⚠️ THE BALANCE, NOT JUST THE LIST.
  ///
  /// All three Zakat writes used to invalidate `zakatForYear` alone, so a
  /// receipt appeared in the list while the OUTSTANDING card above it kept the
  /// figure from before the payment. This file's own header calls treating
  /// Zakat as anything but a debt "the mistake the whole screen exists to
  /// prevent" — and that card was the one thing not refreshed.
  ///
  /// The finance summaries are invalidated too: Zakat is inside
  /// `finance_monthly_summary` and the carry-forward, so a receipt moves the
  /// headline balance as well.
  void _refresh(int year) {
    ref.invalidate(zakatForYearProvider(year));
    ref.invalidate(zakatBalanceProvider(year));
    ref.invalidate(monthlySummaryProvider);
    ref.invalidate(carryForwardProvider);
  }
}
