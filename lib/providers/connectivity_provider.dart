import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'connectivity_provider.g.dart';

/// Network status stream.
///
/// connectivity_plus 5.0.2 emits a single `ConnectivityResult`. (6.x changed
/// this to `List<ConnectivityResult>` so a device on wifi and mobile at once
/// reports both — if the pin is ever raised, this signature must change too.)
@riverpod
Stream<ConnectivityResult> connectivity(ConnectivityRef ref) {
  return Connectivity().onConnectivityChanged;
}

/// True when a network transport is up.
///
/// This reports whether a network EXISTS, not whether Supabase is reachable —
/// captive portals and dead uplinks still report connected. Treat it as a hint
/// for the offline banner and the sync queue, never as proof a request will
/// succeed. Requests still need their own error handling.
@riverpod
bool isOnline(IsOnlineRef ref) {
  final result = ref.watch(connectivityProvider).valueOrNull;
  return result != null && result != ConnectivityResult.none;
}
