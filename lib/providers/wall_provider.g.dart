// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'wall_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$callbackRequestsHash() => r'dcd7d5e2fb185a7e326f7db4b571c9f6b505e5f4';

/// People who asked to be phoned, with the number already attached.
///
/// The only answer that is a JOB rather than a number. Without a list of its
/// own, acting on it would mean opening every post, reading the answers and
/// looking each person up — which is how a feature ends up unused.
///
/// `wall_callback_requests` (99x §3) is `security_invoker`, so RLS scopes it:
/// an ordinary member sees only themselves, an In-Charge sees the people they
/// are responsible for.
///
/// Copied from [callbackRequests].
@ProviderFor(callbackRequests)
final callbackRequestsProvider =
    AutoDisposeFutureProvider<List<CallbackRequest>>.internal(
  callbackRequests,
  name: r'callbackRequestsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$callbackRequestsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CallbackRequestsRef
    = AutoDisposeFutureProviderRef<List<CallbackRequest>>;
String _$wallRsvpHash() => r'64478ccb6578fd34bdab35defa60773bcf166d86';

/// Answers on the walls this viewer can see: the totals, and their own.
///
/// ── WHY TWO FLAT QUERIES AND NOT AN EMBED ─────────────────────────────────
/// The obvious shape is `wall_posts(..., wall_post_responses(...))`. It does
/// not survive contact with this organisation: a 200-member circle answering
/// 50 posts is 10,000 rows, and PostgREST truncates a request at 1000 WITHOUT
/// SAYING SO. The wall would quietly under-report attendance on exactly the
/// busiest walls, which is the only case where anyone is counting.
///
/// So the counts come from `wall_rsvp_counts` (99u §4) already grouped — one
/// row per answered post — and the viewer's own answers come back separately.
/// Both are narrowed by RLS to walls this person can see, so neither needs a
/// scope filter that could drift from `wall_select_circle`.
///
/// Copied from [wallRsvp].
@ProviderFor(wallRsvp)
final wallRsvpProvider = AutoDisposeFutureProvider<
    ({Map<String, RsvpTally> counts, Map<String, String> mine})>.internal(
  wallRsvp,
  name: r'wallRsvpProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$wallRsvpHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef WallRsvpRef = AutoDisposeFutureProviderRef<
    ({Map<String, RsvpTally> counts, Map<String, String> mine})>;
String _$orgWallHash() => r'2a570b681cc582aa4c44ebdedc0dcc0ba2f3cc4a';

/// The Nazim's wall — one noticeboard for the whole Jamiyat.
///
/// ⚠️ ROUFKA AND IN-CHARGES ONLY, the owner's decision. `wall_select_org`
/// (99v §4) enforces it; every In-Charge holds the Roufka rank plus a flag, so
/// the rank alone covers them, and ordinary members are reached through their
/// own Circle In-Charge instead.
///
/// Ledger, not roster — bounded so it cannot silently truncate at 1000.
///
/// Copied from [orgWall].
@ProviderFor(orgWall)
final orgWallProvider =
    AutoDisposeFutureProvider<List<Map<String, dynamic>>>.internal(
  orgWall,
  name: r'orgWallProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$orgWallHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef OrgWallRef = AutoDisposeFutureProviderRef<List<Map<String, dynamic>>>;
String _$wallActionsHash() => r'6bd7d69644e8dff170d331ff9c277bf16b2425ac';

/// See also [WallActions].
@ProviderFor(WallActions)
final wallActionsProvider =
    AutoDisposeNotifierProvider<WallActions, void>.internal(
  WallActions.new,
  name: r'wallActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$wallActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$WallActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
