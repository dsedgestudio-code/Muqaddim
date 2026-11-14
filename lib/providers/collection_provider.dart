import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/realtime.dart';
import '../core/supabase_service.dart';
import 'finance_provider.dart';
import 'realtime_scope.dart';

part 'collection_provider.g.dart';

/// The four collection streams: Aanat, Fund, Zaati Aanat and Special Causes.
///
/// Finance Rufqa is the ONLY role that writes any of this — "Is the ONLY
/// person who logs donations. Nobody else touches donation logging."
/// `99e` §6 backs that: every table here has a read policy for Finance and
/// Nazim, and a write policy for Finance alone. The Nazim can look and cannot
/// log.
///
/// ⚠️ A CLOSED MONTH REJECTS WRITES. `guard_closed_month` raises on insert,
/// update and delete once `month_closes` holds that period. Every action below
/// can therefore fail for a reason that is not the user's mistake, which is why
/// the screens catch it by name rather than showing "something went wrong".

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

/// Text Postgres raises from `guard_closed_month`. Matched rather than parsed —
/// a closed month is an expected outcome, not a fault, and it deserves its own
/// sentence in the UI.
bool isClosedMonthError(Object e) => e.toString().contains('is closed');

// ═══════════════════════════════════════════════════════════════════════════
// People
// ═══════════════════════════════════════════════════════════════════════════

/// Someone who collects Aanat, attached to a circle for the grouped view.
class Muawein {
  final String id;
  final String circleId;
  final String circleName;
  final String name;
  final String type; // aanat | fund | both
  final bool isActive;

  const Muawein({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.name,
    required this.type,
    required this.isActive,
  });

  bool get collectsAanat => type == 'aanat' || type == 'both';

  factory Muawein.fromJson(Map<String, dynamic> json) => Muawein(
        id: json['id'] as String,
        circleId: json['circle_id'] as String,
        circleName: (json['circles'] as Map?)?['name'] as String? ?? 'Circle',
        name: json['name'] as String,
        type: json['type'] as String,
        isActive: (json['is_active'] as bool?) ?? true,
      );
}

/// A Zaati Aanat contributor — Rufaqa or Karkunan.
class FinanceMember {
  final String id;
  final String name;
  final String memberType; // rufaqa | karkunan
  final bool isActive;

  const FinanceMember({
    required this.id,
    required this.name,
    required this.memberType,
    required this.isActive,
  });

  bool get isRufaqa => memberType == 'rufaqa';

  factory FinanceMember.fromJson(Map<String, dynamic> json) => FinanceMember(
        id: json['id'] as String,
        name: json['name'] as String,
        memberType: json['member_type'] as String,
        isActive: (json['is_active'] as bool?) ?? true,
      );
}

