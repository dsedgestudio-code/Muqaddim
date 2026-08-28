// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'budget_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$budgetsForMonthHash() => r'12d0d911cce636f82963929188050f0be214db94';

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

/// Budgets per circle / pocket / bazm — `99q_budgets.sql`.
///
/// Everything here READS the `budget_status` view and WRITES through RPCs.
/// The tables carry no insert or update policy at all, because setting a
/// ceiling and approving an extension each have to write an `audit_log` row in
/// the same transaction, and a client-side write cannot be made to do that.
///
/// Period-scoped, never paged: one month of budgets is at most one row per
/// circle plus one per pocket plus one — bounded by how big the organisation
/// IS, not by how long it has existed. See `core/paged.dart`.
/// Every budget for one month, with spend already rolled up.
///
/// RLS decides what comes back: the Nazim and Finance see all of them, an
/// In-Charge sees only their own.
///
/// Copied from [budgetsForMonth].
@ProviderFor(budgetsForMonth)
const budgetsForMonthProvider = BudgetsForMonthFamily();

/// Budgets per circle / pocket / bazm — `99q_budgets.sql`.
///
/// Everything here READS the `budget_status` view and WRITES through RPCs.
/// The tables carry no insert or update policy at all, because setting a
/// ceiling and approving an extension each have to write an `audit_log` row in
/// the same transaction, and a client-side write cannot be made to do that.
///
/// Period-scoped, never paged: one month of budgets is at most one row per
/// circle plus one per pocket plus one — bounded by how big the organisation
/// IS, not by how long it has existed. See `core/paged.dart`.
/// Every budget for one month, with spend already rolled up.
///
/// RLS decides what comes back: the Nazim and Finance see all of them, an
/// In-Charge sees only their own.
///
/// Copied from [budgetsForMonth].
class BudgetsForMonthFamily extends Family<AsyncValue<List<BudgetStatus>>> {
  /// Budgets per circle / pocket / bazm — `99q_budgets.sql`.
  ///
  /// Everything here READS the `budget_status` view and WRITES through RPCs.
  /// The tables carry no insert or update policy at all, because setting a
  /// ceiling and approving an extension each have to write an `audit_log` row in
  /// the same transaction, and a client-side write cannot be made to do that.
  ///
  /// Period-scoped, never paged: one month of budgets is at most one row per
  /// circle plus one per pocket plus one — bounded by how big the organisation
  /// IS, not by how long it has existed. See `core/paged.dart`.
  /// Every budget for one month, with spend already rolled up.
  ///
  /// RLS decides what comes back: the Nazim and Finance see all of them, an
  /// In-Charge sees only their own.
  ///
  /// Copied from [budgetsForMonth].
  const BudgetsForMonthFamily();

  /// Budgets per circle / pocket / bazm — `99q_budgets.sql`.
  ///
  /// Everything here READS the `budget_status` view and WRITES through RPCs.
  /// The tables carry no insert or update policy at all, because setting a
  /// ceiling and approving an extension each have to write an `audit_log` row in
  /// the same transaction, and a client-side write cannot be made to do that.
  ///
  /// Period-scoped, never paged: one month of budgets is at most one row per
  /// circle plus one per pocket plus one — bounded by how big the organisation
  /// IS, not by how long it has existed. See `core/paged.dart`.
  /// Every budget for one month, with spend already rolled up.
  ///
  /// RLS decides what comes back: the Nazim and Finance see all of them, an
  /// In-Charge sees only their own.
  ///
  /// Copied from [budgetsForMonth].
  BudgetsForMonthProvider call(
    int year,
    int month,
  ) {
    return BudgetsForMonthProvider(
      year,
      month,
    );
  }

