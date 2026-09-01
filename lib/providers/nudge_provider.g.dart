// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nudge_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myNudgesHash() => r'489dde2f8a1c36069f9596bf8e46691568913782';

/// Unread nudges addressed to the signed-in user.
///
/// ⚠️ NO CLIENT-SIDE AUDIENCE FILTER, DELIBERATELY. `nazim_nudges_select`
/// resolves all four scopes in the database — everyone sees `all`, Circle
/// In-Charges see `circle_incharges`, the Bazm In-Charge sees
/// `bazm_incharge`, and `specific` reaches only its `target_id`. Filtering
/// again here would put that rule in a second place where it can drift, and the
/// old `.eq('target_id', ...)` filter is exactly what happened when it did: it
/// silently excluded every group nudge ever sent.
///
/// "Unread" is `NOT (auth.uid() = ANY(read_by))`, expressed as a `not.cs`
/// filter on the array — there is no `is_read` boolean on this table.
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
String _$nudgeActionsHash() => r'6253745596b39ce54ae86b80dc42f36c2f6aaa3d';

/// See also [NudgeActions].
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
