// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weekly_challenge_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$currentWeeklyChallengeHash() =>
    r'ef6b7540f3714a5192437db697715118ebc77e6b';

/// This week's challenge, with the caller's own progress.
///
/// ⚠️ THE TABLE WAS DENY-ALL FROM THE DAY IT WAS CREATED. `00_schema.sql`
/// enabled RLS on `weekly_challenges` and left both policies commented out, so
/// no client role could read or write a row — and nothing in `lib/` ever
/// referenced it. Patch 142 supplied the policies, dropped `reward_points`
/// (rule 21) and added the RPC this reads.
///
/// Null is an ordinary state, not an error: most weeks may not have a
/// challenge, and a screen that shows nothing then is correct.
///
/// Copied from [currentWeeklyChallenge].
@ProviderFor(currentWeeklyChallenge)
final currentWeeklyChallengeProvider =
    AutoDisposeFutureProvider<WeeklyChallenge?>.internal(
  currentWeeklyChallenge,
  name: r'currentWeeklyChallengeProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$currentWeeklyChallengeHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CurrentWeeklyChallengeRef
    = AutoDisposeFutureProviderRef<WeeklyChallenge?>;
String _$allWeeklyChallengesHash() =>
    r'366864bf5f3d73b0f39bba701d52241425965051';

/// Every challenge, newest first — the Nazim's own list.
///
/// ⚠️ NOT THE RPC. `current_weekly_challenge()` answers "what am I doing this
/// week" and returns at most one row; this is the editor's view, which must
/// show the weeks either side of today so the Nazim can see what they already
/// set before setting another. It carries no `progress`, because progress is
/// per-reader and a list of everyone else's would mean nothing.
///
/// Copied from [allWeeklyChallenges].
@ProviderFor(allWeeklyChallenges)
final allWeeklyChallengesProvider =
    AutoDisposeFutureProvider<List<Map<String, dynamic>>>.internal(
  allWeeklyChallenges,
  name: r'allWeeklyChallengesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$allWeeklyChallengesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AllWeeklyChallengesRef
    = AutoDisposeFutureProviderRef<List<Map<String, dynamic>>>;
String _$weeklyChallengeActionsHash() =>
    r'efc284db1cdb2ca3363cde094ac40eacfba4bc17';

/// See also [WeeklyChallengeActions].
@ProviderFor(WeeklyChallengeActions)
final weeklyChallengeActionsProvider =
    AutoDisposeNotifierProvider<WeeklyChallengeActions, void>.internal(
  WeeklyChallengeActions.new,
  name: r'weeklyChallengeActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$weeklyChallengeActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$WeeklyChallengeActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
