// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'month_close_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$preCloseChecksHash() => r'a645568b60c038230da7620f09df64f893f03323';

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

/// The checklist shown before a month is locked.
///
/// Copied from [preCloseChecks].
@ProviderFor(preCloseChecks)
const preCloseChecksProvider = PreCloseChecksFamily();

/// The checklist shown before a month is locked.
///
/// Copied from [preCloseChecks].
class PreCloseChecksFamily extends Family<AsyncValue<PreCloseReport>> {
  /// The checklist shown before a month is locked.
  ///
  /// Copied from [preCloseChecks].
  const PreCloseChecksFamily();

  /// The checklist shown before a month is locked.
  ///
  /// Copied from [preCloseChecks].
  PreCloseChecksProvider call(
    int year,
    int month,
  ) {
    return PreCloseChecksProvider(
      year,
      month,
    );
  }

  @override
  PreCloseChecksProvider getProviderOverride(
    covariant PreCloseChecksProvider provider,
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
  String? get name => r'preCloseChecksProvider';
}

/// The checklist shown before a month is locked.
///
/// Copied from [preCloseChecks].
class PreCloseChecksProvider extends AutoDisposeFutureProvider<PreCloseReport> {
  /// The checklist shown before a month is locked.
  ///
  /// Copied from [preCloseChecks].
  PreCloseChecksProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => preCloseChecks(
            ref as PreCloseChecksRef,
            year,
            month,
          ),
          from: preCloseChecksProvider,
          name: r'preCloseChecksProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$preCloseChecksHash,
          dependencies: PreCloseChecksFamily._dependencies,
          allTransitiveDependencies:
              PreCloseChecksFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  PreCloseChecksProvider._internal(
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
    FutureOr<PreCloseReport> Function(PreCloseChecksRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PreCloseChecksProvider._internal(
        (ref) => create(ref as PreCloseChecksRef),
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
  AutoDisposeFutureProviderElement<PreCloseReport> createElement() {
    return _PreCloseChecksProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PreCloseChecksProvider &&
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

mixin PreCloseChecksRef on AutoDisposeFutureProviderRef<PreCloseReport> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _PreCloseChecksProviderElement
    extends AutoDisposeFutureProviderElement<PreCloseReport>
    with PreCloseChecksRef {
  _PreCloseChecksProviderElement(super.provider);

  @override
  int get year => (origin as PreCloseChecksProvider).year;
  @override
  int get month => (origin as PreCloseChecksProvider).month;
}

String _$closedMonthsHash() => r'0b90ebb4bf2cec0bbfa9900bd5595a53ef91888e';

/// Closed months, newest first.
///
/// Copied from [closedMonths].
@ProviderFor(closedMonths)
final closedMonthsProvider = AutoDisposeFutureProvider<
    List<
        ({
          int year,
          int month,
          double closingBalance,
          DateTime closedAt,
          String? reportPath,
          DateTime? seenAt
        })>>.internal(
  closedMonths,
  name: r'closedMonthsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$closedMonthsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ClosedMonthsRef = AutoDisposeFutureProviderRef<
    List<
        ({
          int year,
          int month,
          double closingBalance,
          DateTime closedAt,
          String? reportPath,
          DateTime? seenAt
        })>>;
String _$openingBalanceForHash() => r'1b158a0dbefabb56bef6d84bee55fcbe14eed817';

/// The opening balance recorded for a year, or null if none was ever set.
///
/// Copied from [openingBalanceFor].
@ProviderFor(openingBalanceFor)
const openingBalanceForProvider = OpeningBalanceForFamily();

/// The opening balance recorded for a year, or null if none was ever set.
///
/// Copied from [openingBalanceFor].
class OpeningBalanceForFamily extends Family<AsyncValue<double?>> {
  /// The opening balance recorded for a year, or null if none was ever set.
  ///
  /// Copied from [openingBalanceFor].
  const OpeningBalanceForFamily();

  /// The opening balance recorded for a year, or null if none was ever set.
  ///
  /// Copied from [openingBalanceFor].
  OpeningBalanceForProvider call(
    int year,
  ) {
    return OpeningBalanceForProvider(
      year,
    );
  }

  @override
  OpeningBalanceForProvider getProviderOverride(
    covariant OpeningBalanceForProvider provider,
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
  String? get name => r'openingBalanceForProvider';
}

/// The opening balance recorded for a year, or null if none was ever set.
///
/// Copied from [openingBalanceFor].
class OpeningBalanceForProvider extends AutoDisposeFutureProvider<double?> {
  /// The opening balance recorded for a year, or null if none was ever set.
  ///
  /// Copied from [openingBalanceFor].
  OpeningBalanceForProvider(
    int year,
  ) : this._internal(
          (ref) => openingBalanceFor(
            ref as OpeningBalanceForRef,
            year,
          ),
          from: openingBalanceForProvider,
          name: r'openingBalanceForProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$openingBalanceForHash,
          dependencies: OpeningBalanceForFamily._dependencies,
          allTransitiveDependencies:
              OpeningBalanceForFamily._allTransitiveDependencies,
          year: year,
        );

  OpeningBalanceForProvider._internal(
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
    FutureOr<double?> Function(OpeningBalanceForRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: OpeningBalanceForProvider._internal(
        (ref) => create(ref as OpeningBalanceForRef),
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
  AutoDisposeFutureProviderElement<double?> createElement() {
    return _OpeningBalanceForProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OpeningBalanceForProvider && other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin OpeningBalanceForRef on AutoDisposeFutureProviderRef<double?> {
  /// The parameter `year` of this provider.
  int get year;
}

class _OpeningBalanceForProviderElement
    extends AutoDisposeFutureProviderElement<double?>
    with OpeningBalanceForRef {
  _OpeningBalanceForProviderElement(super.provider);

  @override
  int get year => (origin as OpeningBalanceForProvider).year;
}

String _$monthlyReportDataHash() => r'df2c5d0f95e5bf41b0af36af926e4fc4a1ed1303';

/// Gather every figure the monthly report needs.
///
/// Reads the same views the dashboard does, so the report and the screen cannot
/// disagree — the one thing that would make people stop trusting both.
///
/// Copied from [monthlyReportData].
@ProviderFor(monthlyReportData)
const monthlyReportDataProvider = MonthlyReportDataFamily();

/// Gather every figure the monthly report needs.
///
/// Reads the same views the dashboard does, so the report and the screen cannot
/// disagree — the one thing that would make people stop trusting both.
///
/// Copied from [monthlyReportData].
class MonthlyReportDataFamily extends Family<AsyncValue<MonthlyReport>> {
  /// Gather every figure the monthly report needs.
  ///
  /// Reads the same views the dashboard does, so the report and the screen cannot
  /// disagree — the one thing that would make people stop trusting both.
  ///
  /// Copied from [monthlyReportData].
  const MonthlyReportDataFamily();

  /// Gather every figure the monthly report needs.
  ///
  /// Reads the same views the dashboard does, so the report and the screen cannot
  /// disagree — the one thing that would make people stop trusting both.
  ///
  /// Copied from [monthlyReportData].
  MonthlyReportDataProvider call(
    int year,
    int month,
  ) {
    return MonthlyReportDataProvider(
      year,
      month,
    );
  }

  @override
  MonthlyReportDataProvider getProviderOverride(
    covariant MonthlyReportDataProvider provider,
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
  String? get name => r'monthlyReportDataProvider';
}

/// Gather every figure the monthly report needs.
///
/// Reads the same views the dashboard does, so the report and the screen cannot
/// disagree — the one thing that would make people stop trusting both.
///
/// Copied from [monthlyReportData].
class MonthlyReportDataProvider
    extends AutoDisposeFutureProvider<MonthlyReport> {
  /// Gather every figure the monthly report needs.
  ///
  /// Reads the same views the dashboard does, so the report and the screen cannot
  /// disagree — the one thing that would make people stop trusting both.
  ///
  /// Copied from [monthlyReportData].
  MonthlyReportDataProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => monthlyReportData(
            ref as MonthlyReportDataRef,
            year,
            month,
          ),
          from: monthlyReportDataProvider,
          name: r'monthlyReportDataProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$monthlyReportDataHash,
          dependencies: MonthlyReportDataFamily._dependencies,
          allTransitiveDependencies:
              MonthlyReportDataFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  MonthlyReportDataProvider._internal(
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
    FutureOr<MonthlyReport> Function(MonthlyReportDataRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MonthlyReportDataProvider._internal(
        (ref) => create(ref as MonthlyReportDataRef),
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
  AutoDisposeFutureProviderElement<MonthlyReport> createElement() {
    return _MonthlyReportDataProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MonthlyReportDataProvider &&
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

mixin MonthlyReportDataRef on AutoDisposeFutureProviderRef<MonthlyReport> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _MonthlyReportDataProviderElement
    extends AutoDisposeFutureProviderElement<MonthlyReport>
    with MonthlyReportDataRef {
  _MonthlyReportDataProviderElement(super.provider);

  @override
  int get year => (origin as MonthlyReportDataProvider).year;
  @override
  int get month => (origin as MonthlyReportDataProvider).month;
}

String _$monthCloseActionsHash() => r'819c0f9f8e21fa15ffc761dcae6652ddf517f24b';

/// See also [MonthCloseActions].
@ProviderFor(MonthCloseActions)
final monthCloseActionsProvider =
    AutoDisposeNotifierProvider<MonthCloseActions, void>.internal(
  MonthCloseActions.new,
  name: r'monthCloseActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$monthCloseActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$MonthCloseActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
