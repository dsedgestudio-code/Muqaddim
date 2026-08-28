// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'member_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myAttendanceCountHash() => r'ecd0a810ff1ac76a1e0a85f18463bbedcc91afd9';

/// The ordinary member's own view of themselves.
///
/// BUILD_10's framing: a personal Islamic companion first, an org tool second.
/// So what a member reads here is their own attendance, their own badges, and
/// the little of their circle that concerns them — never a members list, never
/// a programs register, never an expense.
///
/// ⚠️ NECKI POINTS. `GamificationNotifier` reads the member's own engagement
/// row, points included, because it is theirs. Rule 21 governs DISPLAY: no
/// screen may render `neckiPoints`, not even the owner's. The leaderboard
/// below cannot leak them even by mistake — the database function it calls has
/// no points column in its return type.
/// How many programs this member has been marked present at, ever.
///
/// `att_select_scoped` lets a member read their own attendance rows
/// (`entity_type = 'profile' AND entity_id = auth.uid()`) and nobody else's, so
/// this count is self-scoped by RLS rather than by the filter.
///
/// Copied from [myAttendanceCount].
@ProviderFor(myAttendanceCount)
final myAttendanceCountProvider = AutoDisposeFutureProvider<int>.internal(
  myAttendanceCount,
  name: r'myAttendanceCountProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myAttendanceCountHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyAttendanceCountRef = AutoDisposeFutureProviderRef<int>;
String _$myAchievementsHash() => r'd23cf947a0f9e5ccd38fcfd3e6e36eb3a23cc206';

/// Badges this member has earned, newest first.
///
/// Awards are made server-side inside `recalculate_engagement()` — there is no
/// client insert path and `member_achievements` deliberately has no write
/// policy, so a member cannot award themselves.
///
/// Copied from [myAchievements].
@ProviderFor(myAchievements)
final myAchievementsProvider =
    AutoDisposeFutureProvider<List<EarnedAchievement>>.internal(
  myAchievements,
  name: r'myAchievementsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myAchievementsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyAchievementsRef
    = AutoDisposeFutureProviderRef<List<EarnedAchievement>>;
String _$myUpcomingProgramsHash() =>
    r'2a17de6fccbd1c3f90e69acccfcb896182952422';

/// Programs coming up in this member's circle.
///
/// Reachable only because `99d` §4 added `prog_select_member`. Before that a
/// member could not read `programs` at all, which left their streak as a number
/// with nothing behind it to explain it.
///
/// Copied from [myUpcomingPrograms].
@ProviderFor(myUpcomingPrograms)
final myUpcomingProgramsProvider =
    AutoDisposeFutureProvider<List<Program>>.internal(
  myUpcomingPrograms,
  name: r'myUpcomingProgramsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myUpcomingProgramsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyUpcomingProgramsRef = AutoDisposeFutureProviderRef<List<Program>>;
String _$upcomingInvitationsHash() =>
    r'6699078235cdf3a6640bb0e7f05e250a4121115d';

/// Upcoming programmes, each with the wall post that announced it.
///
/// The post id is what makes an answer possible: RSVPs are keyed to
/// `wall_post_responses.post_id`, so a programme nobody announced has nothing
/// to answer. Those still appear — a member should see what is coming whether
/// or not the In-Charge asked — they simply carry no buttons, which is honest
/// rather than broken.
///
/// One extra query for the whole list rather than one per row.
///
/// Copied from [upcomingInvitations].
@ProviderFor(upcomingInvitations)
final upcomingInvitationsProvider = AutoDisposeFutureProvider<
    List<({Program program, String? postId})>>.internal(
  upcomingInvitations,
  name: r'upcomingInvitationsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$upcomingInvitationsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef UpcomingInvitationsRef
    = AutoDisposeFutureProviderRef<List<({Program program, String? postId})>>;
String _$circleLeaderboardHash() => r'76ee84a4a7e7fc444a2de94079db8cd5cb89da84';

/// This member's circle, ranked by streak.
///
/// An RPC, not a query. A regular member cannot read another member's
/// `member_engagement` row and must not be able to — `circle_leaderboard()`
/// returns the one projection they may see, and rule 21 is enforced by that
/// function's return type rather than by this file remembering to omit a
/// column.
///
/// Copied from [circleLeaderboard].
@ProviderFor(circleLeaderboard)
final circleLeaderboardProvider =
    AutoDisposeFutureProvider<List<LeaderboardEntry>>.internal(
  circleLeaderboard,
  name: r'circleLeaderboardProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$circleLeaderboardHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CircleLeaderboardRef
    = AutoDisposeFutureProviderRef<List<LeaderboardEntry>>;
String _$myCircleWallHash() => r'272fa74ff864dab7efb57ecf179e0bcd562aa132';

/// Posts on this member's circle wall. READ ONLY.
///
/// `wall_insert` was tightened in 99d §5 so only the Circle In-Charge and the
/// Nazim may post — the screen has no compose button, and the database agrees
/// rather than relying on it.
///
/// Copied from [myCircleWall].
@ProviderFor(myCircleWall)
final myCircleWallProvider =
    AutoDisposeFutureProvider<List<Map<String, dynamic>>>.internal(
  myCircleWall,
  name: r'myCircleWallProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myCircleWallHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyCircleWallRef
    = AutoDisposeFutureProviderRef<List<Map<String, dynamic>>>;
String _$myTitlesHash() => r'6ac7e651cc96bc473b3408fe86e56bfc443361b7';

/// The ceremonial titles this member holds, if any.
///
/// Titles are display only and carry no authority. A member usually has none,
/// which is why the profile screen omits the row entirely rather than showing
/// an empty field.
///
/// Copied from [myTitles].
@ProviderFor(myTitles)
final myTitlesProvider = AutoDisposeFutureProvider<List<String>>.internal(
  myTitles,
  name: r'myTitlesProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myTitlesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyTitlesRef = AutoDisposeFutureProviderRef<List<String>>;
String _$memberProfileActionsHash() =>
    r'1e5664d58a04df2b179152c029f99908d0cf0c56';

/// The only thing a member may change about themselves.
///
/// Name and phone, nothing else. 99 §3 revokes table-wide UPDATE on `profiles`
/// and grants back exactly `(full_name, phone)`, so circle, role and every
/// privilege flag are unwritable from here no matter what this method sends.
///
/// Copied from [MemberProfileActions].
@ProviderFor(MemberProfileActions)
final memberProfileActionsProvider =
    AutoDisposeNotifierProvider<MemberProfileActions, void>.internal(
  MemberProfileActions.new,
  name: r'memberProfileActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$memberProfileActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$MemberProfileActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
