import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/finance_report.dart';
import '../core/repositories/finance_repository.dart';
import '../widgets/month_chips.dart';
import 'auth_provider.dart';
import 'collection_provider.dart';
import 'finance_provider.dart';
import 'settings_provider.dart';
import 'zakat_provider.dart';

part 'month_close_provider.g.dart';

/// Closing a month: the checks before, the lock itself, and the report after.
///
/// The lock is written by `close_month()` in the database, not here. Two
/// reasons, both about the closing balance: it is the figure every later month
/// carries forward from, so a client one query stale would write a wrong
/// opening balance nobody notices until the year-end fails to reconcile; and
/// the check on unsubmitted pocket expenses has to happen inside the same
/// transaction as the insert or a submission can slip in between.

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

/// One pre-close condition.
class PreCloseCheck {
  final String label;
  final String detail;
  final bool passed;

  /// A failed BLOCKING check stops the close outright. Everything else is a
  /// warning Finance may knowingly proceed past.
  final bool blocking;

  const PreCloseCheck({
    required this.label,
    required this.detail,
    required this.passed,
    this.blocking = false,
  });
}

class PreCloseReport {
  final List<PreCloseCheck> checks;

  const PreCloseReport(this.checks);

  bool get canClose => !checks.any((c) => c.blocking && !c.passed);
  int get warnings => checks.where((c) => !c.passed && !c.blocking).length;
  bool get allClear => checks.every((c) => c.passed);
}

/// The checklist shown before a month is locked.
@riverpod
Future<PreCloseReport> preCloseChecks(
    PreCloseChecksRef ref, int year, int month) async {
  final repo = ref.watch(financeRepositoryProvider);
  
  // A count, not the rows — Finance cannot see unsubmitted pocket expenses and
  // must not. `unsubmitted_pocket_count()` returns the number and nothing else.
  final pendingCount = await repo.fetchUnsubmittedPocketCount(year, month);

  final zakat = await ref.watch(zakatBalanceProvider(year).future);
  final markaz = await ref.watch(markazSubmissionsProvider.future);
  final hasMarkaz =
      markaz.any((m) => m.year == year && m.month == month);

  final flagged = await repo.fetchFlaggedExpenses(year, month);
  final flaggedCount = flagged.length;

  return PreCloseReport([
    PreCloseCheck(
      label: 'Pocket expenses submitted',
      detail: pendingCount == 0
          ? 'Nothing left with the Bazm In-Charge.'
          : '$pendingCount still with the Bazm In-Charge. Closing now would '
              'lock them out of this month permanently.',
      passed: pendingCount == 0,
      blocking: true,
    ),
    PreCloseCheck(
      label: 'Zakat settled',
      detail: zakat.hasOutstanding
          ? '${zakat.outstanding.toStringAsFixed(0)} received and not yet sent '
              'to Markaz.'
          : 'Everything received has been sent on.',
      passed: !zakat.hasOutstanding,
    ),
    PreCloseCheck(
      label: 'Markaz submitted',
      detail: hasMarkaz
          ? 'Recorded for ${MonthChips.nameOf(month)}.'
          : 'No submission recorded for ${MonthChips.nameOf(month)}.',
      passed: hasMarkaz,
    ),
    PreCloseCheck(
      label: 'No open flags',
      detail: flaggedCount == 0
          ? 'Nothing awaiting the Nazim.'
          : '$flaggedCount entr${flaggedCount == 1 ? "y" : "ies"} flagged for '
              'the Nazim.',
      passed: flaggedCount == 0,
    ),
  ]);
}

/// Closed months, newest first.
@riverpod
Future<List<({int year, int month, double closingBalance, DateTime closedAt})>>
    closedMonths(ClosedMonthsRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final data = await repo.fetchClosedMonths();

  return data.map((r) => (
        year: (r['year'] as num).toInt(),
        month: (r['month'] as num).toInt(),
        closingBalance: _num(r['closing_balance']),
        closedAt: DateTime.parse(r['closed_at'] as String),
      )).toList();
}

/// The opening balance recorded for a year, or null if none was ever set.
@riverpod
Future<double?> openingBalanceFor(OpeningBalanceForRef ref, int year) async {
  final repo = ref.watch(financeRepositoryProvider);
  final data = await repo.fetchOpeningBalance(year);
  return data == null ? null : _num(data['amount']);
}

/// Gather every figure the monthly report needs.
///
/// Reads the same views the dashboard does, so the report and the screen cannot
/// disagree — the one thing that would make people stop trusting both.
@riverpod
Future<MonthlyReport> monthlyReportData(
    MonthlyReportDataRef ref, int year, int month) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final orgNameStr = ref.watch(orgNameProvider);
  final repo = ref.watch(financeRepositoryProvider);
  
  final data = await repo.fetchMonthlyReportData(year, month);

  return MonthlyReport(
    areaName: orgNameStr,
    year: year,
    month: month,
    monthName: MonthChips.nameOf(month),
    financeName: profile?.fullName ?? 'Finance',
    openingBalance: _num(data['opening_balance']),
    aanat: _num(data['aanat']),
    aanatByCircle: (data['aanat_by_circle'] as Map<String, dynamic>?)
            ?.map((k, v) => MapEntry(k, _num(v))) ??
        {},
    fund: _num(data['fund']),
    zaatiRufaqa: _num(data['zaati_rufaqa']),
    zaatiKarkunan: _num(data['zaati_karkunan']),
    zakatReceived: _num(data['zakat_received']),
    specialCauses: (data['special_causes'] as Map<String, dynamic>?)
            ?.map((k, v) => MapEntry(k, _num(v))) ??
        {},
    expensesByCategory: (data['expenses_by_category'] as Map<String, dynamic>?)
            ?.map((k, v) => MapEntry(k, _num(v))) ??
        {},
    zakatSubmitted: _num(data['zakat_submitted']),
    markaz: _num(data['markaz']),
  );
}

@riverpod
class MonthCloseActions extends _$MonthCloseActions {
  @override
  void build() {}

  /// Lock the month. Returns the closing balance the database computed.
  Future<double> close(int year, int month) async {
    final repo = ref.read(financeRepositoryProvider);
    final balance = await repo.closeMonth(year, month);
    _refresh(year, month);
    return _num(balance);
  }

  /// Nazim only, and always audited.
  Future<void> reopen(int year, int month, String reason) async {
    final repo = ref.read(financeRepositoryProvider);
    await repo.reopenMonth(year, month, reason);
    _refresh(year, month);
  }

  /// One row per year. An upsert because "set the opening balance" is a thing
  /// you do once and then correct, not a log.
  Future<void> setOpeningBalance({
    required int year,
    required double amount,
    String? description,
  }) async {
    final repo = ref.read(financeRepositoryProvider);
    await repo.upsertOpeningBalance(
      year: year,
      amount: amount,
      description: description,
    );

    ref.invalidate(openingBalanceForProvider(year));
    ref.invalidate(carryForwardProvider);
  }

  void _refresh(int year, int month) {
    ref.invalidate(closedMonthsProvider);
    ref.invalidate(isMonthClosedProvider(year, month));
    ref.invalidate(preCloseChecksProvider(year, month));
    ref.invalidate(carryForwardProvider);
    ref.invalidate(financeHealthProvider);
  }
}

/// True when the message came from `close_month`'s blocking check, so the UI
/// can say which pocket expenses rather than "could not close".
bool isPendingPocketError(Object e) =>
    e.toString().contains('still with the Bazm In-Charge');

/// Re-exported so screens do not import the collection provider just for this.
bool isClosedMonth(Object e) => isClosedMonthError(e);
