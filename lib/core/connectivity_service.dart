import 'package:connectivity_plus/connectivity_plus.dart';
import 'offline_queue_service.dart';

/// Global service listening to connectivity changes.
class ConnectivityService {
  static ConnectivityResult? _lastResult;

  /// Starts listening to connectivity changes and syncs offline queue on reconnect.
  static void init() {
    Connectivity().onConnectivityChanged.listen((ConnectivityResult result) {
      final wasOffline = _lastResult == null || _lastResult == ConnectivityResult.none;
      final isOnline = result != ConnectivityResult.none;

      if (wasOffline && isOnline) {
        OfflineQueueService.syncPending();
      }
      _lastResult = result;
    });
  }
}
