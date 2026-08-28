// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'finance_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$monthlySummaryHash() => r'be2051e7c10283e6599f59eb28911458f9bce3a7';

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
String _$yearFlowHash() => r'804729a983580fb6fb0bd016d205d62fa9c1230a';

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

String _$carryForwardHash() => r'b982849e6f0bfefe3651f5b82843f360cfc5df62';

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
String _$yearToDateHash() => r'becf6801db2944ccd41ebbd0ad5ad273a09af246';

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
String _$donationVelocityHash() => r'b4421f61d812972a41fcc1aaff875edcff08a35c';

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
String _$aanatRateHash() => r'a85d846e5886e06f186cd9926aad7aebccbffa14';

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
String _$financeHealthHash() => r'153daaf97fd366c20adcb3560bcb768153a06fc8';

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
    r'1abdbcb73443e53b08a2c7efccaa39e28ad59d91';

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
String _$isMonthClosedHash() => r'906edfb4313d63d67b934b97b1164e4f10510adf';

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
