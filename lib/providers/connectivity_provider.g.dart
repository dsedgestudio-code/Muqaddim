// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'connectivity_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$connectivityHash() => r'791cb392f6e70119e605f39257742cd8a92973de';

/// Network status stream.
///
/// ⚠️ THE CURRENT STATE MUST BE SEEDED FIRST. `onConnectivityChanged` emits
/// only when connectivity CHANGES — it does not report where things stand when
/// you subscribe. On its own it means the stream produces nothing at all from
/// launch until the network happens to change, so every consumer sees `null`
/// and the app declares itself offline while sitting on a working connection.
///
/// That was live on every platform, not just the web: on a phone the banner
/// stayed up until you toggled airplane mode.
///
/// `checkConnectivity()` answers the question the stream cannot.
///
/// connectivity_plus 5.0.2 emits a single `ConnectivityResult`. (6.x changed
/// this to `List<ConnectivityResult>` so a device on wifi and mobile at once
/// reports both — if the pin is ever raised, both lines below must change too.)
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
String _$isOnlineHash() => r'1a35965ffcd50649a7f8369881c5c5e59ff7df31';

/// True when a network transport is up.
///
/// This reports whether a network EXISTS, not whether Supabase is reachable —
/// captive portals and dead uplinks still report connected. Treat it as a hint
/// for the offline banner and the sync queue, never as proof a request will
/// succeed. Requests still need their own error handling.
///
/// ⚠️ UNKNOWN COUNTS AS ONLINE, and that direction is deliberate. It used to
/// fail closed — no value yet meant "offline" — which turned the first frame of
/// every launch into a banner saying the connection was gone.
///
/// Failing open is the cheaper mistake in both directions. Wrongly optimistic
/// costs one request that fails and is handled by the code that made it;
/// wrongly pessimistic costs the app its credibility, because an app that
/// insists you are offline while you are plainly not is an app you stop
/// believing about anything else. Reliability here means not crying wolf.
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
