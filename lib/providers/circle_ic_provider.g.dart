// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'circle_ic_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$circleJoinRequestsHash() =>
    r'a31ff10c6ac6047f10faef2a6fd84d4cf4834829';

/// Join requests for the signed-in Circle In-Charge's circle.
///
/// No circle filter is applied here and none is needed: `cjr_select_circle_ic`
/// restricts rows to `circle_id = my_circle_id()`, so another circle's requests
/// never arrive. Filtering again in Dart would duplicate that rule somewhere it
/// can drift.
///
/// The Nazim receives NOTHING from this table — there is deliberately no policy
/// granting it (CLAUDE.md rule 16).
///
/// Copied from [circleJoinRequests].
@ProviderFor(circleJoinRequests)
final circleJoinRequestsProvider =
    AutoDisposeFutureProvider<List<JoinRequest>>.internal(
  circleJoinRequests,
  name: r'circleJoinRequestsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$circleJoinRequestsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CircleJoinRequestsRef = AutoDisposeFutureProviderRef<List<JoinRequest>>;
String _$myCircleMembersHash() => r'a258627a3de6c261c814798c281473022e7b7d1c';

/// Members of the signed-in In-Charge's circle.
///
/// Copied from [myCircleMembers].
@ProviderFor(myCircleMembers)
final myCircleMembersProvider =
    AutoDisposeFutureProvider<List<OrgMember>>.internal(
  myCircleMembers,
  name: r'myCircleMembersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myCircleMembersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyCircleMembersRef = AutoDisposeFutureProviderRef<List<OrgMember>>;
String _$myCircleProgramsHash() => r'a5ade6669cb05ef3628aa045f051ae3fa1d03be2';

/// Programs logged by this circle.
///
/// Copied from [myCirclePrograms].
@ProviderFor(myCirclePrograms)
final myCircleProgramsProvider =
    AutoDisposeFutureProvider<List<Program>>.internal(
  myCirclePrograms,
  name: r'myCircleProgramsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myCircleProgramsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyCircleProgramsRef = AutoDisposeFutureProviderRef<List<Program>>;
String _$myCirclePocketsHash() => r'286c09c22fc3ce3bc2f01216fd8bbed464bb6f9f';

/// Pockets sitting inside this circle — NAME AND COUNT ONLY.
///
/// CLAUDE.md rule 17: the Circle In-Charge has zero authority over pockets.
/// This exists for orientation, and the screen must not offer a drill-down.
/// RLS backs that up: `om_select_circle_ic_pocket_readonly` grants read access
/// to those members and nothing else — no insert, update or delete path exists.
///
/// Copied from [myCirclePockets].
@ProviderFor(myCirclePockets)
final myCirclePocketsProvider =
    AutoDisposeFutureProvider<List<Pocket>>.internal(
  myCirclePockets,
  name: r'myCirclePocketsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myCirclePocketsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyCirclePocketsRef = AutoDisposeFutureProviderRef<List<Pocket>>;
String _$circleSummaryHash() => r'025b5e8ccfcd0068d1980a375d2e77c10137af5c';

/// Dashboard numbers for the Circle In-Charge.
///
/// Copied from [circleSummary].
@ProviderFor(circleSummary)
final circleSummaryProvider = AutoDisposeFutureProvider<CircleSummary>.internal(
  circleSummary,
  name: r'circleSummaryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$circleSummaryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CircleSummaryRef = AutoDisposeFutureProviderRef<CircleSummary>;
String _$circleWallHash() => r'ec001cc67826de38f687f80037b00434a45b7d8f';

/// Posts on this circle's wall.
///
/// Copied from [circleWall].
@ProviderFor(circleWall)
final circleWallProvider =
    AutoDisposeFutureProvider<List<Map<String, dynamic>>>.internal(
  circleWall,
  name: r'circleWallProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$circleWallHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CircleWallRef
    = AutoDisposeFutureProviderRef<List<Map<String, dynamic>>>;
String _$myJoinRequestHash() => r'8488f93ecb980ca9476e07301aec2c684370fccb';

/// The signed-in member's OWN join request, if they have one.
///
/// The member side of `circle_join_requests`. It exists so the member dashboard
/// can say where a request stands instead of parking the person on a dead-end
/// waiting screen — see MembershipBanner and `dashboardFor`.
///
/// No status filter: a rejected request is exactly the case worth showing, and
/// filtering it out here is how someone ends up staring at "pending" forever.
/// Newest first, because re-applying after a rejection creates a second row and
/// the latest one is the live answer.
///
/// Returns null when they have never asked — a genuinely different state from
/// "asked and waiting", and the banner words them differently.
///
/// Copied from [myJoinRequest].
@ProviderFor(myJoinRequest)
final myJoinRequestProvider = AutoDisposeFutureProvider<JoinRequest?>.internal(
  myJoinRequest,
  name: r'myJoinRequestProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myJoinRequestHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyJoinRequestRef = AutoDisposeFutureProviderRef<JoinRequest?>;
String _$circleIcActionsHash() => r'7b75ab2161cbf99c25a975c0cf44127417c2f485';

/// Circle In-Charge actions.
///
/// Copied from [CircleIcActions].
@ProviderFor(CircleIcActions)
final circleIcActionsProvider =
    AutoDisposeNotifierProvider<CircleIcActions, void>.internal(
  CircleIcActions.new,
  name: r'circleIcActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$circleIcActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$CircleIcActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
