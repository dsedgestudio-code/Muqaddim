import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/connectivity_provider.dart';

/// ⚠️ THE BUG THIS EXISTS FOR: the app told everyone they were offline.
///
/// `onConnectivityChanged` emits only when connectivity CHANGES, so from launch
/// until something actually changed the stream produced nothing, `valueOrNull`
/// was null, and `isOnline` — which treated null as offline — returned false.
/// The banner sat there over a working connection on every platform, not just
/// the web.
///
/// Both halves matter and both are asserted here: the provider must seed the
/// current state, and `isOnline` must not read "not known yet" as "no network".
void main() {
  ProviderContainer withStream(Stream<ConnectivityResult> s) {
    final c = ProviderContainer(
      overrides: [connectivityProvider.overrideWith((ref) => s)],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('isOnline', () {
    test('an unresolved stream does NOT read as offline', () {
      // Exactly the launch state: subscribed, nothing emitted yet. This is the
      // assertion that fails on the old implementation.
      final c = withStream(const Stream<ConnectivityResult>.empty());
      expect(c.read(isOnlineProvider), isTrue);
    });

    test('a pending stream does not read as offline either', () {
      // A stream that will emit, but has not yet — the real launch race rather
      // than the degenerate empty case.
      final c = withStream(StreamController<ConnectivityResult>().stream);
      expect(c.read(isOnlineProvider), isTrue);
    });

    test('none is offline', () async {
      final c = withStream(Stream.value(ConnectivityResult.none));
      await c.read(connectivityProvider.future);
      expect(c.read(isOnlineProvider), isFalse);
    });

    for (final r in [
      ConnectivityResult.wifi,
      ConnectivityResult.mobile,
      ConnectivityResult.ethernet,
      // The web reports this rather than naming a transport, and it must not
      // be mistaken for "no network".
      ConnectivityResult.other,
    ]) {
      test('${r.name} is online', () async {
        final c = withStream(Stream.value(r));
        await c.read(connectivityProvider.future);
        expect(c.read(isOnlineProvider), isTrue);
      });
    }

    test('going offline then back is followed both ways', () async {
      final ctrl = StreamController<ConnectivityResult>.broadcast();
      final c = withStream(ctrl.stream);

      // ⚠️ THE SUBSCRIPTION IS PART OF THE TEST SETUP, not decoration. These
      // providers are autoDispose: with nothing listening, each `read` builds a
      // fresh instance that re-subscribes to the stream and therefore misses
      // everything already emitted. Holding one listener is what makes this
      // measure a transition rather than three unrelated first reads.
      c.listen(isOnlineProvider, (_, __) {}, fireImmediately: true);

      ctrl.add(ConnectivityResult.wifi);
      await pumpEventQueue();
      expect(c.read(isOnlineProvider), isTrue);

      ctrl.add(ConnectivityResult.none);
      await pumpEventQueue();
      expect(c.read(isOnlineProvider), isFalse);

      ctrl.add(ConnectivityResult.mobile);
      await pumpEventQueue();
      expect(c.read(isOnlineProvider), isTrue);

      await ctrl.close();
    });
  });
}