  @override
  BudgetsForMonthProvider getProviderOverride(
    covariant BudgetsForMonthProvider provider,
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
  String? get name => r'budgetsForMonthProvider';
}

/// Budgets per circle / pocket / bazm — `99q_budgets.sql`.
///
/// Everything here READS the `budget_status` view and WRITES through RPCs.
/// The tables carry no insert or update policy at all, because setting a
/// ceiling and approving an extension each have to write an `audit_log` row in
/// the same transaction, and a client-side write cannot be made to do that.
///
/// Period-scoped, never paged: one month of budgets is at most one row per
/// circle plus one per pocket plus one — bounded by how big the organisation
/// IS, not by how long it has existed. See `core/paged.dart`.
/// Every budget for one month, with spend already rolled up.
///
/// RLS decides what comes back: the Nazim and Finance see all of them, an
/// In-Charge sees only their own.
///
/// Copied from [budgetsForMonth].
class BudgetsForMonthProvider
    extends AutoDisposeFutureProvider<List<BudgetStatus>> {
  /// Budgets per circle / pocket / bazm — `99q_budgets.sql`.
  ///
  /// Everything here READS the `budget_status` view and WRITES through RPCs.
  /// The tables carry no insert or update policy at all, because setting a
  /// ceiling and approving an extension each have to write an `audit_log` row in
  /// the same transaction, and a client-side write cannot be made to do that.
  ///
  /// Period-scoped, never paged: one month of budgets is at most one row per
  /// circle plus one per pocket plus one — bounded by how big the organisation
  /// IS, not by how long it has existed. See `core/paged.dart`.
  /// Every budget for one month, with spend already rolled up.
  ///
  /// RLS decides what comes back: the Nazim and Finance see all of them, an
  /// In-Charge sees only their own.
  ///
  /// Copied from [budgetsForMonth].
  BudgetsForMonthProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => budgetsForMonth(
            ref as BudgetsForMonthRef,
            year,
            month,
          ),
          from: budgetsForMonthProvider,
          name: r'budgetsForMonthProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$budgetsForMonthHash,
          dependencies: BudgetsForMonthFamily._dependencies,
          allTransitiveDependencies:
              BudgetsForMonthFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  BudgetsForMonthProvider._internal(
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
    FutureOr<List<BudgetStatus>> Function(BudgetsForMonthRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: BudgetsForMonthProvider._internal(
        (ref) => create(ref as BudgetsForMonthRef),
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
  AutoDisposeFutureProviderElement<List<BudgetStatus>> createElement() {
    return _BudgetsForMonthProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is BudgetsForMonthProvider &&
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

mixin BudgetsForMonthRef on AutoDisposeFutureProviderRef<List<BudgetStatus>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _BudgetsForMonthProviderElement
    extends AutoDisposeFutureProviderElement<List<BudgetStatus>>
    with BudgetsForMonthRef {
  _BudgetsForMonthProviderElement(super.provider);

  @override
  int get year => (origin as BudgetsForMonthProvider).year;
  @override
  int get month => (origin as BudgetsForMonthProvider).month;
}

String _$myBudgetHash() => r'aa6a31f84b5257f736ad36c66f370cfecae73f08';

/// The caller's OWN budget for a month, or null if the Nazim has not set one.
///
/// Reuses [budgetsForMonth] rather than issuing a second query — RLS has
/// already narrowed that list to what this person may see, so for an In-Charge
/// it is either empty or exactly their row.
///
/// Copied from [myBudget].
@ProviderFor(myBudget)
const myBudgetProvider = MyBudgetFamily();

/// The caller's OWN budget for a month, or null if the Nazim has not set one.
///
/// Reuses [budgetsForMonth] rather than issuing a second query — RLS has
/// already narrowed that list to what this person may see, so for an In-Charge
/// it is either empty or exactly their row.
///
/// Copied from [myBudget].
class MyBudgetFamily extends Family<AsyncValue<BudgetStatus?>> {
  /// The caller's OWN budget for a month, or null if the Nazim has not set one.
  ///
  /// Reuses [budgetsForMonth] rather than issuing a second query — RLS has
  /// already narrowed that list to what this person may see, so for an In-Charge
  /// it is either empty or exactly their row.
  ///
  /// Copied from [myBudget].
  const MyBudgetFamily();

  /// The caller's OWN budget for a month, or null if the Nazim has not set one.
  ///
  /// Reuses [budgetsForMonth] rather than issuing a second query — RLS has
  /// already narrowed that list to what this person may see, so for an In-Charge
  /// it is either empty or exactly their row.
  ///
  /// Copied from [myBudget].
  MyBudgetProvider call(
    int year,
    int month,
  ) {
    return MyBudgetProvider(
      year,
      month,
    );
  }

  @override
  MyBudgetProvider getProviderOverride(
    covariant MyBudgetProvider provider,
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
  String? get name => r'myBudgetProvider';
}

/// The caller's OWN budget for a month, or null if the Nazim has not set one.
///
/// Reuses [budgetsForMonth] rather than issuing a second query — RLS has
/// already narrowed that list to what this person may see, so for an In-Charge
/// it is either empty or exactly their row.
///
/// Copied from [myBudget].
class MyBudgetProvider extends AutoDisposeFutureProvider<BudgetStatus?> {
  /// The caller's OWN budget for a month, or null if the Nazim has not set one.
  ///
  /// Reuses [budgetsForMonth] rather than issuing a second query — RLS has
  /// already narrowed that list to what this person may see, so for an In-Charge
  /// it is either empty or exactly their row.
  ///
  /// Copied from [myBudget].
  MyBudgetProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => myBudget(
            ref as MyBudgetRef,
            year,
            month,
          ),
          from: myBudgetProvider,
          name: r'myBudgetProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$myBudgetHash,
          dependencies: MyBudgetFamily._dependencies,
          allTransitiveDependencies: MyBudgetFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  MyBudgetProvider._internal(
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
    FutureOr<BudgetStatus?> Function(MyBudgetRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MyBudgetProvider._internal(
        (ref) => create(ref as MyBudgetRef),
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
  AutoDisposeFutureProviderElement<BudgetStatus?> createElement() {
    return _MyBudgetProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MyBudgetProvider &&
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

mixin MyBudgetRef on AutoDisposeFutureProviderRef<BudgetStatus?> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _MyBudgetProviderElement
    extends AutoDisposeFutureProviderElement<BudgetStatus?> with MyBudgetRef {
  _MyBudgetProviderElement(super.provider);

  @override
  int get year => (origin as MyBudgetProvider).year;
  @override
  int get month => (origin as MyBudgetProvider).month;
}

String _$budgetExtensionsHash() => r'aa898385609042304f432b8ea86c0391019a4720';

/// Extension requests. Pending first — they are the ones that need a decision.
///
/// Copied from [budgetExtensions].
@ProviderFor(budgetExtensions)
final budgetExtensionsProvider =
    AutoDisposeFutureProvider<List<BudgetExtensionRequest>>.internal(
  budgetExtensions,
  name: r'budgetExtensionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$budgetExtensionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef BudgetExtensionsRef
    = AutoDisposeFutureProviderRef<List<BudgetExtensionRequest>>;
String _$pendingBudgetExtensionsHash() =>
    r'1aa3681fb144dd7da0023b957040800a0b4cfda7';

/// Just the ones awaiting a decision — for the Nazim's badge and banner.
///
/// Copied from [pendingBudgetExtensions].
@ProviderFor(pendingBudgetExtensions)
final pendingBudgetExtensionsProvider =
    AutoDisposeFutureProvider<List<BudgetExtensionRequest>>.internal(
  pendingBudgetExtensions,
  name: r'pendingBudgetExtensionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pendingBudgetExtensionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PendingBudgetExtensionsRef
    = AutoDisposeFutureProviderRef<List<BudgetExtensionRequest>>;
String _$budgetActionsHash() => r'621098d4e43a62161c50d043d0937005d08dbb44';

/// See also [BudgetActions].
@ProviderFor(BudgetActions)
final budgetActionsProvider =
    AutoDisposeNotifierProvider<BudgetActions, void>.internal(
  BudgetActions.new,
  name: r'budgetActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$budgetActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$BudgetActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
