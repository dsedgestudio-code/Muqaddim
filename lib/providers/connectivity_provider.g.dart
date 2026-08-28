// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'connectivity_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$connectivityHash() => r'7bbc5a0c3eae794c60114d4f948ca1605e7e2f1d';

/// Network status stream.
///
/// connectivity_plus 5.0.2 emits a single `ConnectivityResult`. (6.x changed
/// this to `List<ConnectivityResult>` so a device on wifi and mobile at once
/// reports both — if the pin is ever raised, this signature must change too.)
///
/// Copied from [connectivity].
@ProviderFor(connectivity)
final connectivityProvider =
    AutoDisposeStreamProvider<ConnectivityResult>.internal(
  connectivity,
  name: r'connectivityProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$connectivityHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ConnectivityRef = AutoDisposeStreamProviderRef<ConnectivityResult>;
String _$isOnlineHash() => r'6a57fd0e6f5ed4324f0bcd46c52431553ec16961';

/// True when a network transport is up.
///
/// This reports whether a network EXISTS, not whether Supabase is reachable —
/// captive portals and dead uplinks still report connected. Treat it as a hint
/// for the offline banner and the sync queue, never as proof a request will
/// succeed. Requests still need their own error handling.
///
/// Copied from [isOnline].
@ProviderFor(isOnline)
final isOnlineProvider = AutoDisposeProvider<bool>.internal(
  isOnline,
  name: r'isOnlineProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$isOnlineHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef IsOnlineRef = AutoDisposeProviderRef<bool>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
