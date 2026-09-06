// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'finance_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$financeRevisionHash() => r'5c801da9a06a3d54757594c2d56c6cfe9e7e1990';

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
///
/// Copied from [financeRevision].
@ProviderFor(financeRevision)
final financeRevisionProvider = AutoDisposeProvider<DateTime>.internal(
  financeRevision,
  name: r'financeRevisionProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$financeRevisionHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FinanceRevisionRef = AutoDisposeProviderRef<DateTime>;
String _$monthlySummaryHash() => r'3e5338ed29fb499001be6f9025cbaf60cdef0bc8';

/// This month's summary card.
///
/// Copied from [monthlySummary].
@ProviderFor(monthlySummary)
final monthlySummaryProvider =
    AutoDisposeFutureProvider<MonthlySummary>.internal(
  monthlySummary,
  name: r'monthlySummaryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$monthlySummaryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MonthlySummaryRef = AutoDisposeFutureProviderRef<MonthlySummary>;
String _$yearFlowHash() => r'1052a35f3306683fc35391d25ecd7d45b2de749b';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// Twelve months of inflow and outflow, for the year strip.
///
/// `finance_monthly_summary` returns only months that HAVE rows, so a quiet
/// March is absent rather than zero. The gaps are filled here: the strip is a
/// calendar and every month must occupy its own slot, or the reader compares
/// April against what they think is March.
///
/// Copied from [yearFlow].
@ProviderFor(yearFlow)
const yearFlowProvider = YearFlowFamily();

/// Twelve months of inflow and outflow, for the year strip.
///
/// `finance_monthly_summary` returns only months that HAVE rows, so a quiet
/// March is absent rather than zero. The gaps are filled here: the strip is a
/// calendar and every month must occupy its own slot, or the reader compares
/// April against what they think is March.
///
/// Copied from [yearFlow].
class YearFlowFamily extends Family<AsyncValue<List<MonthFlow>>> {
  /// Twelve months of inflow and outflow, for the year strip.
  ///
  /// `finance_monthly_summary` returns only months that HAVE rows, so a quiet
  /// March is absent rather than zero. The gaps are filled here: the strip is a
  /// calendar and every month must occupy its own slot, or the reader compares
  /// April against what they think is March.
  ///
  /// Copied from [yearFlow].
  const YearFlowFamily();

  /// Twelve months of inflow and outflow, for the year strip.
  ///
  /// `finance_monthly_summary` returns only months that HAVE rows, so a quiet
  /// March is absent rather than zero. The gaps are filled here: the strip is a
  /// calendar and every month must occupy its own slot, or the reader compares
  /// April against what they think is March.
  ///
  /// Copied from [yearFlow].
  YearFlowProvider call(
    int year,
  ) {
    return YearFlowProvider(
      year,
    );
  }

  @override
  YearFlowProvider getProviderOverride(
    covariant YearFlowProvider provider,
  ) {
    return call(
      provider.year,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'yearFlowProvider';
}

/// Twelve months of inflow and outflow, for the year strip.
///
/// `finance_monthly_summary` returns only months that HAVE rows, so a quiet
/// March is absent rather than zero. The gaps are filled here: the strip is a
/// calendar and every month must occupy its own slot, or the reader compares
/// April against what they think is March.
///
/// Copied from [yearFlow].
class YearFlowProvider extends AutoDisposeFutureProvider<List<MonthFlow>> {
  /// Twelve months of inflow and outflow, for the year strip.
  ///
  /// `finance_monthly_summary` returns only months that HAVE rows, so a quiet
  /// March is absent rather than zero. The gaps are filled here: the strip is a
  /// calendar and every month must occupy its own slot, or the reader compares
  /// April against what they think is March.
  ///
  /// Copied from [yearFlow].
  YearFlowProvider(
    int year,
  ) : this._internal(
          (ref) => yearFlow(
            ref as YearFlowRef,
            year,
          ),
          from: yearFlowProvider,
          name: r'yearFlowProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$yearFlowHash,
          dependencies: YearFlowFamily._dependencies,
          allTransitiveDependencies: YearFlowFamily._allTransitiveDependencies,
          year: year,
        );

  YearFlowProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.year,
  }) : super.internal();

  final int year;

  @override
  Override overrideWith(
    FutureOr<List<MonthFlow>> Function(YearFlowRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: YearFlowProvider._internal(
        (ref) => create(ref as YearFlowRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        year: year,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<MonthFlow>> createElement() {
    return _YearFlowProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is YearFlowProvider && other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin YearFlowRef on AutoDisposeFutureProviderRef<List<MonthFlow>> {
  /// The parameter `year` of this provider.
  int get year;
}

class _YearFlowProviderElement
    extends AutoDisposeFutureProviderElement<List<MonthFlow>> with YearFlowRef {
  _YearFlowProviderElement(super.provider);

  @override
  int get year => (origin as YearFlowProvider).year;
}

String _$carryForwardHash() => r'dd6325dfab2eefdebca9bebfc7d355d31a7dc1d4';

/// See also [carryForward].
@ProviderFor(carryForward)
final carryForwardProvider = AutoDisposeFutureProvider<CarryForward>.internal(
  carryForward,
  name: r'carryForwardProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$carryForwardHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CarryForwardRef = AutoDisposeFutureProviderRef<CarryForward>;
String _$yearToDateHash() => r'c4ad0ccefc4ce93dee1bf63d709cb011c19ca168';

/// See also [yearToDate].
@ProviderFor(yearToDate)
final yearToDateProvider = AutoDisposeFutureProvider<YearToDate>.internal(
  yearToDate,
  name: r'yearToDateProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$yearToDateHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef YearToDateRef = AutoDisposeFutureProviderRef<YearToDate>;
String _$donationVelocityHash() => r'7860babc68d0c7bfcd6aaa004accca8cb672bbf8';

/// See also [donationVelocity].
@ProviderFor(donationVelocity)
final donationVelocityProvider =
    AutoDisposeFutureProvider<DonationVelocity>.internal(
  donationVelocity,
  name: r'donationVelocityProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$donationVelocityHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef DonationVelocityRef = AutoDisposeFutureProviderRef<DonationVelocity>;
String _$aanatRateHash() => r'4592482d07f65694c53a41746fee418ed99890ca';

/// See also [aanatRate].
@ProviderFor(aanatRate)
final aanatRateProvider = AutoDisposeFutureProvider<AanatRate?>.internal(
  aanatRate,
  name: r'aanatRateProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$aanatRateHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AanatRateRef = AutoDisposeFutureProviderRef<AanatRate?>;
String _$financeHealthHash() => r'4ca51cba2889c0e6e1f2612780869b9dbe45e9c3';

/// 0–100. What the ring on the dashboard shows.
///
/// Copied from [financeHealth].
@ProviderFor(financeHealth)
final financeHealthProvider = AutoDisposeFutureProvider<int>.internal(
  financeHealth,
  name: r'financeHealthProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$financeHealthHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FinanceHealthRef = AutoDisposeFutureProviderRef<int>;
String _$specialCauseTotalsHash() =>
    r'e876e532c86ef5bb5af5472164e0a33052795a36';

/// See also [specialCauseTotals].
@ProviderFor(specialCauseTotals)
final specialCauseTotalsProvider =
    AutoDisposeFutureProvider<List<SpecialCauseTotal>>.internal(
  specialCauseTotals,
  name: r'specialCauseTotalsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$specialCauseTotalsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef SpecialCauseTotalsRef
    = AutoDisposeFutureProviderRef<List<SpecialCauseTotal>>;
String _$isMonthClosedHash() => r'f4089fe9b6b0ccca4d3071dfb1c308ac7647ade8';

/// Whether this month is already closed.
///
/// Copied from [isMonthClosed].
@ProviderFor(isMonthClosed)
const isMonthClosedProvider = IsMonthClosedFamily();

/// Whether this month is already closed.
///
/// Copied from [isMonthClosed].
class IsMonthClosedFamily extends Family<AsyncValue<bool>> {
  /// Whether this month is already closed.
  ///
  /// Copied from [isMonthClosed].
  const IsMonthClosedFamily();

  /// Whether this month is already closed.
  ///
  /// Copied from [isMonthClosed].
  IsMonthClosedProvider call(
    int year,
    int month,
  ) {
    return IsMonthClosedProvider(
      year,
      month,
    );
  }

  @override
  IsMonthClosedProvider getProviderOverride(
    covariant IsMonthClosedProvider provider,
  ) {
    return call(
      provider.year,
      provider.month,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'isMonthClosedProvider';
}

/// Whether this month is already closed.
///
/// Copied from [isMonthClosed].
class IsMonthClosedProvider extends AutoDisposeFutureProvider<bool> {
  /// Whether this month is already closed.
  ///
  /// Copied from [isMonthClosed].
  IsMonthClosedProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => isMonthClosed(
            ref as IsMonthClosedRef,
            year,
            month,
          ),
          from: isMonthClosedProvider,
          name: r'isMonthClosedProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$isMonthClosedHash,
          dependencies: IsMonthClosedFamily._dependencies,
          allTransitiveDependencies:
              IsMonthClosedFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  IsMonthClosedProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.year,
    required this.month,
  }) : super.internal();

  final int year;
  final int month;

  @override
  Override overrideWith(
    FutureOr<bool> Function(IsMonthClosedRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: IsMonthClosedProvider._internal(
        (ref) => create(ref as IsMonthClosedRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        year: year,
        month: month,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<bool> createElement() {
    return _IsMonthClosedProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is IsMonthClosedProvider &&
        other.year == year &&
        other.month == month;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);
    hash = _SystemHash.combine(hash, month.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin IsMonthClosedRef on AutoDisposeFutureProviderRef<bool> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _IsMonthClosedProviderElement
    extends AutoDisposeFutureProviderElement<bool> with IsMonthClosedRef {
  _IsMonthClosedProviderElement(super.provider);

  @override
  int get year => (origin as IsMonthClosedProvider).year;
  @override
  int get month => (origin as IsMonthClosedProvider).month;
}

String _$financeNotifierHash() => r'9140a378f074e6f01ce1cdd1c948e86ddf3dc261';

/// Headline balance, kept for the Nazim's cockpit grid.
///
/// Copied from [FinanceNotifier].
@ProviderFor(FinanceNotifier)
final financeNotifierProvider =
    AutoDisposeAsyncNotifierProvider<FinanceNotifier, FinanceSummary>.internal(
  FinanceNotifier.new,
  name: r'financeNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$financeNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$FinanceNotifier = AutoDisposeAsyncNotifier<FinanceSummary>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
