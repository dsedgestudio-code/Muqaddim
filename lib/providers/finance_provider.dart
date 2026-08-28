import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/repositories/finance_repository.dart';

part 'finance_provider.g.dart';

/// The Finance department's numbers.
///
/// ⚠️ REBUILT for `06_SCREENS_FINANCE.md`, which supersedes BUILD_11 entirely.
///
/// ⚠️ ALL AGGREGATIONS ARE NOW SERVER-SIDE. The previous version downloaded raw
/// rows and summed them in Dart `for` loops. Those calculations now live in
/// PostgreSQL RPCs (see `99m_aggregation_rpcs.sql`), returning pre-computed
/// results in a single round trip. This eliminates client-side memory pressure,
/// reduces network egress, and ensures the arithmetic lives in one place.
///
/// SPECIAL CAUSES ARE RING-FENCED. Money raised for a named cause is not the
/// branch's money, so it is absent from the balance and the carry-forward, and
/// appears only on its own lines. That is why [specialCauseTotals] is a
/// separate provider rather than a field on the summary.

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

/// One month's inflow and outflow, from `finance_monthly_summary`.
class MonthlySummary {
  final int year;
  final int month;
  final double aanat;
  final double fund;
  final double zaatiAanat;
  final double zakatReceived;
  final double expenses;
  final double zakatSubmitted;
  final double markaz;

  const MonthlySummary({
    required this.year,
    required this.month,
    this.aanat = 0,
    this.fund = 0,
    this.zaatiAanat = 0,
    this.zakatReceived = 0,
    this.expenses = 0,
    this.zakatSubmitted = 0,
    this.markaz = 0,
  });

  double get totalInflow => aanat + fund + zaatiAanat + zakatReceived;
  double get totalOutflow => expenses + zakatSubmitted + markaz;
  double get netBalance => totalInflow - totalOutflow;
  bool get isPositive => netBalance >= 0;

  /// A month with no rows at all — rendered as zeroes rather than an error,
  /// because a month that has not started yet is empty, not broken.
  factory MonthlySummary.empty(int year, int month) =>
      MonthlySummary(year: year, month: month);

  factory MonthlySummary.fromJson(Map<String, dynamic> json) => MonthlySummary(
        year: (json['year'] as num).toInt(),
        month: (json['month'] as num).toInt(),
        aanat: _num(json['total_aanat']),
        fund: _num(json['total_fund']),
        zaatiAanat: _num(json['total_zaati_aanat']),
        zakatReceived: _num(json['total_zakat_received']),
        expenses: _num(json['total_expenses']),
        zakatSubmitted: _num(json['total_zakat_submitted']),
        markaz: _num(json['total_markaz']),
      );
}

/// This month's summary card.
@riverpod
Future<MonthlySummary> monthlySummary(MonthlySummaryRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final now = DateTime.now();
  final data = await repo.fetchMonthlySummary(now.year, now.month);

  return data == null
      ? MonthlySummary.empty(now.year, now.month)
      : MonthlySummary.fromJson(data);
}

/// The carry-forward card: where the money started and where it stands.
///
/// ⚠️ NOW A SINGLE RPC instead of downloading all monthly summaries and
/// looping in Dart. See `carry_forward_summary()` in 99m_aggregation_rpcs.sql.
/// One month of the year strip. Always twelve of these, in order.
class MonthFlow {
  final int month;
  final double inflow;
  final double outflow;

  const MonthFlow({
    required this.month,
    required this.inflow,
    required this.outflow,
  });

  double get net => inflow - outflow;

  /// A month with no activity at all. Drawn as an empty slot rather than
  /// omitted — a year strip missing March would silently misread as a
  /// eleven-month year.
  bool get isEmpty => inflow == 0 && outflow == 0;
}

/// Twelve months of inflow and outflow, for the year strip.
///
/// `finance_monthly_summary` returns only months that HAVE rows, so a quiet
/// March is absent rather than zero. The gaps are filled here: the strip is a
/// calendar and every month must occupy its own slot, or the reader compares
/// April against what they think is March.
@riverpod
Future<List<MonthFlow>> yearFlow(YearFlowRef ref, int year) async {
  final repo = ref.watch(financeRepositoryProvider);
  final rows = await repo.fetchYearMonths(year);

  final byMonth = {
    for (final r in rows)
      (r['month'] as num).toInt(): MonthFlow(
        month: (r['month'] as num).toInt(),
        inflow: _num(r['total_inflow']),
        outflow: _num(r['total_outflow']),
      ),
  };

  return [
    for (var m = 1; m <= 12; m++)
      byMonth[m] ?? MonthFlow(month: m, inflow: 0, outflow: 0),
  ];
}

class CarryForward {
  final double openingBalance;
  final double inflowToDate;
  final double outflowToDate;

