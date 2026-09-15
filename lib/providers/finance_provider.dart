import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/repositories/finance_repository.dart';
import 'zakat_provider.dart';
import 'realtime_scope.dart';
import '../core/provider_cache.dart';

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

  /// ⚠️ ZAKAT AND MARKAZ ARE BOTH RING-FENCED. NEITHER IS IN ANY TOTAL.
  ///
  /// This is the same treatment special causes already get (see the header):
  /// money that passes through the branch's hands without ever being the
  /// branch's own is reported on its own lines and left out of the balance.
  ///
  /// **Zakat** is held on trust — every rupee received has to reach Markaz.
  /// Counting the receipt as inflow made the balance read higher than the
  /// branch actually has, and counting the submission as outflow only cancelled
  /// that out in months where the money arrived and left in the same period.
  /// Held across a month boundary — the normal case — the balance was
  /// overstated by exactly the amount being held for somebody else.
  ///
  /// **Markaz** is the branch's obligation to the centre, and the owner's call
  /// is that it belongs beside Zakat rather than inside general outflow: both
  /// are money owed onward rather than money spent, and mixing them into
  /// expenses made "what did we spend this month" unanswerable.
  ///
  /// ⚠️ THE SQL STILL COUNTS BOTH. `finance_monthly_summary.total_inflow`
  /// includes `zakat_received`, and `total_outflow` includes `zakat_submitted`
  /// AND `markaz` (`99e` §342-344). The database is deliberately left alone, so
  /// every figure derived from those columns is netted on this side — see
  /// [carryForward], [yearToDate] and [yearFlow].
  double get totalInflow => aanat + fund + zaatiAanat;
  double get totalOutflow => expenses;
  double get netBalance => totalInflow - totalOutflow;
  bool get isPositive => netBalance >= 0;

  /// What arrived as Zakat this month and has not yet gone on to Markaz.
  ///
  /// Month-scoped, so it can be negative when a previous month's Zakat is sent
  /// on. The cumulative figure — "how much do we still owe" — is
  /// `zakatOutstandingAllTime`, which is what the statement reports.
  double get zakatHeldThisMonth => zakatReceived - zakatSubmitted;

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

/// Ticks whenever any table under the money moves.
///
/// ⚠️ THIS EXISTS BECAUSE CACHE INVALIDATION WAS A PER-WRITER COURTESY, AND A
/// WRITER FORGOT.
///
/// On 2026-09-02 `logAanat` and `logAanatMonths` were found never to have
/// called `_refreshSummaries()`. Six of eight write methods did; the two for
/// the branch's *main* collection stream did not. A Muawin logged a payment,
/// the row reached Postgres, and the balance, carry-forward, collection rate
/// and health score on screen went on showing yesterday's figures until the app
/// was restarted. Clean analyze. Green suite. Weeks.
///
/// The shape of that mistake is structural, not careless: the writers live in
/// `collection_provider.dart`, the summaries live here, and the only thing
/// joining them is a hand-written list of eight `ref.invalidate` calls that
/// every new writer has to remember. That list is one forgotten line away from
/// the same bug, forever.
///
/// So the summaries now also re-run because the DATA CHANGED. Realtime echoes a
/// change back to its own author, so this covers the writer's own device as
/// well as everybody else's — which is the case that actually broke.
///
/// ── WHY ONE TICKER AND NOT A SUBSCRIPTION PER PROVIDER ────────────────────
///
/// Every summary here aggregates across all of these tables, so subscribing
/// each one individually would be nine providers × seven tables = sixty-three
/// channels for one screen. One ticker they all watch is seven.
///
/// ⚠️ AND IT IS NOT ON `financeRepositoryProvider`, which would have been the
/// tidier seam — that provider is `keepAlive: true`, so the channels would
/// stay open for the whole session, including for the members and librarians
/// who never open a finance screen at all. This one is autoDispose: the
/// sockets exist while somebody is looking at the money, and not otherwise.
///
/// ⚠️ THE TABLES ARE BASE TABLES, NOT WHAT THE REPOSITORY READS.
/// `FinanceRepository` reads `finance_monthly_summary`, `aanat_collection_rate`
/// and `finance_health_score`, and all three are VIEWS. A view cannot be
/// published to a replication publication — subscribing to one connects,
/// succeeds, and never delivers anything. These are the tables those views
/// aggregate over, published by `115_realtime_for_the_money.sql`, and
/// `test/realtime_publication_test.dart` compares the two lists so that a name
/// wrong in either place fails loudly rather than silently.
///
/// Returns the moment of the change rather than a constant, because Riverpod
/// does not notify watchers when a rebuild produces an equal value.
/// ⚠️ WRITTEN OUT ONE CALL PER TABLE, AND NOT AS A LOOP OVER A LIST.
///
/// `test/realtime_publication_test.dart` finds subscriptions by grepping for
/// `table: '<literal>'`. A loop passing `table: table` matches that regex
/// nowhere, so the first draft of this provider subscribed to seven tables that
/// the guard could not see — and the guard was proved blind by deleting an
/// `ADD TABLE` from `115` and watching it still pass.
///
/// That is the same silent failure this whole mechanism exists to prevent,
/// reintroduced one layer up: the code would have looked subscribed, the test
/// would have looked green, and a missing table would have shown up as
/// "finance just doesn't refresh" months later. `115` writes its nine
/// statements out longhand for this exact reason. So does this.
@riverpod
DateTime financeRevision(FinanceRevisionRef ref) {
  // No filters anywhere here: these are one branch's own ledgers, written a
  // handful of times a meeting, not a shared firehose. A filter would buy
  // nothing and would silently watch the wrong column if a name ever drifted.

  // Inflow.
  refreshOnMyHalqaChange(ref, table: 'aanat_collection');
  refreshOnMyHalqaChange(ref, table: 'fund_collection');
  refreshOnMyHalqaChange(ref, table: 'zaati_aanat_collection');
  refreshOnMyHalqaChange(ref, table: 'special_cause_collections');

  // Outflow. Without this the summaries refresh on income and go stale on
  // spending, which is worse than not refreshing at all — half-fresh figures
  // still get trusted.
  refreshOnMyHalqaChange(ref, table: 'expenses');

  // The two that rewrite every figure on every finance screen at once.
  refreshOnMyHalqaChange(ref, table: 'month_closes');
  refreshOnMyHalqaChange(ref, table: 'opening_balances');

  return DateTime.now();
}

