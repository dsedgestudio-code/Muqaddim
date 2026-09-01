// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'expense_admin_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$expenseCategoriesHash() => r'd687f39ad709c2ad12020fff4ea49d02cfd3e2b3';

/// The Finance side of expenses: reviewing, correcting, flagging, and logging
/// Finance's own entries.
///
/// What Finance can reach is decided entirely by `exp_select_finance` — every
/// source EXCEPT unsubmitted pocket rows. So nothing here filters by source to
/// enforce a rule; the filters below are the user's, not the policy's.
///
/// `exp_update_scoped` lets Finance edit any row it can see, which is wider
/// than the other roles get and is the point of the job: "reviews expense
/// entries, adds missing descriptions, flags unusual entries for Nazim".
/// Categories, from the seeded `expense_categories` table.
///
/// A table rather than a Dart list because the Nazim can add and retire them,
/// and because the monthly report groups outflow by category — a hardcoded list
/// would drift from what is actually on the rows.
///
/// Copied from [expenseCategories].
@ProviderFor(expenseCategories)
final expenseCategoriesProvider =
    AutoDisposeFutureProvider<List<String>>.internal(
  expenseCategories,
  name: r'expenseCategoriesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$expenseCategoriesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ExpenseCategoriesRef = AutoDisposeFutureProviderRef<List<String>>;
String _$expensesForPeriodHash() => r'3a43efea47c074e3dc52eb839211aec85abf51da';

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

/// Expenses for one accounting period.
///
/// Filtered on `month`/`year`, not on `expense_date` — an expense incurred in
/// December and recorded in January belongs to December's books, and the two
/// columns exist precisely so they can differ.
///
/// Copied from [expensesForPeriod].
@ProviderFor(expensesForPeriod)
const expensesForPeriodProvider = ExpensesForPeriodFamily();

/// Expenses for one accounting period.
///
/// Filtered on `month`/`year`, not on `expense_date` — an expense incurred in
/// December and recorded in January belongs to December's books, and the two
/// columns exist precisely so they can differ.
///
/// Copied from [expensesForPeriod].
class ExpensesForPeriodFamily extends Family<AsyncValue<List<Expense>>> {
  /// Expenses for one accounting period.
  ///
  /// Filtered on `month`/`year`, not on `expense_date` — an expense incurred in
  /// December and recorded in January belongs to December's books, and the two
  /// columns exist precisely so they can differ.
  ///
  /// Copied from [expensesForPeriod].
  const ExpensesForPeriodFamily();

  /// Expenses for one accounting period.
  ///
  /// Filtered on `month`/`year`, not on `expense_date` — an expense incurred in
  /// December and recorded in January belongs to December's books, and the two
  /// columns exist precisely so they can differ.
  ///
  /// Copied from [expensesForPeriod].
  ExpensesForPeriodProvider call(
    int year,
    int month,
  ) {
    return ExpensesForPeriodProvider(
      year,
      month,
    );
  }

  @override
  ExpensesForPeriodProvider getProviderOverride(
    covariant ExpensesForPeriodProvider provider,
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
  String? get name => r'expensesForPeriodProvider';
}

/// Expenses for one accounting period.
///
/// Filtered on `month`/`year`, not on `expense_date` — an expense incurred in
/// December and recorded in January belongs to December's books, and the two
/// columns exist precisely so they can differ.
///
/// Copied from [expensesForPeriod].
class ExpensesForPeriodProvider
    extends AutoDisposeFutureProvider<List<Expense>> {
  /// Expenses for one accounting period.
  ///
  /// Filtered on `month`/`year`, not on `expense_date` — an expense incurred in
  /// December and recorded in January belongs to December's books, and the two
  /// columns exist precisely so they can differ.
  ///
  /// Copied from [expensesForPeriod].
  ExpensesForPeriodProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => expensesForPeriod(
            ref as ExpensesForPeriodRef,
            year,
            month,
          ),
          from: expensesForPeriodProvider,
          name: r'expensesForPeriodProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$expensesForPeriodHash,
          dependencies: ExpensesForPeriodFamily._dependencies,
          allTransitiveDependencies:
              ExpensesForPeriodFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  ExpensesForPeriodProvider._internal(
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
    FutureOr<List<Expense>> Function(ExpensesForPeriodRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ExpensesForPeriodProvider._internal(
        (ref) => create(ref as ExpensesForPeriodRef),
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
  AutoDisposeFutureProviderElement<List<Expense>> createElement() {
    return _ExpensesForPeriodProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ExpensesForPeriodProvider &&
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

mixin ExpensesForPeriodRef on AutoDisposeFutureProviderRef<List<Expense>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _ExpensesForPeriodProviderElement
    extends AutoDisposeFutureProviderElement<List<Expense>>
    with ExpensesForPeriodRef {
  _ExpensesForPeriodProviderElement(super.provider);

  @override
  int get year => (origin as ExpensesForPeriodProvider).year;
  @override
  int get month => (origin as ExpensesForPeriodProvider).month;
}

String _$expenseByIdHash() => r'6f992a4aac30a85c92e4500fc78e7936baadeed6';

/// One expense, for its detail screen.
///
/// Fetched by id rather than handed down through GoRouter's `extra`, so the
/// screen survives a deep link and a process restart — `extra` does not.
///
/// Same FK hint as above, for the same reason: `expenses` has two foreign keys
/// to `profiles` and a bare embed makes PostgREST reject the WHOLE request.
/// The Bazm reviewer's NAME is deliberately not embedded — a second
/// `profiles!expenses_reviewed_by_bazm_fkey` would double the join cost of a
/// single-row read to display a name the detail screen states as a role
/// ("Reviewed by the Bazm In-Charge"), which is the fact that carries the
/// accountability. `maybeSingle`, not `single`: a deleted expense must render
/// "not found", not throw.
///
/// Copied from [expenseById].
@ProviderFor(expenseById)
const expenseByIdProvider = ExpenseByIdFamily();

/// One expense, for its detail screen.
///
/// Fetched by id rather than handed down through GoRouter's `extra`, so the
/// screen survives a deep link and a process restart — `extra` does not.
///
/// Same FK hint as above, for the same reason: `expenses` has two foreign keys
/// to `profiles` and a bare embed makes PostgREST reject the WHOLE request.
/// The Bazm reviewer's NAME is deliberately not embedded — a second
/// `profiles!expenses_reviewed_by_bazm_fkey` would double the join cost of a
/// single-row read to display a name the detail screen states as a role
/// ("Reviewed by the Bazm In-Charge"), which is the fact that carries the
/// accountability. `maybeSingle`, not `single`: a deleted expense must render
/// "not found", not throw.
///
/// Copied from [expenseById].
class ExpenseByIdFamily extends Family<AsyncValue<Expense?>> {
  /// One expense, for its detail screen.
  ///
  /// Fetched by id rather than handed down through GoRouter's `extra`, so the
  /// screen survives a deep link and a process restart — `extra` does not.
  ///
  /// Same FK hint as above, for the same reason: `expenses` has two foreign keys
  /// to `profiles` and a bare embed makes PostgREST reject the WHOLE request.
  /// The Bazm reviewer's NAME is deliberately not embedded — a second
  /// `profiles!expenses_reviewed_by_bazm_fkey` would double the join cost of a
  /// single-row read to display a name the detail screen states as a role
  /// ("Reviewed by the Bazm In-Charge"), which is the fact that carries the
  /// accountability. `maybeSingle`, not `single`: a deleted expense must render
  /// "not found", not throw.
  ///
  /// Copied from [expenseById].
  const ExpenseByIdFamily();

  /// One expense, for its detail screen.
  ///
  /// Fetched by id rather than handed down through GoRouter's `extra`, so the
  /// screen survives a deep link and a process restart — `extra` does not.
  ///
  /// Same FK hint as above, for the same reason: `expenses` has two foreign keys
  /// to `profiles` and a bare embed makes PostgREST reject the WHOLE request.
  /// The Bazm reviewer's NAME is deliberately not embedded — a second
  /// `profiles!expenses_reviewed_by_bazm_fkey` would double the join cost of a
  /// single-row read to display a name the detail screen states as a role
  /// ("Reviewed by the Bazm In-Charge"), which is the fact that carries the
  /// accountability. `maybeSingle`, not `single`: a deleted expense must render
  /// "not found", not throw.
  ///
  /// Copied from [expenseById].
  ExpenseByIdProvider call(
    String id,
  ) {
    return ExpenseByIdProvider(
      id,
    );
  }

  @override
  ExpenseByIdProvider getProviderOverride(
    covariant ExpenseByIdProvider provider,
  ) {
    return call(
      provider.id,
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
  String? get name => r'expenseByIdProvider';
}

/// One expense, for its detail screen.
///
/// Fetched by id rather than handed down through GoRouter's `extra`, so the
/// screen survives a deep link and a process restart — `extra` does not.
///
/// Same FK hint as above, for the same reason: `expenses` has two foreign keys
/// to `profiles` and a bare embed makes PostgREST reject the WHOLE request.
/// The Bazm reviewer's NAME is deliberately not embedded — a second
/// `profiles!expenses_reviewed_by_bazm_fkey` would double the join cost of a
/// single-row read to display a name the detail screen states as a role
/// ("Reviewed by the Bazm In-Charge"), which is the fact that carries the
/// accountability. `maybeSingle`, not `single`: a deleted expense must render
/// "not found", not throw.
///
/// Copied from [expenseById].
class ExpenseByIdProvider extends AutoDisposeFutureProvider<Expense?> {
  /// One expense, for its detail screen.
  ///
  /// Fetched by id rather than handed down through GoRouter's `extra`, so the
  /// screen survives a deep link and a process restart — `extra` does not.
  ///
  /// Same FK hint as above, for the same reason: `expenses` has two foreign keys
  /// to `profiles` and a bare embed makes PostgREST reject the WHOLE request.
  /// The Bazm reviewer's NAME is deliberately not embedded — a second
  /// `profiles!expenses_reviewed_by_bazm_fkey` would double the join cost of a
  /// single-row read to display a name the detail screen states as a role
  /// ("Reviewed by the Bazm In-Charge"), which is the fact that carries the
  /// accountability. `maybeSingle`, not `single`: a deleted expense must render
  /// "not found", not throw.
  ///
  /// Copied from [expenseById].
  ExpenseByIdProvider(
    String id,
  ) : this._internal(
          (ref) => expenseById(
            ref as ExpenseByIdRef,
            id,
          ),
          from: expenseByIdProvider,
          name: r'expenseByIdProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$expenseByIdHash,
          dependencies: ExpenseByIdFamily._dependencies,
          allTransitiveDependencies:
              ExpenseByIdFamily._allTransitiveDependencies,
          id: id,
        );

  ExpenseByIdProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.id,
  }) : super.internal();

  final String id;

  @override
  Override overrideWith(
    FutureOr<Expense?> Function(ExpenseByIdRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ExpenseByIdProvider._internal(
        (ref) => create(ref as ExpenseByIdRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        id: id,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Expense?> createElement() {
    return _ExpenseByIdProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ExpenseByIdProvider && other.id == id;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, id.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ExpenseByIdRef on AutoDisposeFutureProviderRef<Expense?> {
  /// The parameter `id` of this provider.
  String get id;
}

class _ExpenseByIdProviderElement
    extends AutoDisposeFutureProviderElement<Expense?> with ExpenseByIdRef {
  _ExpenseByIdProviderElement(super.provider);

  @override
  String get id => (origin as ExpenseByIdProvider).id;
}

String _$expenseSplitsHash() => r'69c2e54486ab3f6105ea971c83c6e4fd6cb6d18f';

/// The split lines behind one expense.
///
/// Copied from [expenseSplits].
@ProviderFor(expenseSplits)
const expenseSplitsProvider = ExpenseSplitsFamily();

/// The split lines behind one expense.
///
/// Copied from [expenseSplits].
class ExpenseSplitsFamily extends Family<AsyncValue<List<ExpenseSplit>>> {
  /// The split lines behind one expense.
  ///
  /// Copied from [expenseSplits].
  const ExpenseSplitsFamily();

  /// The split lines behind one expense.
  ///
  /// Copied from [expenseSplits].
  ExpenseSplitsProvider call(
    String expenseId,
  ) {
    return ExpenseSplitsProvider(
      expenseId,
    );
  }

  @override
  ExpenseSplitsProvider getProviderOverride(
    covariant ExpenseSplitsProvider provider,
  ) {
    return call(
      provider.expenseId,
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
  String? get name => r'expenseSplitsProvider';
}

/// The split lines behind one expense.
///
/// Copied from [expenseSplits].
class ExpenseSplitsProvider
    extends AutoDisposeFutureProvider<List<ExpenseSplit>> {
  /// The split lines behind one expense.
  ///
  /// Copied from [expenseSplits].
  ExpenseSplitsProvider(
    String expenseId,
  ) : this._internal(
          (ref) => expenseSplits(
            ref as ExpenseSplitsRef,
            expenseId,
          ),
          from: expenseSplitsProvider,
          name: r'expenseSplitsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$expenseSplitsHash,
          dependencies: ExpenseSplitsFamily._dependencies,
          allTransitiveDependencies:
              ExpenseSplitsFamily._allTransitiveDependencies,
          expenseId: expenseId,
        );

  ExpenseSplitsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.expenseId,
  }) : super.internal();

  final String expenseId;

  @override
  Override overrideWith(
    FutureOr<List<ExpenseSplit>> Function(ExpenseSplitsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ExpenseSplitsProvider._internal(
        (ref) => create(ref as ExpenseSplitsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        expenseId: expenseId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<ExpenseSplit>> createElement() {
    return _ExpenseSplitsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ExpenseSplitsProvider && other.expenseId == expenseId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, expenseId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ExpenseSplitsRef on AutoDisposeFutureProviderRef<List<ExpenseSplit>> {
  /// The parameter `expenseId` of this provider.
  String get expenseId;
}

class _ExpenseSplitsProviderElement
    extends AutoDisposeFutureProviderElement<List<ExpenseSplit>>
    with ExpenseSplitsRef {
  _ExpenseSplitsProviderElement(super.provider);

  @override
  String get expenseId => (origin as ExpenseSplitsProvider).expenseId;
}

String _$programsInMonthHash() => r'9cbab77dccf0022cfd8400b44e4ca6c80f5a565f';

/// Programs held in one month, for the "link to a program" picker.
///
/// Copied from [programsInMonth].
@ProviderFor(programsInMonth)
const programsInMonthProvider = ProgramsInMonthFamily();

/// Programs held in one month, for the "link to a program" picker.
///
/// Copied from [programsInMonth].
class ProgramsInMonthFamily extends Family<AsyncValue<List<Program>>> {
  /// Programs held in one month, for the "link to a program" picker.
  ///
  /// Copied from [programsInMonth].
  const ProgramsInMonthFamily();

  /// Programs held in one month, for the "link to a program" picker.
  ///
  /// Copied from [programsInMonth].
  ProgramsInMonthProvider call(
    int year,
    int month,
  ) {
    return ProgramsInMonthProvider(
      year,
      month,
    );
  }

  @override
  ProgramsInMonthProvider getProviderOverride(
    covariant ProgramsInMonthProvider provider,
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
  String? get name => r'programsInMonthProvider';
}

/// Programs held in one month, for the "link to a program" picker.
///
/// Copied from [programsInMonth].
class ProgramsInMonthProvider extends AutoDisposeFutureProvider<List<Program>> {
  /// Programs held in one month, for the "link to a program" picker.
  ///
  /// Copied from [programsInMonth].
  ProgramsInMonthProvider(
    int year,
    int month,
  ) : this._internal(
          (ref) => programsInMonth(
            ref as ProgramsInMonthRef,
            year,
            month,
          ),
          from: programsInMonthProvider,
          name: r'programsInMonthProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programsInMonthHash,
          dependencies: ProgramsInMonthFamily._dependencies,
          allTransitiveDependencies:
              ProgramsInMonthFamily._allTransitiveDependencies,
          year: year,
          month: month,
        );

  ProgramsInMonthProvider._internal(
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
    FutureOr<List<Program>> Function(ProgramsInMonthRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramsInMonthProvider._internal(
        (ref) => create(ref as ProgramsInMonthRef),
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
  AutoDisposeFutureProviderElement<List<Program>> createElement() {
    return _ProgramsInMonthProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramsInMonthProvider &&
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

mixin ProgramsInMonthRef on AutoDisposeFutureProviderRef<List<Program>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _ProgramsInMonthProviderElement
    extends AutoDisposeFutureProviderElement<List<Program>>
    with ProgramsInMonthRef {
  _ProgramsInMonthProviderElement(super.provider);

  @override
  int get year => (origin as ProgramsInMonthProvider).year;
  @override
  int get month => (origin as ProgramsInMonthProvider).month;
}

String _$flaggedExpensesHash() => r'd0f736f1314c7e0ec0c98f2acda1dd2f5909c02e';

/// Every expense Finance has flagged for the Nazim's attention.
///
/// ⚠️ BUILD_18 item 36 — THE FLAG WAS WRITE-ONLY. `flagged_for_nazim` is set
/// from the expense form and the expense card, rendered on the expense detail
/// screen, and **read by no screen the Nazim has**. So the answer to "how does
/// the Nazim flag for the Nazim" is that they never did: Finance raises the
/// flag, and until this provider existed nobody was on the other end of it.
/// Built at one end and connected at neither — the same shape as the audit log
/// that shipped on no route.
///
/// Unbounded is safe here and nowhere else in `expenses`: this is filtered to
/// flagged rows, which are by nature a handful, and a Nazim with a hundred of
/// them has a problem no pagination would fix. Ordered newest first because a
/// flag is a request for a decision.
///
/// Copied from [flaggedExpenses].
@ProviderFor(flaggedExpenses)
final flaggedExpensesProvider =
    AutoDisposeFutureProvider<List<Expense>>.internal(
  flaggedExpenses,
  name: r'flaggedExpensesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$flaggedExpensesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FlaggedExpensesRef = AutoDisposeFutureProviderRef<List<Expense>>;
String _$expenseAdminActionsHash() =>
    r'c7ee239260a6d0c340e6d9eb648f40e6167ae6aa';

/// See also [ExpenseAdminActions].
@ProviderFor(ExpenseAdminActions)
final expenseAdminActionsProvider =
    AutoDisposeNotifierProvider<ExpenseAdminActions, void>.internal(
  ExpenseAdminActions.new,
  name: r'expenseAdminActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$expenseAdminActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ExpenseAdminActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