  const CarryForward({
    required this.openingBalance,
    required this.inflowToDate,
    required this.outflowToDate,
  });

  double get currentBalance => openingBalance + inflowToDate - outflowToDate;
  bool get isPositive => currentBalance >= 0;
}

@riverpod
Future<CarryForward> carryForward(CarryForwardRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final data = await repo.fetchCarryForward(DateTime.now().year);

  return CarryForward(
    openingBalance: _num(data['opening_balance']),
    inflowToDate: _num(data['total_inflow']),
    outflowToDate: _num(data['total_outflow']),
  );
}

/// Everything since January of the current year.
///
/// ⚠️ NOW A SINGLE RPC instead of downloading all monthly summaries and
/// looping in Dart. See `year_to_date_summary()` in 99m_aggregation_rpcs.sql.
class YearToDate {
  final double collected;
  final double spent;
  final double toMarkaz;
  final double balance;

  const YearToDate({
    required this.collected,
    required this.spent,
    required this.toMarkaz,
    required this.balance,
  });
}

@riverpod
Future<YearToDate> yearToDate(YearToDateRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final data = await repo.fetchYearToDate(DateTime.now().year);

  final collected = _num(data['collected']);
  final spent = _num(data['spent']);
  final markaz = _num(data['markaz']);
  final zakatOut = _num(data['zakat_out']);

  return YearToDate(
    collected: collected,
    spent: spent,
    toMarkaz: markaz,
    balance: collected - spent - markaz - zakatOut,
  );
}

/// This week against last week.
///
/// ⚠️ NOW A SINGLE RPC instead of downloading 14 days of raw rows from four
/// tables and bucketing in Dart. See `donation_velocity()` in
/// 99m_aggregation_rpcs.sql.
class DonationVelocity {
  final double thisWeek;
  final double lastWeek;

  const DonationVelocity({required this.thisWeek, required this.lastWeek});
}

@riverpod
Future<DonationVelocity> donationVelocity(DonationVelocityRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final data = await repo.fetchDonationVelocity();

  return DonationVelocity(
    thisWeek: _num(data['this_week']),
    lastWeek: _num(data['last_week']),
  );
}

/// "18 of 28 Muawineen contributed — 64%".
class AanatRate {
  final int total;
  final int contributed;
  final double percent;

  const AanatRate({
    required this.total,
    required this.contributed,
    required this.percent,
  });
}

@riverpod
Future<AanatRate?> aanatRate(AanatRateRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final now = DateTime.now();
  final data = await repo.fetchAanatRate(now.year, now.month);

  if (data == null) return null;
  return AanatRate(
    total: (data['total_muawineen'] as num?)?.toInt() ?? 0,
    contributed: (data['contributed'] as num?)?.toInt() ?? 0,
    percent: _num(data['collection_rate_pct']),
  );
}

/// 0–100. What the ring on the dashboard shows.
@riverpod
Future<int> financeHealth(FinanceHealthRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.fetchHealthScore();
}

/// One line per active special cause, for the summary card and the tab.
///
/// ⚠️ NOW A SINGLE RPC with GROUP BY instead of downloading every row and
/// summing in Dart. See `special_cause_totals_v()` in 99m_aggregation_rpcs.sql.
class SpecialCauseTotal {
  final String id;
  final String name;
  final double total;

  const SpecialCauseTotal({
    required this.id,
    required this.name,
    required this.total,
  });
}

@riverpod
Future<List<SpecialCauseTotal>> specialCauseTotals(
    SpecialCauseTotalsRef ref) async {
  final repo = ref.watch(financeRepositoryProvider);
  final rows = await repo.fetchSpecialCauseTotals();

  return rows
      .map((r) => SpecialCauseTotal(
            id: r['id'] as String,
            name: r['name'] as String,
            total: _num(r['total']),
          ))
      .toList();
}

/// Whether this month is already closed.
@riverpod
Future<bool> isMonthClosed(IsMonthClosedRef ref, int year, int month) async {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.isMonthClosed(year, month);
}

/// Headline balance, kept for the Nazim's cockpit grid.
@riverpod
class FinanceNotifier extends _$FinanceNotifier {
  @override
  Future<FinanceSummary> build() async {
    final cf = await ref.watch(carryForwardProvider.future);
    return FinanceSummary(
      totalDonations: cf.inflowToDate,
      totalExpenses: cf.outflowToDate,
      balance: cf.currentBalance,
    );
  }
}

class FinanceSummary {
  final double totalDonations;
  final double totalExpenses;
  final double balance;

  const FinanceSummary({
    required this.totalDonations,
    required this.totalExpenses,
    required this.balance,
  });

  bool get isPositive => balance >= 0;
}
