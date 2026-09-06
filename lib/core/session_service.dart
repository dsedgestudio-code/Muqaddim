import 'package:flutter/material.dart';
import 'push_service.dart';

import '../app/theme.dart';
import 'offline_queue_service.dart';
import 'supabase_service.dart';

/// Session utilities.
class SessionService {
  /// Ask before signing out with work still queued or the radio off.
  ///
  /// ⚠️ CHANGED — this used to REFUSE to sign out while offline. BUILD_15 asks
  /// for a warning, not a block: "Logging out while offline means you will need
  /// internet to log back in. Continue?". Refusing outright strands anyone
  /// handing a phone over in a place with no signal.
  ///
  /// The queue count is the part that actually matters. Signing out does not
  /// clear the Hive queue, but the next person to sign in inherits it, so
  /// unsynced work is named explicitly rather than left as a surprise.
  static Future<bool> confirmSignOut(BuildContext context,
      {required bool isOnline}) async {
    final pending = OfflineQueueService.pendingCount;
    if (isOnline && pending == 0) return true;

    final lines = <String>[
      if (!isOnline)
        'You are offline. You will need an internet connection to sign back in.',
      if (pending > 0)
        '$pending change${pending == 1 ? '' : 's'} ${pending == 1 ? 'has' : 'have'} '
            'not reached the server yet. They stay on this device and sync the '
            'next time someone signs in here.',
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text(lines.join('\n\n')),
        actions: [
          // ⚠️ AUTOFOCUS ON THE SAFE ACTION — SUGGESTIONS 3C-4.
          //
          // The dialog landed focus on nothing, so a keyboard or a switch
          // reached "Sign out anyway" first. Signing out is the app's only
          // irreversible action for someone offline: the warning above may be
          // telling them their unsynced work has not reached the server, and
          // they cannot sign back in to recover it. The default target should
          // be the one that changes nothing.
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign out anyway',
                style: TextStyle(color: colorRed)),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  /// Confirm, then sign out.
  static Future<void> signOut(BuildContext context,
      {required bool isOnline}) async {
    if (!await confirmSignOut(context, isOnline: isOnline)) return;
    // ⚠️ BEFORE signOut, NOT AFTER. `unregister_device` still needs a session
    // to reach PostgREST; called afterwards it is an anonymous request, the
    // row survives, and the phone goes on ringing for someone who has left it.
    await PushService.unregister();
    await supabase.auth.signOut();
  }
}
