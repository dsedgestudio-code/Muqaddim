// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'collection_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$muawineenHash() => r'e4544969cb0e4a4425e4fc97a1820dbea079ce58';

/// Active Muawineen, ordered so the grouped list falls out without re-sorting.
///
/// Copied from [muawineen].
@ProviderFor(muawineen)
final muawineenProvider = AutoDisposeFutureProvider<List<Muawein>>.internal(
  muawineen,
  name: r'muawineenProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$muawineenHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MuawineenRef = AutoDisposeFutureProviderRef<List<Muawein>>;
String _$allMuawineenHash() => r'effa6c84fef39fe376f5c27f0ed83c20cbd8221d';

/// Every Muawein including retired ones, for the manage screen.
///
/// Copied from [allMuawineen].
@ProviderFor(allMuawineen)
final allMuawineenProvider = AutoDisposeFutureProvider<List<Muawein>>.internal(
  allMuawineen,
  name: r'allMuawineenProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$allMuawineenHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AllMuawineenRef = AutoDisposeFutureProviderRef<List<Muawein>>;
String _$financeMembersHash() => r'03d286245b6715c3c18dce9a004cd833fde9d5f1';

/// See also [financeMembers].
@ProviderFor(financeMembers)
final financeMembersProvider =
    AutoDisposeFutureProvider<List<FinanceMember>>.internal(
  financeMembers,
  name: r'financeMembersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$financeMembersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FinanceMembersRef = AutoDisposeFutureProviderRef<List<FinanceMember>>;
String _$allFinanceMembersHash() => r'ecbaba2ebd7ef9d2f0c48032c78ecb6f9cd73d69';

/// See also [allFinanceMembers].
@ProviderFor(allFinanceMembers)
final allFinanceMembersProvider =
    AutoDisposeFutureProvider<List<FinanceMember>>.internal(
  allFinanceMembers,
  name: r'allFinanceMembersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$allFinanceMembersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AllFinanceMembersRef
    = AutoDisposeFutureProviderRef<List<FinanceMember>>;
String _$aanatForMonthHash() => r'96219ed0a156b70b99bd995a4b8a78c2a29d1ad9';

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

/// One month's Aanat, keyed by Muawein so a row lookup is O(1) rather than a
/// scan per name — the grouped list does one lookup per person on every build.
///
/// Copied from [aanatForMonth].
@ProviderFor(aanatForMonth)
const aanatForMonthProvider = AanatForMonthFamily();

/// One month's Aanat, keyed by Muawein so a row lookup is O(1) rather than a
/// scan per name — the grouped list does one lookup per person on every build.
///
/// Copied from [aanatForMonth].
class AanatForMonthFamily extends Family<AsyncValue<Map<String, AanatEntry>>> {
  /// One month's Aanat, keyed by Muawein so a row lookup is O(1) rather than a
  /// scan per name — the grouped list does one lookup per person on every build.
  ///
  /// Copied from [aanatForMonth].
  const AanatForMonthFamily();

  /// One month's Aanat, keyed by Muawein so a row lookup is O(1) rather than a
  /// scan per name — the grouped list does one lookup per person on every build.
  ///
  /// Copied from [aanatForMonth].
  AanatForMonthProvider call(
    int year,
    int month,
  ) {
    return AanatForMonthProvider(
      year,
      month,
    );
  }

  @override
  AanatForMonthProvider getProviderOverride(
    covariant AanatForMonthProvider provider,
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
  String? get name => r'aanatForMonthProvider';
}

/// One month's Aanat, keyed by Muawein so a row lookup is O(1) rather than a
/// scan per name — the grouped list does one lookup per person on every build.
///
/// Copied from [aanatForMonth].
class AanatForMonthProvider
    extends AutoDisposeFutureProvider<Map<String, AanatEntry>> {
  /// One month's Aanat, keyed by Muawein so a row lookup is O(1) rather than a
  /// scan per name — the grouped list does one lookup per person on every build.
  ///
  /// Copied from [aanatForMonth].
  AanatForMonthProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => aanatForMonth(
            ref as AanatForMonthRef,
            year,
            month,
          ),
          from: aanatForMonthProvider,
          name: r'aanatForMonthProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$aanatForMonthHash,
          dependencies: AanatForMonthFamily._dependencies,
          allTransitiveDependencies:
              AanatForMonthFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  AanatForMonthProvider._internal(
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
    FutureOr<Map<String, AanatEntry>> Function(AanatForMonthRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: AanatForMonthProvider._internal(
        (ref) => create(ref as AanatForMonthRef),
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
  AutoDisposeFutureProviderElement<Map<String, AanatEntry>> createElement() {
    return _AanatForMonthProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is AanatForMonthProvider &&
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

mixin AanatForMonthRef
    on AutoDisposeFutureProviderRef<Map<String, AanatEntry>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _AanatForMonthProviderElement
    extends AutoDisposeFutureProviderElement<Map<String, AanatEntry>>
    with AanatForMonthRef {
  _AanatForMonthProviderElement(super.provider);

  @override
  int get year => (origin as AanatForMonthProvider).year;
  @override
  int get month => (origin as AanatForMonthProvider).month;
}

String _$fundForMonthHash() => r'4dee63327c4b4aa92b383c3c64f4a7bcf9e331d5';

/// See also [fundForMonth].
@ProviderFor(fundForMonth)
const fundForMonthProvider = FundForMonthFamily();

/// See also [fundForMonth].
class FundForMonthFamily extends Family<AsyncValue<List<FundEntry>>> {
  /// See also [fundForMonth].
  const FundForMonthFamily();

  /// See also [fundForMonth].
  FundForMonthProvider call(
    int year,
    int month,
  ) {
    return FundForMonthProvider(
      year,
      month,
    );
  }

  @override
  FundForMonthProvider getProviderOverride(
    covariant FundForMonthProvider provider,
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
  String? get name => r'fundForMonthProvider';
}

/// See also [fundForMonth].
class FundForMonthProvider extends AutoDisposeFutureProvider<List<FundEntry>> {
  /// See also [fundForMonth].
  FundForMonthProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => fundForMonth(
            ref as FundForMonthRef,
            year,
            month,
          ),
          from: fundForMonthProvider,
          name: r'fundForMonthProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$fundForMonthHash,
          dependencies: FundForMonthFamily._dependencies,
          allTransitiveDependencies:
              FundForMonthFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  FundForMonthProvider._internal(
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
    FutureOr<List<FundEntry>> Function(FundForMonthRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: FundForMonthProvider._internal(
        (ref) => create(ref as FundForMonthRef),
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
  AutoDisposeFutureProviderElement<List<FundEntry>> createElement() {
    return _FundForMonthProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is FundForMonthProvider &&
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

mixin FundForMonthRef on AutoDisposeFutureProviderRef<List<FundEntry>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _FundForMonthProviderElement
    extends AutoDisposeFutureProviderElement<List<FundEntry>>
    with FundForMonthRef {
  _FundForMonthProviderElement(super.provider);

  @override
  int get year => (origin as FundForMonthProvider).year;
  @override
  int get month => (origin as FundForMonthProvider).month;
}

String _$zaatiForYearHash() => r'02f1414849238f4ff4f193d111e265017b409067';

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
///
/// Copied from [zaatiForYear].
@ProviderFor(zaatiForYear)
const zaatiForYearProvider = ZaatiForYearFamily();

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
///
/// Copied from [zaatiForYear].
class ZaatiForYearFamily extends Family<AsyncValue<ZaatiYear>> {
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
  ///
  /// Copied from [zaatiForYear].
  const ZaatiForYearFamily();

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
  ///
  /// Copied from [zaatiForYear].
  ZaatiForYearProvider call(
    int year,
  ) {
    return ZaatiForYearProvider(
      year,
    );
  }

  @override
  ZaatiForYearProvider getProviderOverride(
    covariant ZaatiForYearProvider provider,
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
  String? get name => r'zaatiForYearProvider';
}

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
///
/// Copied from [zaatiForYear].
class ZaatiForYearProvider extends AutoDisposeFutureProvider<ZaatiYear> {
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
  ///
  /// Copied from [zaatiForYear].
  ZaatiForYearProvider(
    int year,
  ) : this._internal(
          (ref) => zaatiForYear(
            ref as ZaatiForYearRef,
            year,
          ),
          from: zaatiForYearProvider,
          name: r'zaatiForYearProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$zaatiForYearHash,
          dependencies: ZaatiForYearFamily._dependencies,
          allTransitiveDependencies:
              ZaatiForYearFamily._allTransitiveDependencies,
          year: year,
        );

  ZaatiForYearProvider._internal(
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
    FutureOr<ZaatiYear> Function(ZaatiForYearRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ZaatiForYearProvider._internal(
        (ref) => create(ref as ZaatiForYearRef),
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
  AutoDisposeFutureProviderElement<ZaatiYear> createElement() {
    return _ZaatiForYearProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ZaatiForYearProvider && other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ZaatiForYearRef on AutoDisposeFutureProviderRef<ZaatiYear> {
  /// The parameter `year` of this provider.
  int get year;
}

class _ZaatiForYearProviderElement
    extends AutoDisposeFutureProviderElement<ZaatiYear> with ZaatiForYearRef {
  _ZaatiForYearProviderElement(super.provider);

  @override
  int get year => (origin as ZaatiForYearProvider).year;
}

String _$causeEntriesHash() => r'12954ad00d854f898f69be8e01e4540ae652bfba';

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
///
/// Copied from [causeEntries].
@ProviderFor(causeEntries)
const causeEntriesProvider = CauseEntriesFamily();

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
///
/// Copied from [causeEntries].
class CauseEntriesFamily extends Family<AsyncValue<List<CauseEntry>>> {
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
  ///
  /// Copied from [causeEntries].
  const CauseEntriesFamily();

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
  ///
  /// Copied from [causeEntries].
  CauseEntriesProvider call(
    String causeId,
  ) {
    return CauseEntriesProvider(
      causeId,
    );
  }

  @override
  CauseEntriesProvider getProviderOverride(
    covariant CauseEntriesProvider provider,
  ) {
    return call(
      provider.causeId,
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
  String? get name => r'causeEntriesProvider';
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
///
/// Copied from [causeEntries].
class CauseEntriesProvider extends AutoDisposeFutureProvider<List<CauseEntry>> {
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
  ///
  /// Copied from [causeEntries].
  CauseEntriesProvider(
    String causeId,
  ) : this._internal(
          (ref) => causeEntries(
            ref as CauseEntriesRef,
            causeId,
          ),
          from: causeEntriesProvider,
          name: r'causeEntriesProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$causeEntriesHash,
          dependencies: CauseEntriesFamily._dependencies,
          allTransitiveDependencies:
              CauseEntriesFamily._allTransitiveDependencies,
          causeId: causeId,
        );

  CauseEntriesProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.causeId,
  }) : super.internal();

  final String causeId;

  @override
  Override overrideWith(
    FutureOr<List<CauseEntry>> Function(CauseEntriesRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: CauseEntriesProvider._internal(
        (ref) => create(ref as CauseEntriesRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        causeId: causeId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<CauseEntry>> createElement() {
    return _CauseEntriesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CauseEntriesProvider && other.causeId == causeId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, causeId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin CauseEntriesRef on AutoDisposeFutureProviderRef<List<CauseEntry>> {
  /// The parameter `causeId` of this provider.
  String get causeId;
}

class _CauseEntriesProviderElement
    extends AutoDisposeFutureProviderElement<List<CauseEntry>>
    with CauseEntriesRef {
  _CauseEntriesProviderElement(super.provider);

  @override
  String get causeId => (origin as CauseEntriesProvider).causeId;
}

String _$collectionActionsHash() => r'5bd9c13b69f730cbf7a502a41b7b3e01d2a1d8ac';

/// See also [CollectionActions].
@ProviderFor(CollectionActions)
final collectionActionsProvider =
    AutoDisposeNotifierProvider<CollectionActions, void>.internal(
  CollectionActions.new,
  name: r'collectionActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$collectionActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$CollectionActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