/// Active Muawineen, ordered so the grouped list falls out without re-sorting.
@riverpod
Future<List<Muawein>> muawineen(MuawineenRef ref) async {
  refreshOnMyHalqaChange(ref, table: 'finance_muawineen');
  final data = await supabase
      .from('finance_muawineen')
      .select('*, circles(name)')
      .eq('is_active', true)
      .order('name');
  return (data as List)
      .map((e) => Muawein.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Every Muawein including retired ones, for the manage screen.
@riverpod
Future<List<Muawein>> allMuawineen(AllMuawineenRef ref) async {
  refreshOnMyHalqaChange(ref, table: 'finance_muawineen');
  final data = await supabase
      .from('finance_muawineen')
      .select('*, circles(name)')
      .order('name');
  return (data as List)
      .map((e) => Muawein.fromJson(e as Map<String, dynamic>))
      .toList();
}

@riverpod
Future<List<FinanceMember>> financeMembers(FinanceMembersRef ref) async {
  refreshOnMyHalqaChange(ref, table: 'finance_members');
  final data = await supabase
      .from('finance_members')
      .select('*')
      .eq('is_active', true)
      .order('name');
  return (data as List)
      .map((e) => FinanceMember.fromJson(e as Map<String, dynamic>))
      .toList();
}

@riverpod
Future<List<FinanceMember>> allFinanceMembers(AllFinanceMembersRef ref) async {
  refreshOnMyHalqaChange(ref, table: 'finance_members');
  final data = await supabase.from('finance_members').select('*').order('name');
  return (data as List)
      .map((e) => FinanceMember.fromJson(e as Map<String, dynamic>))
      .toList();
}

// ═══════════════════════════════════════════════════════════════════════════
// Aanat
// ═══════════════════════════════════════════════════════════════════════════

/// What one Muawein paid in one month.
class AanatEntry {
  final String id;
  final String muaweinId;
  final int month;
  final int year;
  final double amount;
  final DateTime collectedOn;
  final String? notes;

  const AanatEntry({
    required this.id,
    required this.muaweinId,
    required this.month,
    required this.year,
    required this.amount,
    required this.collectedOn,
    this.notes,
  });

  factory AanatEntry.fromJson(Map<String, dynamic> json) => AanatEntry(
        id: json['id'] as String,
        muaweinId: json['muawein_id'] as String,
        month: (json['month'] as num).toInt(),
        year: (json['year'] as num).toInt(),
        amount: _num(json['amount']),
        collectedOn: DateTime.parse(json['collected_on'] as String),
        notes: json['notes'] as String?,
      );
}

/// One month's Aanat, keyed by Muawein so a row lookup is O(1) rather than a
/// scan per name — the grouped list does one lookup per person on every build.
@riverpod
Future<Map<String, AanatEntry>> aanatForMonth(
    AanatForMonthRef ref, int year, int month) async {
  // ⚠️ SCOPED BY HALQA, NOT BY YEAR. `year` holds two or three distinct
  // values in the whole table, so it narrowed almost nothing and narrowed
  // nothing at all across tenants: every halqa filing a 2026 row woke every
  // subscriber watching 2026, anywhere. Re-querying on a sibling year inside
  // your own halqa is the cheaper mistake by orders of magnitude.
  refreshOnMyHalqaChange(ref, table: 'aanat_collection');
  final data = await supabase
      .from('aanat_collection')
      .select('*')
      .eq('year', year)
      .eq('month', month);

  return {
    for (final row in (data as List).cast<Map<String, dynamic>>())
      row['muawein_id'] as String: AanatEntry.fromJson(row),
  };
}

// ═══════════════════════════════════════════════════════════════════════════
// Fund
// ═══════════════════════════════════════════════════════════════════════════

class FundEntry {
  final String id;
  final String donorName;
  final int month;
  final int year;
  final double amount;
  final String? description;
  final DateTime collectedOn;
  final String? notes;

  const FundEntry({
    required this.id,
    required this.donorName,
    required this.month,
    required this.year,
    required this.amount,
    this.description,
    required this.collectedOn,
    this.notes,
  });

  factory FundEntry.fromJson(Map<String, dynamic> json) => FundEntry(
        id: json['id'] as String,
        donorName: json['donor_name'] as String,
        month: (json['month'] as num).toInt(),
        year: (json['year'] as num).toInt(),
        amount: _num(json['amount']),
        description: json['description'] as String?,
        collectedOn: DateTime.parse(json['collected_on'] as String),
        notes: json['notes'] as String?,
      );
}

@riverpod
Future<List<FundEntry>> fundForMonth(
    FundForMonthRef ref, int year, int month) async {
  // Halqa, not year — see `aanatForMonth`.
  refreshOnMyHalqaChange(ref, table: 'fund_collection');
  final data = await supabase
      .from('fund_collection')
      .select('*')
      .eq('year', year)
      .eq('month', month)
      .order('collected_on', ascending: false);
  return (data as List)
      .map((e) => FundEntry.fromJson(e as Map<String, dynamic>))
      .toList();
}

// ═══════════════════════════════════════════════════════════════════════════
// Zaati Aanat
// ═══════════════════════════════════════════════════════════════════════════

/// A whole year for one member: month number to amount.
typedef ZaatiYear = Map<String, Map<int, double>>;

/// The grid behind the Zaati Aanat tab — member id → month → amount.
///
/// Fetched as one year rather than twelve monthly queries: the screen shows
/// all twelve columns at once, so twelve round trips would be twelve loading
/// states for one table.
///
/// ⚠️ PAGED, and it has to be. One year of this table is MEMBERS × 12 ROWS.
/// PostgREST caps a response at 1000 and truncates SILENTLY, so past ~83
/// finance members the grid quietly lost its tail and every total on the tab
/// was wrong with no error anywhere. Rows are pulled in 1000-row windows until
/// a short page says the year is exhausted.
@riverpod
Future<ZaatiYear> zaatiForYear(ZaatiForYearRef ref, int year) async {
  // Halqa, not year — see `aanatForMonth`.
  refreshOnMyHalqaChange(ref, table: 'zaati_aanat_collection');
  const window = 1000;
  final grid = <String, Map<int, double>>{};

  for (var from = 0;; from += window) {
    final data = await supabase
        .from('zaati_aanat_collection')
        .select('member_id, month, amount')
        .eq('year', year)
        // A stable order is what makes the windows disjoint. Without it
        // Postgres may return rows in a different order per request and a
        // window can repeat or skip rows.
        .order('member_id')
        .order('month')
        .range(from, from + window - 1);

    final rows = (data as List).cast<Map<String, dynamic>>();
    for (final row in rows) {
      final id = row['member_id'] as String;
      final month = (row['month'] as num).toInt();
      (grid[id] ??= {})[month] = _num(row['amount']);
    }
    if (rows.length < window) break;
  }
  return grid;
}

// ═══════════════════════════════════════════════════════════════════════════
// Special causes
// ═══════════════════════════════════════════════════════════════════════════

class CauseEntry {
  final String id;
  final String causeId;
  final String donorName;
  final double amount;
  final DateTime collectedOn;
  final String? notes;

  const CauseEntry({
    required this.id,
    required this.causeId,
    required this.donorName,
    required this.amount,
    required this.collectedOn,
    this.notes,
  });

  factory CauseEntry.fromJson(Map<String, dynamic> json) => CauseEntry(
        id: json['id'] as String,
        causeId: json['cause_id'] as String,
        donorName: json['donor_name'] as String,
        amount: _num(json['amount']),
        collectedOn: DateTime.parse(json['collected_on'] as String),
        notes: json['notes'] as String?,
      );
}

/// ⚠️ DELIBERATELY UNBOUNDED, and do not "fix" it with a `.limit()`.
///
/// This is the one ledger read in Finance with no period scope, so a sweep for
/// unbounded selects will land on it. A limit would make it worse, not better:
/// the same list feeds `_export` in `special_causes_tab`, and a CSV of a
/// cause's donations that is quietly missing rows is a wrong financial record
/// handed to somebody as a right one. Fifty donors shown instead of two
/// hundred is a visible bug; fifty EXPORTED instead of two hundred is not.
///
/// The ceiling is PostgREST's 1000, which one cause reaches only with a
/// thousand separate donations. When a drive gets that big the answer is a
/// pager with the export moved server-side — not a cap bolted on here.
///
/// Nothing is totalled off this list: the cause's figure comes from
/// `special_cause_totals_v`, so a truncation would shorten a list rather than
/// silently understate money.
@riverpod
Future<List<CauseEntry>> causeEntries(
    CauseEntriesRef ref, String causeId) async {
  refreshOnChange(ref,
      table: 'special_cause_collections',
      filter: eqFilter('cause_id', causeId));
  final data = await supabase
      .from('special_cause_collections')
      .select('*')
      .eq('cause_id', causeId)
      .order('collected_on', ascending: false);
  return (data as List)
      .map((e) => CauseEntry.fromJson(e as Map<String, dynamic>))
      .toList();
}

// ═══════════════════════════════════════════════════════════════════════════
// Writes
// ═══════════════════════════════════════════════════════════════════════════

@riverpod
class CollectionActions extends _$CollectionActions {
  @override
  void build() {}

  String get _me {
    final id = currentUserId;
    if (id == null) throw StateError('Not signed in');
    return id;
  }

  // ── Muawineen ────────────────────────────────────────────────────────────

  Future<void> addMuawein({
    required String name,
    required String circleId,
    required String type,
  }) async {
    await supabase.from('finance_muawineen').insert({
      'roofka_id': _me,
      'circle_id': circleId,
      'name': name,
      'type': type,
    });
    _refreshPeople();
  }

  Future<void> updateMuawein(String id, Map<String, dynamic> patch) async {
    await supabase.from('finance_muawineen').update(patch).eq('id', id);
    _refreshPeople();
  }

  /// Retire rather than delete. A Muawein with two years of Aanat behind them
  /// cascades that history away on DELETE, and last year's collection rate
  /// would silently change.
  Future<void> setMuaweinActive(String id, bool active) =>
      updateMuawein(id, {'is_active': active});

  // ── Zaati members ────────────────────────────────────────────────────────

  Future<void> addFinanceMember({
    required String name,
    required String memberType,
  }) async {
    await supabase.from('finance_members').insert({
      'roofka_id': _me,
      'name': name,
      'member_type': memberType,
    });
    _refreshPeople();
  }

  Future<void> setFinanceMemberActive(String id, bool active) async {
    await supabase
        .from('finance_members')
        .update({'is_active': active}).eq('id', id);
    _refreshPeople();
  }

  // ── Aanat ────────────────────────────────────────────────────────────────

  /// Record one month for one Muawein.
  ///
  /// An UPSERT, not an insert: `UNIQUE (muawein_id, month, year)` means the
  /// second attempt at a month is a correction, not a duplicate. Logging 500
  /// then realising it was 700 has to overwrite, or the month reads 1,200.
  Future<void> logAanat({
    required String muaweinId,
    required int year,
    required int month,
    required double amount,
    DateTime? collectedOn,
    String? notes,
  }) async {
    await supabase.from('aanat_collection').upsert({
      'roofka_id': _me,
      'muawein_id': muaweinId,
      'year': year,
      'month': month,
      'amount': amount,
      'collected_on':
          (collectedOn ?? DateTime.now()).toIso8601String().split('T').first,
      'notes': notes,
    }, onConflict: 'muawein_id,month,year');

    ref.invalidate(aanatForMonthProvider(year, month));
    // ⚠️ AUDIT A25 — THIS WAS MISSING, AND AANAT IS THE MAIN STREAM.
    //
    // Six of the eight write methods here called `_refreshSummaries()`; the two
    // Aanat ones did not, so logging the branch's largest collection left the
    // balance, the carry-forward, the collection rate and the health score
    // showing the figure from before the payment — until the app was restarted.
    // That is device item 1/6 as the owner reported it, still live in the one
    // stream most likely to be used.
    _refreshSummaries();
  }

  /// One Muawein paying several months at once — the common case when someone
  /// clears six months in one visit.
  ///
  /// A single upsert of all rows, so a partial failure cannot leave three
  /// months recorded and three not. Every affected month is then invalidated,
  /// since the screen may be sitting on any of them.
  Future<void> logAanatMonths({
    required String muaweinId,
    required int year,
    required Map<int, double> amountByMonth,
    DateTime? collectedOn,
    String? notes,
  }) async {
    if (amountByMonth.isEmpty) return;
    final on =
        (collectedOn ?? DateTime.now()).toIso8601String().split('T').first;

    await supabase.from('aanat_collection').upsert([
      for (final entry in amountByMonth.entries)
        {
          'roofka_id': _me,
          'muawein_id': muaweinId,
          'year': year,
          'month': entry.key,
          'amount': entry.value,
          'collected_on': on,
          'notes': notes,
        },
    ], onConflict: 'muawein_id,month,year');

    for (final month in amountByMonth.keys) {
      ref.invalidate(aanatForMonthProvider(year, month));
    }
    // Same gap as `logAanat`, and worse here: this is the six-months-at-once
    // path, so the figure left stale is the largest single change the
    // summaries ever see.
    _refreshSummaries();
  }

  // ── Fund ─────────────────────────────────────────────────────────────────

  Future<void> logFund({
    required String donorName,
    required int year,
    required int month,
    required double amount,
    String? description,
    DateTime? collectedOn,
    String? notes,
  }) async {
    await supabase.from('fund_collection').insert({
      'roofka_id': _me,
      'donor_name': donorName,
      'year': year,
      'month': month,
      'amount': amount,
      'description': description,
      'collected_on':
          (collectedOn ?? DateTime.now()).toIso8601String().split('T').first,
      'notes': notes,
    });
    ref.invalidate(fundForMonthProvider(year, month));
    _refreshSummaries();
  }

  Future<void> updateFund(
      String id, int year, int month, Map<String, dynamic> patch) async {
    await supabase.from('fund_collection').update(patch).eq('id', id);
    ref.invalidate(fundForMonthProvider(year, month));
    _refreshSummaries();
  }

  Future<void> deleteFund(String id, int year, int month) async {
    await supabase.from('fund_collection').delete().eq('id', id);
    ref.invalidate(fundForMonthProvider(year, month));
    _refreshSummaries();
  }

  // ── Zaati Aanat ──────────────────────────────────────────────────────────

  /// Same upsert reasoning as Aanat — one cell, one month, corrections
  /// overwrite.
  Future<void> logZaati({
    required String memberId,
    required int year,
    required int month,
    required double amount,
    DateTime? collectedOn,
  }) async {
    await supabase.from('zaati_aanat_collection').upsert({
      'roofka_id': _me,
      'member_id': memberId,
      'year': year,
      'month': month,
      'amount': amount,
      'collected_on':
          (collectedOn ?? DateTime.now()).toIso8601String().split('T').first,
    }, onConflict: 'member_id,month,year');

    ref.invalidate(zaatiForYearProvider(year));
    _refreshSummaries();
  }

  // ── Special causes ───────────────────────────────────────────────────────

  Future<void> logCauseDonation({
    required String causeId,
    required String donorName,
    required double amount,
    DateTime? collectedOn,
    String? notes,
  }) async {
    await supabase.from('special_cause_collections').insert({
      'roofka_id': _me,
      'cause_id': causeId,
      'donor_name': donorName,
      'amount': amount,
      'collected_on':
          (collectedOn ?? DateTime.now()).toIso8601String().split('T').first,
      'notes': notes,
    });
    ref.invalidate(causeEntriesProvider(causeId));
    _refreshSummaries();
  }

  Future<void> createSpecialCause({
    required String name,
    String? description,
  }) async {
    await supabase.from('special_causes').insert({
      'name': name,
      if (description != null && description.isNotEmpty)
        'description': description,
      'created_by': _me,
    });
    _refreshSummaries();
  }

  Future<void> deleteCauseDonation(String id, String causeId) async {
    await supabase.from('special_cause_collections').delete().eq('id', id);
    ref.invalidate(causeEntriesProvider(causeId));
    _refreshSummaries();
  }

  void _refreshPeople() {
    ref.invalidate(muawineenProvider);
    ref.invalidate(allMuawineenProvider);
    ref.invalidate(financeMembersProvider);
    ref.invalidate(allFinanceMembersProvider);
  }

  /// ⚠️ MONEY IN CHANGES EVERY FIGURE ABOVE THE LIST IT LANDED IN.
  ///
  /// Every write here used to invalidate only its own period-scoped list, so
  /// logging a donation updated the row and left the BALANCE, the
  /// CARRY-FORWARD and the COLLECTION RATE showing the figure from before the
  /// payment — on the one screen where a stale number is not a cosmetic problem.
  ///
  /// These all read `finance_monthly_summary` or an RPC over the same tables,
  /// so any collection write moves all of them.
  void _refreshSummaries() {
    ref.invalidate(monthlySummaryProvider);
    ref.invalidate(carryForwardProvider);
    ref.invalidate(yearToDateProvider);
    ref.invalidate(yearFlowProvider);
    ref.invalidate(donationVelocityProvider);
    ref.invalidate(aanatRateProvider);
    ref.invalidate(financeHealthProvider);
    ref.invalidate(specialCauseTotalsProvider);
  }
}
