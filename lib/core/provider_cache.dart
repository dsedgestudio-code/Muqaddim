import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keep a provider's value for a while after the last listener goes.
///
/// ── ⚠️ WHY THIS EXISTS: THE APP LOOKED LIKE IT HUNG ───────────────────────
/// Tab switching goes through `context.go` on separate top-level routes, with
/// no `StatefulShellRoute` — so leaving a tab DESTROYS it, and 181 of this
/// app's 185 providers auto-dispose the moment their last listener is gone.
///
/// The result was the same on every tab switch: the page transition played
/// beautifully over an empty skeleton, finished, and only then did the content
/// arrive from Supabase. Owner, 2026-09-06 — "clunkiness or hanging or getting
/// stuck, that is bad." The motion was never the problem; it had nothing to
/// move.
///
/// With this, coming back within [duration] paints immediately from the value
/// already in memory.
///
/// ── ⚠️ NOT `keepAlive: true`, AND THE DIFFERENCE MATTERS ──────────────────
/// A permanently-alive provider never refetches for the life of the app
/// session, so a figure changed by somebody else — or by this user on another
/// screen — is stale until something invalidates it by hand. That is a
/// correctness problem traded for a smoothness one.
///
/// A window instead: long enough to cover navigation, which takes seconds,
/// and short enough that leaving the app open on one screen and coming back
/// later still fetches. Three minutes is well past any tab switch and well
/// inside "I put the phone down".
///
/// ⚠️ NOT FOR LEDGERS OR ANYTHING WRITTEN THROUGH. Providers that already call
/// `refreshOnChange` are invalidated by realtime and can safely use this;
/// anything a screen writes to and immediately re-reads should keep its
/// existing lifecycle rather than serve its own stale answer back.
void cacheFor(Ref ref, [Duration duration = const Duration(minutes: 3)]) {
  final link = ref.keepAlive();
  final timer = Timer(duration, link.close);
  // The provider can still be disposed before the timer fires — a manual
  // `invalidate`, or the container going away. Leaving a live timer holding a
  // closure over a dead link is how a "harmless" cache becomes a leak.
  ref.onDispose(timer.cancel);
}
