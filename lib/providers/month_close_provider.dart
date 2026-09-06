import 'dart:convert';
import 'dart:typed_data';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/finance_report.dart';
import '../core/storage.dart';
import '../core/supabase_service.dart';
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

  // ⚠️ FOUR ROUND TRIPS, IN PARALLEL — and this provider is itself awaited by
  // `financeAttention`, so every wait added here was a wait the Finance
  // dashboard took before it could paint anything at all. Serially these were
  // four; none of them reads a line above it.
  //
  // The count is a count, not the rows — Finance cannot see unsubmitted pocket
  // expenses and must not. `unsubmitted_pocket_count()` returns the number and
  // nothing else.
  final (pendingCount, zakat, markaz, flagged) = await (
    repo.fetchUnsubmittedPocketCount(year, month),
    ref.watch(zakatBalanceProvider(year).future),
    ref.watch(markazSubmissionsProvider.future),
    repo.fetchFlaggedExpenses(year, month),
  ).wait;

  final hasMarkaz = markaz.any((m) => m.year == year && m.month == month);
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
Future<
    List<
        ({
          int year,
          int month,
          double closingBalance,
          DateTime closedAt,
          String? reportPath,
          DateTime? seenAt
        })>> closedMonths(ClosedMonthsRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final data = await repo.fetchClosedMonths();

  return data
      .map((r) => (
            year: (r['year'] as num).toInt(),
            month: (r['month'] as num).toInt(),
            closingBalance: _num(r['closing_balance']),
            closedAt: DateTime.parse(r['closed_at'] as String),
            reportPath: r['report_pdf_url'] as String?,
            seenAt: r['seen_at'] == null
                ? null
                : DateTime.parse(r['seen_at'] as String),
          ))
      .toList();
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

  // The month's figures and the running Zakat obligation together — the
  // statement needs both and they come from different places.
  final (data, allTime) = await (
    repo.fetchMonthlyReportData(year, month),
    ref.watch(zakatBalanceAllTimeProvider.future),
  ).wait;

  return monthlyReportFromRpc(
    data,
    areaName: orgNameStr,
    year: year,
    month: month,
    financeName: profile?.fullName ?? 'Finance',
    zakatReceivedAllTime: allTime.received,
    zakatSubmittedAllTime: allTime.submitted,
  );
}

/// One breakdown, from the ARRAY the RPC actually returns.
///
/// `monthly_report_full` builds each breakdown with
/// `json_agg(row_to_json(...))`, so it arrives as a LIST of rows —
/// `[{"category": "Markaz", "total": 1200}]` — and never as an object keyed by
/// name. [keyField] names the column holding the label, because the three
/// breakdowns do not agree on it: `category`, `circle_name`, and plain `name`.
Map<String, double> _breakdown(dynamic value, String keyField) {
  if (value is! List) return const {};
  final out = <String, double>{};
  for (final row in value) {
    if (row is! Map) continue;
    final key = row[keyField] as String?;
    if (key == null || key.isEmpty) continue;
    // Two rows can share a label only if the GROUP BY changes; summing rather
    // than overwriting means a duplicate would show up as a bigger number
    // instead of silently discarding money.
    out[key] = (out[key] ?? 0) + _num(row['total']);
  }
  return out;
}

/// Turn `monthly_report_full`'s JSON into the report.
///
/// ⚠️ SEPARATE FROM THE PROVIDER SO IT CAN BE TESTED. Every field below is a
/// key that has to match a `json_build_object` argument in `99m` exactly, and
/// this is the one place in the app where getting that wrong is a WRONG NUMBER
/// on a financial record rather than a blank screen.
///
/// ── WHAT WAS WRONG, AND WHY IT WAS WORSE THAN THE CRASH ───────────────────
///
/// The statement screen died with
/// `type 'List<dynamic>' is not a subtype of type 'Map<String, dynamic>?'`,
/// because all three breakdowns were cast to a Map. That was the visible half.
///
/// The invisible half was five keys that did not exist:
///
///     Dart asked for      the RPC returns
///     --------------      ---------------
///     aanat               total_aanat
///     fund                total_fund
///     zaati_rufaqa        total_zaati_rufaqa
///     zaati_karkunan      total_zaati_karkunan
///     markaz              markaz_submitted
///
/// A missing key is null, and `_num(null)` is 0. So the moment the crash was
/// fixed, the report would have printed **zero Aanat, zero Fund, zero Zaati
/// and zero Markaz** — a clean, plausible, permanently wrong document handed
/// to the Nazim as the month's record. The crash was the only thing stopping
/// it, which is the entire argument for reading these keys off the function
/// rather than from memory.
MonthlyReport monthlyReportFromRpc(
  Map<String, dynamic> data, {
  required String areaName,
  required int year,
  required int month,
  required String financeName,
  // Cumulative, and deliberately NOT read off `data`: `monthly_report_full` is
  // month-scoped, and the Zakat still owed to Markaz spans every year on
  // record. Defaulted so the many tests that build a report for one month do
  // not all have to supply them.
  double zakatReceivedAllTime = 0,
  double zakatSubmittedAllTime = 0,
}) =>
    MonthlyReport(
      areaName: areaName,
      year: year,
      month: month,
      monthName: MonthChips.nameOf(month),
      financeName: financeName,
      openingBalance: _num(data['opening_balance']),
      aanat: _num(data['total_aanat']),
      fund: _num(data['total_fund']),
      zaatiRufaqa: _num(data['total_zaati_rufaqa']),
      zaatiKarkunan: _num(data['total_zaati_karkunan']),
      zakatReceived: _num(data['zakat_received']),
      zakatSubmitted: _num(data['zakat_submitted']),
      markaz: _num(data['markaz_submitted']),
      aanatByCircle: _breakdown(data['aanat_by_circle'], 'circle_name'),
      expensesByCategory: _breakdown(data['expenses_by_category'], 'category'),
      specialCauses: _breakdown(data['special_causes'], 'name'),
      zakatReceivedAllTime: zakatReceivedAllTime,
      zakatSubmittedAllTime: zakatSubmittedAllTime,
    );

