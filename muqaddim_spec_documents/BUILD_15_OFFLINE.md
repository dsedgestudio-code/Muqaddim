# BUILD_15 — Offline Architecture

Prerequisites: BUILD_00-13 complete (add offline to existing features).
Reference: 00_CURSOR_PROTOCOL.md Rules 21-28.

## What Must Work Offline
- Prayer times, Qibla, Islamic date, hadiths — always offline (no network needed, see BUILD_14)
- Log program → save to Hive pending queue → sync on reconnect
- Mark attendance → save to Hive → sync on reconnect
- Log expense → save to Hive → sync on reconnect
- View cached members list
- View cached programs

## What CANNOT Work Offline
- Login (requires Supabase auth)
- Join requests, role assignment
- Sending Rudad
- Viewing new wall posts

## core/offline_queue_service.dart

```dart
import 'package:hive/hive.dart';
import '../main.dart';

class OfflineQueueService {
  static final _box = Hive.box('pending');

  // Add action to queue
  static Future<void> enqueue({
    required String action,        // 'insert_program', 'insert_attendance', etc.
    required String table,
    required Map<String, dynamic> data,
  }) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    await _box.put(id, {
      'action': action,
      'table': table,
      'data': data,
      'queued_at': DateTime.now().toIso8601String(),
    });
  }

  // Process all pending actions
  static Future<void> syncPending() async {
    final keys = _box.keys.toList();
    for (final key in keys) {
      final item = _box.get(key) as Map?;
      if (item == null) continue;

      try {
        final table = item['table'] as String;
        final data = item['data'] as Map<String, dynamic>;

        await supabase.from(table).insert(data);
        await _box.delete(key);
      } catch (e) {
        // Leave in queue if sync fails — retry next reconnect
        debugPrint('Sync failed for $key: $e');
      }
    }
  }

  static int get pendingCount => _box.length;
}
```

## core/connectivity_service.dart

```dart
import 'package:connectivity_plus/connectivity_plus.dart';
import 'offline_queue_service.dart';

class ConnectivityService {
  static void init() {
    Connectivity().onConnectivityChanged.listen((result) {
      if (result != ConnectivityResult.none) {
        // Reconnected — sync pending queue automatically
        OfflineQueueService.syncPending();
      }
    });
  }
}
```

## core/session_service.dart

```dart
// Rule 21: session always cached
// Rule 23: warn before logout when offline

class SessionService {
  static Future<bool> canLogout(BuildContext context) async {
    final result = await Connectivity().checkConnectivity();
    if (result == ConnectivityResult.none) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('You are offline'),
          content: const Text('Logging out while offline means you will need internet to log back in. Continue?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Logout anyway')),
          ],
        ),
      );
      return confirmed ?? false;
    }
    return true;
  }
}
```

## Optimistic Pattern (used in programs, attendance, expenses)

```dart
// Example: logging a program optimistically
Future<void> logProgramOptimistic(Map<String, dynamic> programData) async {
  // 1. Save to Hive immediately
  await OfflineQueueService.enqueue(
    action: 'insert_program',
    table: 'programs',
    data: programData,
  );

  // 2. Show success immediately (do NOT wait for Supabase)
  // The UI shows success and the user moves on

  // 3. Try to sync now (if online)
  final isOnline = await Connectivity().checkConnectivity() != ConnectivityResult.none;
  if (isOnline) {
    await OfflineQueueService.syncPending();
    ref.invalidate(programsNotifierProvider); // refresh from server
  }
  // If offline, stays in queue until ConnectivityService triggers sync
}
```

## Connectivity indicator
Small banner at bottom of screen when offline:
"You're offline — changes will sync when connected"
Use connectivity_provider to watch state and show/hide banner.

## Acceptance Criteria
- [ ] ConnectivityService.init() called in main() after Hive init
- [ ] Log Program works with airplane mode ON — saves to Hive, shows success
- [ ] On reconnect, pending queue syncs automatically — no user action
- [ ] Logout shows warning dialog when offline
- [ ] Pending count visible in More tab (badge indicator)
- [ ] Session persists without re-login for up to 12 days
