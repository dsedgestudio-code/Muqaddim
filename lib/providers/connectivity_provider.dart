import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'connectivity_provider.g.dart';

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
@riverpod
Stream<ConnectivityResult> connectivity(ConnectivityRef ref) async* {
  yield await Connectivity().checkConnectivity();
  yield* Connectivity().onConnectivityChanged;
}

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
@riverpod
bool isOnline(IsOnlineRef ref) {
  final result = ref.watch(connectivityProvider).valueOrNull;
  return result != ConnectivityResult.none;
}
