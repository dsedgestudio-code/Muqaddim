import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/splash/splash_screen.dart';

/// The splash must RELEASE — SUGGESTIONS S1.1.
///
/// ⚠️ THE BUG THIS EXISTS FOR WAS INVISIBLE TO EVERY OTHER TEST. The router's
/// `redirect` reads `splashCompleteProvider` with `ref.read`, which does not
/// subscribe. Flipping the flag when the animation finished therefore changed
/// nothing GoRouter could see, and the app sat on the splash forever — with a
/// clean `flutter analyze` and a green suite, because nothing drove the router.
///
/// `read` in `redirect` is still right: `watch` there would rebuild the whole
/// router and discard the navigation stack. What was missing is that
/// `_ProfileRefresh` — the `refreshListenable` — has to listen to every value
/// the redirect branches on, and it was listening to only one of the two.
///
/// This asserts the property directly: a listener on the provider fires when
/// the splash completes. If someone drops that subscription, or makes the
/// notifier set state without changing it, this goes red.
void main() {
  test('completing the splash notifies listeners', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    var notifications = 0;
    final sub = container.listen<bool>(
      splashCompleteProvider,
      (_, __) => notifications++,
      fireImmediately: false,
    );
    addTearDown(sub.close);

    expect(container.read(splashCompleteProvider), isFalse,
        reason: 'the gate must start closed, or a cold start skips the splash');

    container.read(splashCompleteProvider.notifier).done();

    expect(container.read(splashCompleteProvider), isTrue);
    expect(notifications, 1,
        reason: 'the router refreshes off this notification. No notification '
            'means the redirect never re-runs and the splash never ends.');
  });

  test('the flag is keepAlive — it does not reset when nothing watches it', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(splashCompleteProvider.notifier).done();
    expect(container.read(splashCompleteProvider), isTrue);

    // An auto-disposed provider would rebuild to `false` here, and the splash
    // would replay on the way back from any screen that dropped the last
    // listener. Reading it again after everything has let go is the cheapest
    // way to catch that.
    expect(container.read(splashCompleteProvider), isTrue,
        reason: 'splashCompleteProvider must be keepAlive, or the splash '
            'replays mid-session');
  });

  /// ⚠️ THE TWO TESTS ABOVE DO NOT CATCH THE REAL BUG, and I checked: they pass
  /// with the router fix reverted. They assert the provider notifies, which
  /// Riverpod does on its own. The actual failure was that the ROUTER never
  /// subscribed, and a provider test cannot see that.
  ///
  /// So this reads the source. `redirect` branches on two providers, and its
  /// `refreshListenable` has to listen to both — a redirect that branches on
  /// something nothing listens to simply never re-runs.
  test('the router refreshes on everything its redirect branches on', () {
    final source = File('lib/app/router.dart')
        .readAsStringSync()
        // `core.autocrlf=true` gives CRLF on Windows.
        .replaceAll('\r\n', '\n');

    // Everything the redirect reads to decide where to send someone.
    const branchedOn = ['splashCompleteProvider', 'currentProfileProvider'];

    // Each `ref.listen` and the text just after it. A regex over the generic
    // argument is the obvious approach and it is wrong: the real call is
    // `ref.listen<AsyncValue<Profile?>>(`, whose nested `>` defeats `[^>]+`.
    // Taking a window after each call site is boring and survives the types.
    final listened = <String>[];
    for (final m in RegExp(r'ref\.listen').allMatches(source)) {
      final end = (m.start + 160).clamp(0, source.length);
      listened.add(source.substring(m.start, end));
    }

    final missing = [
      for (final provider in branchedOn)
        if (!listened.any((window) => window.contains(provider))) provider,
    ];

    expect(missing, isEmpty,
        reason: 'the redirect branches on these, but `_ProfileRefresh` does '
            'not listen to them — so changing one will not make GoRouter '
            're-evaluate, and whatever the redirect was holding stays held. '
            'This is exactly how the splash came to never end.\n'
            '  ${missing.join('\n  ')}');
  });
}
