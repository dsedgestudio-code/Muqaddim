// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'problem_report_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myProblemReportsHash() => r'14387cfc7c1cf13c50700c9cc3fe5232a665e845';

/// The reports THIS person filed.
///
/// `pr_select_own` narrows it server-side, but the filter is written here too:
/// a query that is correct only because a policy narrows it is one role change
/// away from being wrong — and the Nazim, who can read every report, calls
/// into this same table.
///
/// Copied from [myProblemReports].
@ProviderFor(myProblemReports)
final myProblemReportsProvider =
    AutoDisposeFutureProvider<List<ProblemReport>>.internal(
  myProblemReports,
  name: r'myProblemReportsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myProblemReportsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyProblemReportsRef = AutoDisposeFutureProviderRef<List<ProblemReport>>;
String _$allProblemReportsHash() => r'a9576e1151c861ba86015245db43ee2522faa4c0';

/// Every report, for the Nazim's review screen.
///
/// Open ones first, then by age. A resolved report is history; an open one is
/// somebody waiting.
///
/// Copied from [allProblemReports].
@ProviderFor(allProblemReports)
final allProblemReportsProvider =
    AutoDisposeFutureProvider<List<ProblemReport>>.internal(
  allProblemReports,
  name: r'allProblemReportsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$allProblemReportsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AllProblemReportsRef
    = AutoDisposeFutureProviderRef<List<ProblemReport>>;
String _$problemReportActionsHash() =>
    r'bfa1e45a2c8a416afedbd180de3b81baf5a785a8';

/// See also [ProblemReportActions].
@ProviderFor(ProblemReportActions)
final problemReportActionsProvider =
    AutoDisposeNotifierProvider<ProblemReportActions, void>.internal(
  ProblemReportActions.new,
  name: r'problemReportActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$problemReportActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ProblemReportActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
