// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'circle_ledger_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$circleLedgerHash() => r'4a3ac27e5434abb1c5d73c1d3cf7b740fc630cda';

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

/// One period's ledger, biggest contributor first.
///
/// `month == null` means the whole year. The view stores one row per circle
/// per month, so a year is at most 12 × (circles + 1) rows — small enough that
/// folding them in Dart beats twelve round trips or a second view.
///
/// Copied from [circleLedger].
@ProviderFor(circleLedger)
const circleLedgerProvider = CircleLedgerFamily();

/// One period's ledger, biggest contributor first.
///
/// `month == null` means the whole year. The view stores one row per circle
/// per month, so a year is at most 12 × (circles + 1) rows — small enough that
/// folding them in Dart beats twelve round trips or a second view.
///
/// Copied from [circleLedger].
class CircleLedgerFamily extends Family<AsyncValue<List<CircleLedgerRow>>> {
  /// One period's ledger, biggest contributor first.
  ///
  /// `month == null` means the whole year. The view stores one row per circle
  /// per month, so a year is at most 12 × (circles + 1) rows — small enough that
  /// folding them in Dart beats twelve round trips or a second view.
  ///
  /// Copied from [circleLedger].
  const CircleLedgerFamily();

  /// One period's ledger, biggest contributor first.
  ///
  /// `month == null` means the whole year. The view stores one row per circle
  /// per month, so a year is at most 12 × (circles + 1) rows — small enough that
  /// folding them in Dart beats twelve round trips or a second view.
  ///
  /// Copied from [circleLedger].
  CircleLedgerProvider call(
    int year,
    int? month,
  ) {
    return CircleLedgerProvider(
      year,
      month,
    );
  }

