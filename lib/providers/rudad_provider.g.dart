// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rudad_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$rudadForPeriodHash() => r'22cd1556dde1f15fb740f1c8d6a07f1654ecf5f1';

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

/// The report for one scope and period, draft or submitted.
///
/// Copied from [rudadForPeriod].
@ProviderFor(rudadForPeriod)
const rudadForPeriodProvider = RudadForPeriodFamily();

/// The report for one scope and period, draft or submitted.
///
/// Copied from [rudadForPeriod].
class RudadForPeriodFamily extends Family<AsyncValue<RudadReport?>> {
  /// The report for one scope and period, draft or submitted.
  ///
  /// Copied from [rudadForPeriod].
  const RudadForPeriodFamily();

  /// The report for one scope and period, draft or submitted.
  ///
  /// Copied from [rudadForPeriod].
  RudadForPeriodProvider call({
    required String reportType,
    required String? entityId,
    required int year,
    required int month,
  }) {
    return RudadForPeriodProvider(
      reportType: reportType,
      entityId: entityId,
      year: year,
      month: month,
    );
  }

  @override
  RudadForPeriodProvider getProviderOverride(
    covariant RudadForPeriodProvider provider,
  ) {
    return call(
      reportType: provider.reportType,
      entityId: provider.entityId,
      year: provider.year,
      month: provider.month,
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
  String? get name => r'rudadForPeriodProvider';
}

/// The report for one scope and period, draft or submitted.
///
/// Copied from [rudadForPeriod].
class RudadForPeriodProvider extends AutoDisposeFutureProvider<RudadReport?> {
  /// The report for one scope and period, draft or submitted.
  ///
  /// Copied from [rudadForPeriod].
  RudadForPeriodProvider({
    required String reportType,
    required String? entityId,
    required int year,
    required int month,
  }) : this._internal(
          (ref) => rudadForPeriod(
            ref as RudadForPeriodRef,
            reportType: reportType,
            entityId: entityId,
            year: year,
            month: month,
          ),
          from: rudadForPeriodProvider,
          name: r'rudadForPeriodProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$rudadForPeriodHash,
          dependencies: RudadForPeriodFamily._dependencies,
          allTransitiveDependencies:
              RudadForPeriodFamily._allTransitiveDependencies,
          reportType: reportType,
          entityId: entityId,
          year: year,
          month: month,
        );

  RudadForPeriodProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.reportType,
    required this.entityId,
    required this.year,
    required this.month,
  }) : super.internal();

  final String reportType;
  final String? entityId;
  final int year;
  final int month;

