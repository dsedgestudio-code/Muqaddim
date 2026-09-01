import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'offline_queue_service.dart';

/// Global service listening to connectivity changes.
class ConnectivityService {
  static ConnectivityResult? _lastResult;

  /// Held so a second [init] cannot double-subscribe. Two subscriptions meant
  /// two `syncPending()` calls per reconnect, racing each other over the same
  /// queue keys.
  static StreamSubscription<ConnectivityResult>? _sub;

  /// Starts listening to connectivity changes and syncs offline queue on reconnect.
  ///
  /// ⚠️ THIS REPORTS A TRANSPORT, NOT REACHABILITY. `connectivity_plus` says
  /// whether a network interface is attached — a captive portal, a hotel wifi
  /// and a SIM with no balance all report connected. So a "reconnect" here is a
  /// hint that it is worth trying again, never proof a request will succeed.
  /// `syncPending` handles its own failures and leaves the queue intact.
  static void init() {
    // Idempotent: calling init twice must not attach a second listener.
    _sub?.cancel();
    _sub = Connectivity()
        .onConnectivityChanged
        .listen((ConnectivityResult result) {
      final wasOffline =
          _lastResult == null || _lastResult == ConnectivityResult.none;
      final isOnline = result != ConnectivityResult.none;

      if (wasOffline && isOnline) {
        OfflineQueueService.syncPending();
      }
      _lastResult = result;
    });
  }

  /// Stops listening. For tests, and for any future teardown path.
  static Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
    _lastResult = null;
  }
}
