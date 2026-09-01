import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Re-run a provider whenever a table changes underneath it.
///
/// ⚠️ BUILD_16 §6 asks for realtime wall posts and announcements and the app
/// had NO realtime of any kind — not one `.stream()`, not one channel. A post
/// appeared when you pulled to refresh, and not before.
///
/// INVALIDATE, DON'T PATCH. Supabase's `.stream()` cannot do an embedded join,
/// and every list in this app needs one — a wall post is worthless without
/// `profiles(full_name)`. So the change event is treated purely as a signal
/// that something moved, and the existing query (joins and all) re-runs. One
/// extra round trip per change, against a wall that sees a handful of posts a
/// day, in exchange for never having two code paths that build the same list.
///
/// Realtime applies RLS to the change feed, so a subscriber is told only about
/// rows it could already SELECT. This widens nothing.
///
/// Call from inside a provider's `build`. The channel is torn down with the
/// provider, so a screen nobody is looking at holds no socket.
void refreshOnChange(
  Ref ref, {
  required String table,
  /// Restricts the subscription server-side, e.g. `circle_id=eq.<uuid>`.
  /// Without one, every wall post in the org wakes every subscriber up — RLS
  /// would refuse the DATA, but the wake-up still costs a needless re-query.
  PostgresChangeFilter? filter,
}) {
  final channel = supabase
      .channel('refresh:$table:${filter?.value ?? 'all'}:${identityHashCode(ref)}')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: filter,
        callback: (_) => ref.invalidateSelf(),
      )
      .subscribe();

  ref.onDispose(() => supabase.removeChannel(channel));
}

/// `column=eq.value`, the only filter shape this app uses.
///
/// The long-hand constructor is four lines and reads the same every time, and
/// a subscription quietly watching the wrong column looks exactly like one
/// that works — nothing errors, the screen simply never updates. Naming the
/// column once at the call site is harder to get wrong.
PostgresChangeFilter eqFilter(String column, String value) =>
    PostgresChangeFilter(
        type: PostgresChangeFilterType.eq, column: column, value: value);
