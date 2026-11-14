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
String _$myCircleMembersHash() => r'c4b16b5cf51fc47dcd446d1b14cc2e2aab9c8602';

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
String _$myCircleProgramsHash() => r'b72004cbc22678eed85a712359b7ad45478fe316';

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
String _$myCirclePocketsHash() => r'816aeb8f829c5c6a7fb66ce1944a72a6b2cd3319';

/// Pockets sitting inside this circle — NAME AND COUNT ONLY.
///
/// CLAUDE.md rule 17: the Circle In-Charge has zero authority over pockets.
/// This exists for orientation, and the screen must not offer a drill-down.
/// RLS backs that up: `om_select_circle_ic_pocket_readonly` grants read access
/// to those members and nothing else — no insert, update or delete path exists.
///
/// ⚠️ THIS DOWNLOADED EVERY POCKET IN THE ORGANISATION to keep the handful in
/// this circle. `pocketsNotifierProvider` is the org-wide list, and watching it
/// here pulled all of them — every dashboard open — so that Dart could throw
/// most of them away. `forCircle` filters in Postgres against the index, which
/// is what the two providers directly above already do for members and
/// programmes. One shape for all three, and nothing arrives that is not shown.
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
String _$circleSummaryHash() => r'88ba0e96b50ce1258c7a26f85991828030191372';

/// Dashboard numbers for the Circle In-Charge — one round trip, counted in
/// Postgres.
///
/// This awaited three providers in series — the whole member roster, every
/// programme this circle has ever held, and every join request — then took
/// three `.length`s off them. `circle_summary()` (102 §2) counts against an
/// index and sends three integers.
///
/// SECURITY INVOKER, so the counts are still scoped by `om_select_*`,
/// `prog_select_*` and `cjr_select_circle_ic` rather than by a filter written
/// here that could drift from them.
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
String _$circleWallHash() => r'9baf8d48bdf55b166f1d18562e40c9c0e958d789';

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
String _$circleIcActionsHash() => r'88cdb7967a7743d7f83bb334b209959efc29ad7c';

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
