// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'gamification_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$achievementsHash() => r'df473f777905e2ac2753b978ecc169578632d581';

/// The achievement catalogue. Seeded via SQL and read-only to clients.
///
/// Copied from [achievements].
@ProviderFor(achievements)
final achievementsProvider =
    AutoDisposeFutureProvider<List<Achievement>>.internal(
  achievements,
  name: r'achievementsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$achievementsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AchievementsRef = AutoDisposeFutureProviderRef<List<Achievement>>;
String _$gamificationNotifierHash() =>
    r'8ddc099805281f6f349e3ff1747e955076f0dd4a';

/// The signed-in user's own streak and points.
///
/// Returns null when they have no engagement row yet — that is the normal
/// state for someone who has never been marked present, not an error.
///
/// `necki_points` is readable here because it is the caller's OWN row.
/// CLAUDE.md rule 21 still applies to display: never show points publicly; the
/// leaderboard shows rank and streak only.
///
/// Copied from [GamificationNotifier].
@ProviderFor(GamificationNotifier)
final gamificationNotifierProvider = AutoDisposeAsyncNotifierProvider<
    GamificationNotifier, MemberEngagement?>.internal(
  GamificationNotifier.new,
  name: r'gamificationNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$gamificationNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$GamificationNotifier = AutoDisposeAsyncNotifier<MemberEngagement?>;
String _$achievementQueueNotifierHash() =>
    r'52677023231f43a62f88a94440dd3cc28e9bcd57';

/// Queue of achievements waiting to be celebrated.
///
/// CLAUDE.md rule 8: ONE animation at a time, never simultaneous. The UI plays
/// `state.first`, then calls [dequeue] when the animation completes — so a
/// member who earns three at once sees three celebrations in sequence rather
/// than three overlapping widgets.
///
/// This is client-side presentation state only; it is not persisted.
///
/// Copied from [AchievementQueueNotifier].
@ProviderFor(AchievementQueueNotifier)
final achievementQueueNotifierProvider = AutoDisposeNotifierProvider<
    AchievementQueueNotifier, List<Achievement>>.internal(
  AchievementQueueNotifier.new,
  name: r'achievementQueueNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$achievementQueueNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$AchievementQueueNotifier = AutoDisposeNotifier<List<Achievement>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