  @override
  CircleLedgerProvider getProviderOverride(
    covariant CircleLedgerProvider provider,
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
  String? get name => r'circleLedgerProvider';
}

/// One period's ledger, biggest contributor first.
///
/// `month == null` means the whole year. The view stores one row per circle
/// per month, so a year is at most 12 × (circles + 1) rows — small enough that
/// folding them in Dart beats twelve round trips or a second view.
///
/// Copied from [circleLedger].
class CircleLedgerProvider
    extends AutoDisposeFutureProvider<List<CircleLedgerRow>> {
  /// One period's ledger, biggest contributor first.
  ///
  /// `month == null` means the whole year. The view stores one row per circle
  /// per month, so a year is at most 12 × (circles + 1) rows — small enough that
  /// folding them in Dart beats twelve round trips or a second view.
  ///
  /// Copied from [circleLedger].
  CircleLedgerProvider(
    int year,
    int? month,
  ) : this._internal(
          (ref) => circleLedger(
            ref as CircleLedgerRef,
            year,
            month,
          ),
          from: circleLedgerProvider,
          name: r'circleLedgerProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$circleLedgerHash,
          dependencies: CircleLedgerFamily._dependencies,
          allTransitiveDependencies:
              CircleLedgerFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  CircleLedgerProvider._internal(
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
  final int? month;

  @override
  Override overrideWith(
    FutureOr<List<CircleLedgerRow>> Function(CircleLedgerRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: CircleLedgerProvider._internal(
        (ref) => create(ref as CircleLedgerRef),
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
  AutoDisposeFutureProviderElement<List<CircleLedgerRow>> createElement() {
    return _CircleLedgerProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CircleLedgerProvider &&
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

mixin CircleLedgerRef on AutoDisposeFutureProviderRef<List<CircleLedgerRow>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int? get month;
}

class _CircleLedgerProviderElement
    extends AutoDisposeFutureProviderElement<List<CircleLedgerRow>>
    with CircleLedgerRef {
  _CircleLedgerProviderElement(super.provider);

  @override
  int get year => (origin as CircleLedgerProvider).year;
  @override
  int? get month => (origin as CircleLedgerProvider).month;
}

String _$categoryTotalsHash() => r'7a621ee4098b5f5d63fcf9b1371f49574ffcd430';

/// Spend per category for one month, biggest first.
///
/// Reads `expense_category_totals` (99f:168), which has existed since the
/// month-close patch and which nothing in the app has ever selected from. It
/// is the only place that unpacks a SPLIT expense correctly: a split row is
/// excluded from the parent table and its lines counted individually, so a
/// client-side `groupBy(category)` over `expenses` would attribute the whole
/// amount to the parent's category and quietly overstate it.
///
/// Copied from [categoryTotals].
@ProviderFor(categoryTotals)
const categoryTotalsProvider = CategoryTotalsFamily();

/// Spend per category for one month, biggest first.
///
/// Reads `expense_category_totals` (99f:168), which has existed since the
/// month-close patch and which nothing in the app has ever selected from. It
/// is the only place that unpacks a SPLIT expense correctly: a split row is
/// excluded from the parent table and its lines counted individually, so a
/// client-side `groupBy(category)` over `expenses` would attribute the whole
/// amount to the parent's category and quietly overstate it.
///
/// Copied from [categoryTotals].
class CategoryTotalsFamily
    extends Family<AsyncValue<List<({String category, double total})>>> {
  /// Spend per category for one month, biggest first.
  ///
  /// Reads `expense_category_totals` (99f:168), which has existed since the
  /// month-close patch and which nothing in the app has ever selected from. It
  /// is the only place that unpacks a SPLIT expense correctly: a split row is
  /// excluded from the parent table and its lines counted individually, so a
  /// client-side `groupBy(category)` over `expenses` would attribute the whole
  /// amount to the parent's category and quietly overstate it.
  ///
  /// Copied from [categoryTotals].
  const CategoryTotalsFamily();

  /// Spend per category for one month, biggest first.
  ///
  /// Reads `expense_category_totals` (99f:168), which has existed since the
  /// month-close patch and which nothing in the app has ever selected from. It
  /// is the only place that unpacks a SPLIT expense correctly: a split row is
  /// excluded from the parent table and its lines counted individually, so a
  /// client-side `groupBy(category)` over `expenses` would attribute the whole
  /// amount to the parent's category and quietly overstate it.
  ///
  /// Copied from [categoryTotals].
  CategoryTotalsProvider call(
    int year,
    int month,
  ) {
    return CategoryTotalsProvider(
      year,
      month,
    );
  }

  @override
  CategoryTotalsProvider getProviderOverride(
    covariant CategoryTotalsProvider provider,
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
  String? get name => r'categoryTotalsProvider';
}

/// Spend per category for one month, biggest first.
///
/// Reads `expense_category_totals` (99f:168), which has existed since the
/// month-close patch and which nothing in the app has ever selected from. It
/// is the only place that unpacks a SPLIT expense correctly: a split row is
/// excluded from the parent table and its lines counted individually, so a
/// client-side `groupBy(category)` over `expenses` would attribute the whole
/// amount to the parent's category and quietly overstate it.
///
/// Copied from [categoryTotals].
class CategoryTotalsProvider
    extends AutoDisposeFutureProvider<List<({String category, double total})>> {
  /// Spend per category for one month, biggest first.
  ///
  /// Reads `expense_category_totals` (99f:168), which has existed since the
  /// month-close patch and which nothing in the app has ever selected from. It
  /// is the only place that unpacks a SPLIT expense correctly: a split row is
  /// excluded from the parent table and its lines counted individually, so a
  /// client-side `groupBy(category)` over `expenses` would attribute the whole
  /// amount to the parent's category and quietly overstate it.
  ///
  /// Copied from [categoryTotals].
  CategoryTotalsProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => categoryTotals(
            ref as CategoryTotalsRef,
            year,
            month,
          ),
          from: categoryTotalsProvider,
          name: r'categoryTotalsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$categoryTotalsHash,
          dependencies: CategoryTotalsFamily._dependencies,
          allTransitiveDependencies:
              CategoryTotalsFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  CategoryTotalsProvider._internal(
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
    FutureOr<List<({String category, double total})>> Function(
            CategoryTotalsRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: CategoryTotalsProvider._internal(
        (ref) => create(ref as CategoryTotalsRef),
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
  AutoDisposeFutureProviderElement<List<({String category, double total})>>
      createElement() {
    return _CategoryTotalsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CategoryTotalsProvider &&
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

mixin CategoryTotalsRef
    on AutoDisposeFutureProviderRef<List<({String category, double total})>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _CategoryTotalsProviderElement extends AutoDisposeFutureProviderElement<
    List<({String category, double total})>> with CategoryTotalsRef {
  _CategoryTotalsProviderElement(super.provider);

  @override
  int get year => (origin as CategoryTotalsProvider).year;
  @override
  int get month => (origin as CategoryTotalsProvider).month;
}

String _$muaweinYearHash() => r'092328a5f2a2de5a5de344459fc2104a7555a2e6';

/// One muawein's Aanat across a whole year — the twelve-month picture the
/// month-at-a-time collection screen cannot show.
///
/// Returns month → amount. A month with no row is a gap, and the gap is the
/// point: this is the screen used to chase collection, so what is missing
/// matters more than what is present.
///
/// Copied from [muaweinYear].
@ProviderFor(muaweinYear)
const muaweinYearProvider = MuaweinYearFamily();

/// One muawein's Aanat across a whole year — the twelve-month picture the
/// month-at-a-time collection screen cannot show.
///
/// Returns month → amount. A month with no row is a gap, and the gap is the
/// point: this is the screen used to chase collection, so what is missing
/// matters more than what is present.
///
/// Copied from [muaweinYear].
class MuaweinYearFamily extends Family<AsyncValue<Map<int, double>>> {
  /// One muawein's Aanat across a whole year — the twelve-month picture the
  /// month-at-a-time collection screen cannot show.
  ///
  /// Returns month → amount. A month with no row is a gap, and the gap is the
  /// point: this is the screen used to chase collection, so what is missing
  /// matters more than what is present.
  ///
  /// Copied from [muaweinYear].
  const MuaweinYearFamily();

  /// One muawein's Aanat across a whole year — the twelve-month picture the
  /// month-at-a-time collection screen cannot show.
  ///
  /// Returns month → amount. A month with no row is a gap, and the gap is the
  /// point: this is the screen used to chase collection, so what is missing
  /// matters more than what is present.
  ///
  /// Copied from [muaweinYear].
  MuaweinYearProvider call(
    String muaweinId,
    int year,
  ) {
    return MuaweinYearProvider(
      muaweinId,
      year,
    );
  }

  @override
  MuaweinYearProvider getProviderOverride(
    covariant MuaweinYearProvider provider,
  ) {
    return call(
      provider.muaweinId,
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
  String? get name => r'muaweinYearProvider';
}

/// One muawein's Aanat across a whole year — the twelve-month picture the
/// month-at-a-time collection screen cannot show.
///
/// Returns month → amount. A month with no row is a gap, and the gap is the
/// point: this is the screen used to chase collection, so what is missing
/// matters more than what is present.
///
/// Copied from [muaweinYear].
class MuaweinYearProvider extends AutoDisposeFutureProvider<Map<int, double>> {
  /// One muawein's Aanat across a whole year — the twelve-month picture the
  /// month-at-a-time collection screen cannot show.
  ///
  /// Returns month → amount. A month with no row is a gap, and the gap is the
  /// point: this is the screen used to chase collection, so what is missing
  /// matters more than what is present.
  ///
  /// Copied from [muaweinYear].
  MuaweinYearProvider(
    String muaweinId,
    int year,
  ) : this._internal(
          (ref) => muaweinYear(
            ref as MuaweinYearRef,
            muaweinId,
            year,
          ),
          from: muaweinYearProvider,
          name: r'muaweinYearProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$muaweinYearHash,
          dependencies: MuaweinYearFamily._dependencies,
          allTransitiveDependencies:
              MuaweinYearFamily._allTransitiveDependencies,
          muaweinId: muaweinId,
          year: year,
        );

  MuaweinYearProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.muaweinId,
    required this.year,
  }) : super.internal();

  final String muaweinId;
  final int year;

  @override
  Override overrideWith(
    FutureOr<Map<int, double>> Function(MuaweinYearRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MuaweinYearProvider._internal(
        (ref) => create(ref as MuaweinYearRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        muaweinId: muaweinId,
        year: year,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Map<int, double>> createElement() {
    return _MuaweinYearProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MuaweinYearProvider &&
        other.muaweinId == muaweinId &&
        other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, muaweinId.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MuaweinYearRef on AutoDisposeFutureProviderRef<Map<int, double>> {
  /// The parameter `muaweinId` of this provider.
  String get muaweinId;

  /// The parameter `year` of this provider.
  int get year;
}

class _MuaweinYearProviderElement
    extends AutoDisposeFutureProviderElement<Map<int, double>>
    with MuaweinYearRef {
  _MuaweinYearProviderElement(super.provider);

  @override
  String get muaweinId => (origin as MuaweinYearProvider).muaweinId;
  @override
  int get year => (origin as MuaweinYearProvider).year;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
