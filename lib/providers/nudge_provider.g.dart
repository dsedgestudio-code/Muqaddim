// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nudge_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myNudgesHash() => r'ab0e9037b92b8c185ce6985dadfaa019b050771e';

/// Fetches nudges where current user is the target.
///
/// Copied from [myNudges].
@ProviderFor(myNudges)
final myNudgesProvider = AutoDisposeFutureProvider<List<NudgeEntry>>.internal(
  myNudges,
  name: r'myNudgesProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myNudgesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyNudgesRef = AutoDisposeFutureProviderRef<List<NudgeEntry>>;
String _$nudgeActionsHash() => r'fa2a60374b5ce4a77d5bbf81e039035b0277d783';

/// Nudge actions.
///
/// Copied from [NudgeActions].
@ProviderFor(NudgeActions)
final nudgeActionsProvider =
    AutoDisposeNotifierProvider<NudgeActions, void>.internal(
  NudgeActions.new,
  name: r'nudgeActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$nudgeActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$NudgeActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