  @override
  Override overrideWith(
    FutureOr<RudadReport?> Function(RudadForPeriodRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: RudadForPeriodProvider._internal(
        (ref) => create(ref as RudadForPeriodRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        reportType: reportType,
        entityId: entityId,
        year: year,
        month: month,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<RudadReport?> createElement() {
    return _RudadForPeriodProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is RudadForPeriodProvider &&
        other.reportType == reportType &&
        other.entityId == entityId &&
        other.year == year &&
        other.month == month;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, reportType.hashCode);
    hash = _SystemHash.combine(hash, entityId.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);
    hash = _SystemHash.combine(hash, month.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin RudadForPeriodRef on AutoDisposeFutureProviderRef<RudadReport?> {
  /// The parameter `reportType` of this provider.
  String get reportType;

  /// The parameter `entityId` of this provider.
  String? get entityId;

  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _RudadForPeriodProviderElement
    extends AutoDisposeFutureProviderElement<RudadReport?>
    with RudadForPeriodRef {
  _RudadForPeriodProviderElement(super.provider);

  @override
  String get reportType => (origin as RudadForPeriodProvider).reportType;
  @override
  String? get entityId => (origin as RudadForPeriodProvider).entityId;
  @override
  int get year => (origin as RudadForPeriodProvider).year;
  @override
  int get month => (origin as RudadForPeriodProvider).month;
}

String _$rudadYearHash() => r'4b2bc37d16f13473d57e7a6c5db35d8933573342';

/// Every report the caller can see for a year. RLS decides which.
///
/// Copied from [rudadYear].
@ProviderFor(rudadYear)
const rudadYearProvider = RudadYearFamily();

/// Every report the caller can see for a year. RLS decides which.
///
/// Copied from [rudadYear].
class RudadYearFamily extends Family<AsyncValue<List<RudadReport>>> {
  /// Every report the caller can see for a year. RLS decides which.
  ///
  /// Copied from [rudadYear].
  const RudadYearFamily();

  /// Every report the caller can see for a year. RLS decides which.
  ///
  /// Copied from [rudadYear].
  RudadYearProvider call(
    int year,
  ) {
    return RudadYearProvider(
      year,
    );
  }

  @override
  RudadYearProvider getProviderOverride(
    covariant RudadYearProvider provider,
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
  String? get name => r'rudadYearProvider';
}

/// Every report the caller can see for a year. RLS decides which.
///
/// Copied from [rudadYear].
class RudadYearProvider extends AutoDisposeFutureProvider<List<RudadReport>> {
  /// Every report the caller can see for a year. RLS decides which.
  ///
  /// Copied from [rudadYear].
  RudadYearProvider(
    int year,
  ) : this._internal(
          (ref) => rudadYear(
            ref as RudadYearRef,
            year,
          ),
          from: rudadYearProvider,
          name: r'rudadYearProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$rudadYearHash,
          dependencies: RudadYearFamily._dependencies,
          allTransitiveDependencies: RudadYearFamily._allTransitiveDependencies,
          year: year,
        );

  RudadYearProvider._internal(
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
    FutureOr<List<RudadReport>> Function(RudadYearRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: RudadYearProvider._internal(
        (ref) => create(ref as RudadYearRef),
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
  AutoDisposeFutureProviderElement<List<RudadReport>> createElement() {
    return _RudadYearProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is RudadYearProvider && other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin RudadYearRef on AutoDisposeFutureProviderRef<List<RudadReport>> {
  /// The parameter `year` of this provider.
  int get year;
}

class _RudadYearProviderElement
    extends AutoDisposeFutureProviderElement<List<RudadReport>>
    with RudadYearRef {
  _RudadYearProviderElement(super.provider);

  @override
  int get year => (origin as RudadYearProvider).year;
}

String _$rudadAutofillHash() => r'f354151f00379d130745cd45ce81b2f9fa12943f';

/// Build the pre-filled values for a blank form.
///
/// Header fields, rank counts, programs held and their attendance, plus the
/// library stock on the circle form. Everything else starts empty for the
/// in-charge to fill.
///
/// Copied from [rudadAutofill].
@ProviderFor(rudadAutofill)
const rudadAutofillProvider = RudadAutofillFamily();

/// Build the pre-filled values for a blank form.
///
/// Header fields, rank counts, programs held and their attendance, plus the
/// library stock on the circle form. Everything else starts empty for the
/// in-charge to fill.
///
/// Copied from [rudadAutofill].
class RudadAutofillFamily extends Family<AsyncValue<RudadAutofill>> {
  /// Build the pre-filled values for a blank form.
  ///
  /// Header fields, rank counts, programs held and their attendance, plus the
  /// library stock on the circle form. Everything else starts empty for the
  /// in-charge to fill.
  ///
  /// Copied from [rudadAutofill].
  const RudadAutofillFamily();

  /// Build the pre-filled values for a blank form.
  ///
  /// Header fields, rank counts, programs held and their attendance, plus the
  /// library stock on the circle form. Everything else starts empty for the
  /// in-charge to fill.
  ///
  /// Copied from [rudadAutofill].
  RudadAutofillProvider call({
    required String reportType,
    required String? entityId,
    required int year,
    required int month,
  }) {
    return RudadAutofillProvider(
      reportType: reportType,
      entityId: entityId,
      year: year,
      month: month,
    );
  }

  @override
  RudadAutofillProvider getProviderOverride(
    covariant RudadAutofillProvider provider,
  ) {
    return call(
      reportType: provider.reportType,
      entityId: provider.entityId,
      year: provider.year,
      month: provider.month,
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
  String? get name => r'rudadAutofillProvider';
}

/// Build the pre-filled values for a blank form.
///
/// Header fields, rank counts, programs held and their attendance, plus the
/// library stock on the circle form. Everything else starts empty for the
/// in-charge to fill.
///
/// Copied from [rudadAutofill].
class RudadAutofillProvider extends AutoDisposeFutureProvider<RudadAutofill> {
  /// Build the pre-filled values for a blank form.
  ///
  /// Header fields, rank counts, programs held and their attendance, plus the
  /// library stock on the circle form. Everything else starts empty for the
  /// in-charge to fill.
  ///
  /// Copied from [rudadAutofill].
  RudadAutofillProvider({
    required String reportType,
    required String? entityId,
    required int year,
    required int month,
  }) : this._internal(
          (ref) => rudadAutofill(
            ref as RudadAutofillRef,
            reportType: reportType,
            entityId: entityId,
            year: year,
            month: month,
          ),
          from: rudadAutofillProvider,
          name: r'rudadAutofillProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$rudadAutofillHash,
          dependencies: RudadAutofillFamily._dependencies,
          allTransitiveDependencies:
              RudadAutofillFamily._allTransitiveDependencies,
          reportType: reportType,
          entityId: entityId,
          year: year,
          month: month,
        );

  RudadAutofillProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.reportType,
    required this.entityId,
    required this.year,
    required this.month,
  }) : super.internal();

  final String reportType;
  final String? entityId;
  final int year;
  final int month;

  @override
  Override overrideWith(
    FutureOr<RudadAutofill> Function(RudadAutofillRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: RudadAutofillProvider._internal(
        (ref) => create(ref as RudadAutofillRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        reportType: reportType,
        entityId: entityId,
        year: year,
        month: month,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<RudadAutofill> createElement() {
    return _RudadAutofillProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is RudadAutofillProvider &&
        other.reportType == reportType &&
        other.entityId == entityId &&
        other.year == year &&
        other.month == month;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, reportType.hashCode);
    hash = _SystemHash.combine(hash, entityId.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);
    hash = _SystemHash.combine(hash, month.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin RudadAutofillRef on AutoDisposeFutureProviderRef<RudadAutofill> {
  /// The parameter `reportType` of this provider.
  String get reportType;

  /// The parameter `entityId` of this provider.
  String? get entityId;

  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _RudadAutofillProviderElement
    extends AutoDisposeFutureProviderElement<RudadAutofill>
    with RudadAutofillRef {
  _RudadAutofillProviderElement(super.provider);

  @override
  String get reportType => (origin as RudadAutofillProvider).reportType;
  @override
  String? get entityId => (origin as RudadAutofillProvider).entityId;
  @override
  int get year => (origin as RudadAutofillProvider).year;
  @override
  int get month => (origin as RudadAutofillProvider).month;
}

String _$pocketReportsForMonthHash() =>
    r'38855d2e87f926775d0a86b349c7e15dcfb60442';

/// Every submitted pocket report for a month, for the Bazm rollup.
///
/// Copied from [pocketReportsForMonth].
@ProviderFor(pocketReportsForMonth)
const pocketReportsForMonthProvider = PocketReportsForMonthFamily();

/// Every submitted pocket report for a month, for the Bazm rollup.
///
/// Copied from [pocketReportsForMonth].
class PocketReportsForMonthFamily
    extends Family<AsyncValue<List<RudadReport>>> {
  /// Every submitted pocket report for a month, for the Bazm rollup.
  ///
  /// Copied from [pocketReportsForMonth].
  const PocketReportsForMonthFamily();

  /// Every submitted pocket report for a month, for the Bazm rollup.
  ///
  /// Copied from [pocketReportsForMonth].
  PocketReportsForMonthProvider call(
    int year,
    int month,
  ) {
    return PocketReportsForMonthProvider(
      year,
      month,
    );
  }

  @override
  PocketReportsForMonthProvider getProviderOverride(
    covariant PocketReportsForMonthProvider provider,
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
  String? get name => r'pocketReportsForMonthProvider';
}

/// Every submitted pocket report for a month, for the Bazm rollup.
///
/// Copied from [pocketReportsForMonth].
class PocketReportsForMonthProvider
    extends AutoDisposeFutureProvider<List<RudadReport>> {
  /// Every submitted pocket report for a month, for the Bazm rollup.
  ///
  /// Copied from [pocketReportsForMonth].
  PocketReportsForMonthProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => pocketReportsForMonth(
            ref as PocketReportsForMonthRef,
            year,
            month,
          ),
          from: pocketReportsForMonthProvider,
          name: r'pocketReportsForMonthProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$pocketReportsForMonthHash,
          dependencies: PocketReportsForMonthFamily._dependencies,
          allTransitiveDependencies:
              PocketReportsForMonthFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  PocketReportsForMonthProvider._internal(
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
    FutureOr<List<RudadReport>> Function(PocketReportsForMonthRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PocketReportsForMonthProvider._internal(
        (ref) => create(ref as PocketReportsForMonthRef),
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
  AutoDisposeFutureProviderElement<List<RudadReport>> createElement() {
    return _PocketReportsForMonthProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PocketReportsForMonthProvider &&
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

mixin PocketReportsForMonthRef
    on AutoDisposeFutureProviderRef<List<RudadReport>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _PocketReportsForMonthProviderElement
    extends AutoDisposeFutureProviderElement<List<RudadReport>>
    with PocketReportsForMonthRef {
  _PocketReportsForMonthProviderElement(super.provider);

  @override
  int get year => (origin as PocketReportsForMonthProvider).year;
  @override
  int get month => (origin as PocketReportsForMonthProvider).month;
}

String _$rudadNotifierHash() => r'41c37caa8f82ab307d4a9da2ed8fa40e84de3b9d';

/// Every Rudad the caller may see, unfiltered.
///
/// RLS decides the rows: an in-charge sees their own, the Bazm In-Charge sees
/// every pocket report, the Nazim sees all of them. Read by the Nazim's
/// overdue-Rudad section, which needs the whole set to work out who has NOT
/// filed.
///
/// Copied from [RudadNotifier].
@ProviderFor(RudadNotifier)
final rudadNotifierProvider =
    AutoDisposeAsyncNotifierProvider<RudadNotifier, List<RudadReport>>.internal(
  RudadNotifier.new,
  name: r'rudadNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$rudadNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$RudadNotifier = AutoDisposeAsyncNotifier<List<RudadReport>>;
String _$rudadActionsHash() => r'25018101346ffbe9f624fd839d0d1d204583b0ff';

/// See also [RudadActions].
@ProviderFor(RudadActions)
final rudadActionsProvider =
    AutoDisposeNotifierProvider<RudadActions, void>.internal(
  RudadActions.new,
  name: r'rudadActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$rudadActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$RudadActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
