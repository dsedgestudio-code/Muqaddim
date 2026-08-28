import 'dart:async';

import 'package:flutter/widgets.dart';

/// Collapses a burst of calls into the last one.
///
/// Every search box in the app rebuilds its screen on each keystroke, and the
/// borrower search fires a network round trip per character — typing
/// "Muhammad" sent seven RPCs and threw six of the answers away. This waits
/// for the typing to stop instead.
///
/// ⚠️ MUST BE DISPOSED. It holds a live [Timer]; a pending one that fires
/// after its State is gone calls back into a dead widget. Every owner disposes
/// it alongside its controllers.
class Debouncer {
  /// 350ms: long enough to swallow a fast typist's burst, short enough that
  /// the pause before results does not read as the app having missed the tap.
  final Duration delay;

  Timer? _timer;

  Debouncer({this.delay = const Duration(milliseconds: 350)});

  /// Runs [action] once the calls stop for [delay]. A new call replaces any
  /// pending one, so only the last query in a burst is ever run.
  void call(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  /// Drops a pending call without running it. For "the user cleared the box"
  /// — the empty state must show immediately, not 350ms later.
  void cancel() => _timer?.cancel();

  void dispose() => _timer?.cancel();
}