@riverpod
class MonthCloseActions extends _$MonthCloseActions {
  @override
  void build() {}

  /// Lock the month. Returns the closing balance the database computed.
  /// Close the month AND file its statement with the Nazim. `106`.
  ///
  /// One action, because a statement for an open month can still change after
  /// it has been read — the owner's decision, and the reason `month_closes`
  /// carried `report_pdf_url` from the start.
  ///
  /// ⚠️ THE CLOSE IS NOT ROLLED BACK IF THE UPLOAD FAILS. The month is closed
  /// the moment the RPC returns; the files are an artefact of that, not a
  /// condition of it. Losing a network connection between the two must not
  /// leave the books half-closed, so the upload is allowed to fail on its own
  /// and the statement can be filed again afterwards — `attach_month_report`
  /// is idempotent and the storage path is by period, so re-filing overwrites
  /// rather than duplicating.
  Future<double> close(int year, int month) async {
    final repo = ref.read(financeRepositoryProvider);
    final balance = await repo.closeMonth(year, month);
    _refresh(year, month);

    try {
      await fileMonthlyStatement(year, month);
    } catch (_) {
      // Swallowed on purpose — see above. The screen shows the month as
      // closed with its statement missing, and offers to file it again.
    }
    return _num(balance);
  }

  /// Build the statement, upload both formats, and record them on the close.
  ///
  /// Separate from [close] so a failed upload can be retried without
  /// reopening the month, and so the Nazim's screen can offer "file it again"
  /// for months closed before `106` existed.
  Future<void> fileMonthlyStatement(int year, int month) async {
    final report =
        await ref.read(monthlyReportDataProvider(year, month).future);

    // Bytes, never a `dart:io` file — the same rule every upload in this app
    // follows, and the reason this works in a browser as well as on a phone.
    final pdf = await uploadFinanceReport(
      year: year,
      month: month,
      // `buildReportPdf` returns a `Uint8List` directly now — the old
      // `fromList` wrapper copied the whole document for nothing.
      bytes: await buildReportPdf(report),
      isPdf: true,
    );
    final csv = await uploadFinanceReport(
      year: year,
      month: month,
      bytes:
          Uint8List.fromList(utf8.encode('\u{FEFF}${reportCsvText(report)}')),
      isPdf: false,
    );

    await supabase.rpc('attach_month_report', params: {
      'p_year': year,
      'p_month': month,
      'p_pdf': pdf,
      'p_csv': csv,
    });
    _refresh(year, month);
  }

  /// The Nazim, having read it.
  Future<void> acknowledge(int year, int month) async {
    await supabase.rpc('acknowledge_month_close',
        params: {'p_year': year, 'p_month': month});
    _refresh(year, month);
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

  /// ⚠️ THE FIGURES, NOT JUST THE LOCK. BUILD_18 item 22.
  ///
  /// This used to refresh the close state, the checks, the carry-forward and
  /// the health score — and nothing else. So closing a month drew a padlock
  /// while every number around it kept its pre-close value, which is exactly
  /// what "it just shows a lock" describes.
  void _refresh(int year, int month) {
    ref.invalidate(closedMonthsProvider);
    ref.invalidate(isMonthClosedProvider(year, month));
    ref.invalidate(preCloseChecksProvider(year, month));
    ref.invalidate(carryForwardProvider);
    ref.invalidate(financeHealthProvider);
    ref.invalidate(monthlySummaryProvider);
    ref.invalidate(yearFlowProvider);
    ref.invalidate(yearToDateProvider);
    ref.invalidate(monthlyReportDataProvider(year, month));
  }
}

/// True when the message came from `close_month`'s blocking check, so the UI
/// can say which pocket expenses rather than "could not close".
bool isPendingPocketError(Object e) =>
    e.toString().contains('still with the Bazm In-Charge');

/// Re-exported so screens do not import the collection provider just for this.
bool isClosedMonth(Object e) => isClosedMonthError(e);
