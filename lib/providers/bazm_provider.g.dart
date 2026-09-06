// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bazm_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$pendingPocketExpensesHash() =>
    r'9551bc88d3d4853561fc67c998ea9205a4d418e8';

/// Providers for the Bazm In-Charge, who manages ALL pockets.
///
/// Two boundaries this file exists to respect:
///
///  * Bazm authority covers pockets ONLY. Circles are a parallel track with
///    zero interaction, so nothing here touches circle members, circle
///    programs or circle Rudad.
///  * Pockets are grouped by circle for DISPLAY only. That grouping is
///    geographic and confers no authority on the Circle In-Charge
///    (CLAUDE.md rules 17 and 29) — see [pocketsGroupedByCircle].
/// Pocket expenses awaiting Bazm review.
///
/// This is the gate in front of Finance: an expense is invisible to Finance
/// until `submitted_to_finance` is TRUE (rule 19), and the Bazm In-Charge is
/// the only one who can flip it. Once reviewed, the row leaves this list and
/// appears in Finance's.
///
/// Copied from [pendingPocketExpenses].
@ProviderFor(pendingPocketExpenses)
final pendingPocketExpensesProvider =
    AutoDisposeFutureProvider<List<Expense>>.internal(
  pendingPocketExpenses,
  name: r'pendingPocketExpensesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pendingPocketExpensesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PendingPocketExpensesRef = AutoDisposeFutureProviderRef<List<Expense>>;
String _$pocketsGroupedByCircleHash() =>
    r'0e9c74f1170d6031ba35ed1b8c587763db47c73c';

/// Pockets keyed by circle id, for the grouped list.
///
/// Display grouping only — a header showing a circle name must never imply the
/// Circle In-Charge can act on the pockets beneath it.
///
/// Copied from [pocketsGroupedByCircle].
@ProviderFor(pocketsGroupedByCircle)
final pocketsGroupedByCircleProvider =
    AutoDisposeFutureProvider<Map<String, List<Pocket>>>.internal(
  pocketsGroupedByCircle,
  name: r'pocketsGroupedByCircleProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pocketsGroupedByCircleHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PocketsGroupedByCircleRef
    = AutoDisposeFutureProviderRef<Map<String, List<Pocket>>>;
String _$bazmSummaryHash() => r'56708f70188f5d7f3c9098dbfedde87b6ccc0677';

/// Headline numbers for the Bazm dashboard hero card and cockpit grid.
///
/// Copied from [bazmSummary].
@ProviderFor(bazmSummary)
final bazmSummaryProvider = AutoDisposeFutureProvider<BazmSummary>.internal(
  bazmSummary,
  name: r'bazmSummaryProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$bazmSummaryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef BazmSummaryRef = AutoDisposeFutureProviderRef<BazmSummary>;
String _$bazmNotifierHash() => r'8e5f408e42674328cec2ee50fc5c6c1c92d58934';

/// Bazm actions that write.
///
/// Copied from [BazmNotifier].
@ProviderFor(BazmNotifier)
final bazmNotifierProvider =
    AutoDisposeNotifierProvider<BazmNotifier, void>.internal(
  BazmNotifier.new,
  name: r'bazmNotifierProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$bazmNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$BazmNotifier = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
