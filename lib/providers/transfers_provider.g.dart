// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transfers_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$pendingTransfersHash() => r'75112e8cb7768a1f7fce5287e576da0cd350d2c5';

/// Members being moved, that the caller is party to.
///
/// ⚠️ NOT CACHED. `cacheFor` is right for a list somebody browses; this one
/// decides whether an In-Charge sees that a person is waiting on his answer,
/// and a three-minute window there means three minutes of somebody else's
/// member sitting in limbo with nothing on screen.
///
/// Copied from [pendingTransfers].
@ProviderFor(pendingTransfers)
final pendingTransfersProvider =
    AutoDisposeFutureProvider<List<MemberTransfer>>.internal(
  pendingTransfers,
  name: r'pendingTransfersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pendingTransfersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PendingTransfersRef
    = AutoDisposeFutureProviderRef<List<MemberTransfer>>;
String _$transferActionsHash() => r'9bb0c39a4c1db8c6f1a3088e44382573dd38010d';

/// The four moves, and who may make them.
///
/// ── ⚠️ AUTHORISATION IS THE DATABASE'S, NOT THIS CLASS'S ──────────────────
/// Patch 189 decides all of it: the sending In-Charge may propose, the
/// receiving one may accept or decline, the Nazim may move anybody directly,
/// and a seated In-Charge cannot be moved at all. Every one of those raises a
/// sentence a person can read, and the screens show it rather than a generic
/// failure — so this class adds no checks of its own. Duplicating them here
/// would give two places to disagree.
///
/// Copied from [TransferActions].
@ProviderFor(TransferActions)
final transferActionsProvider =
    AutoDisposeNotifierProvider<TransferActions, void>.internal(
  TransferActions.new,
  name: r'transferActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$transferActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$TransferActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