/// This month's summary card.
@riverpod
Future<MonthlySummary> monthlySummary(MonthlySummaryRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  ref.watch(financeRevisionProvider);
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
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  ref.watch(financeRevisionProvider);
  final repo = ref.watch(financeRepositoryProvider);
  final rows = await repo.fetchYearMonths(year);

  // Zakat and Markaz netted out per month, for the same reason the balance
  // nets them out: a bar drawn from money the branch was only holding tells
  // the reader the month was busier than it was.
  final byMonth = {
    for (final r in rows)
      (r['month'] as num).toInt(): MonthFlow(
        month: (r['month'] as num).toInt(),
        inflow: _num(r['total_inflow']) - _num(r['total_zakat_received']),
        outflow: _num(r['total_outflow']) -
            _num(r['total_zakat_submitted']) -
            _num(r['total_markaz']),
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
  ref.watch(financeRevisionProvider);
  final repo = ref.watch(financeRepositoryProvider);
  final year = DateTime.now().year;

  // ⚠️ ZAKAT IS SUBTRACTED HERE, NOT IN SQL.
  //
  // `carry_forward_summary` sums `finance_monthly_summary`, whose totals
  // include Zakat both ways — so the balance it returns is the branch's money
  // PLUS whatever Zakat is currently being held. The database is deliberately
  // left alone, so the netting happens on this side.
  //
  // Netting per YEAR is correct even when a receipt and its submission fall in
  // different years: Zakat received in December and sent on in January reduces
  // January's outflow by an amount that never entered January's inflow, and
  // subtracting the same figure from both sides leaves that year's branch
  // balance untouched — which is the right answer, because none of it was ever
  // the branch's money.
  final (data, zakat, markaz) = await (
    repo.fetchCarryForward(year),
    ref.watch(zakatBalanceProvider(year).future),
    ref.watch(markazSubmissionsProvider.future),
  ).wait;

  final markazThisYear = markaz
      .where((m) => m.year == year)
      .fold<double>(0, (t, m) => t + m.amount);

  return CarryForward(
    openingBalance: _num(data['opening_balance']),
    inflowToDate: _num(data['total_inflow']) - zakat.received,
    outflowToDate:
        _num(data['total_outflow']) - zakat.submitted - markazThisYear,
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
  ref.watch(financeRevisionProvider);
  final repo = ref.watch(financeRepositoryProvider);
  final year = DateTime.now().year;

  final (data, zakat) = await (
    repo.fetchYearToDate(year),
    ref.watch(zakatBalanceProvider(year).future),
  ).wait;

  // `collected` is `SUM(total_inflow)`, which includes Zakat received, so it is
  // netted the same way the carry-forward is.
  //
  // The balance is then `collected - spent` and nothing else. Zakat and Markaz
  // are both ring-fenced, so subtracting either here would remove it from a
  // figure it was never in. `toMarkaz` is still carried because the screen
  // reports it on its own line.
  final collected = _num(data['collected']) - zakat.received;
  final spent = _num(data['spent']);

  return YearToDate(
    collected: collected,
    spent: spent,
    toMarkaz: _num(data['markaz']),
    balance: collected - spent,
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
  ref.watch(financeRevisionProvider);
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
  ref.watch(financeRevisionProvider);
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
  ref.watch(financeRevisionProvider);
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
  ref.watch(financeRevisionProvider);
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
  ref.watch(financeRevisionProvider);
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
