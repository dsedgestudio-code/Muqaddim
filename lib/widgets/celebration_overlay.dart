import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import 'lottie_player.dart';

/// A large, screen-centred flourish that does not block anything.
///
/// ── ⚠️ WHY NOT `SuccessAnimation`, WHICH ALREADY EXISTS ───────────────────
/// That one paints a 92%-opaque scrim over the whole screen and holds it for
/// up to three seconds. It is right for a form submission — filing a Rudad,
/// assigning a role — where the act is deliberate, rare, and the person is
/// meant to stop and see that it landed.
///
/// Logging a prayer is none of those. It happens five times a day, it takes
/// one tap, and people log two in a row at Maghrib. An opaque takeover per tap
/// would be in the way four times out of five, and it would swallow the second
/// tap entirely.
///
/// ── ⚠️ AND WHY NOT THE 48px ONE OVER THE CHIP ─────────────────────────────
/// That is what this replaces. Owner, 2026-09-06: the flourish "was running
/// [on] the small mark buttons, not on the screen — it should be on the screen
/// so it feels good to mark them". A 48-pixel animation inside a chip the same
/// size is not a celebration, it is a busy tick.
///
/// So: full-screen and large, no scrim, and completely transparent to input.
abstract final class CelebrationOverlay {
  /// Parse and cache a composition before it is needed.
  ///
  /// ⚠️ THE COST IS THE PARSE, NOT THE PLAYBACK. A Lottie is JSON, and the
  /// library decodes the whole file before it can draw frame one — so a large
  /// asset stutters on FIRST use and is smooth ever after. Calling this while
  /// the screen is idle moves that one-off cost off the interaction.
  ///
  /// Safe to call repeatedly: the library caches by asset key, so later calls
  /// are a map lookup. Errors are swallowed deliberately — a warm-up is an
  /// optimisation, and one that fails must not take a screen down with it.
  static void warm(String asset) {
    // Once per session. `initState` runs on every mount of the card, and a
    // dashboard rebuilt on every tab return would otherwise re-enter the
    // library's loader each time for nothing.
    if (!_warmed.add(asset)) return;
    AssetLottie(asset).load().then((_) {}, onError: (_, __) {});
  }

  static final Set<String> _warmed = <String>{};
  /// The one playing right now, if any.
  ///
  /// ⚠️ ONE AT A TIME, REPLACED RATHER THAN STACKED. Marking two prayers in
  /// quick succession is the normal case, and two overlapping copies of the
  /// same animation at different points in their timelines reads as a glitch.
  static OverlayEntry? _current;

  /// Play [asset] over the whole screen, then clean up.
  ///
  /// Safe to call from a widget that may be disposed before it finishes — the
  /// entry belongs to the Overlay, not to the caller.
  static void play(
    BuildContext context, {
    required String asset,
    double size = 220,
    IconData fallbackIcon = Icons.check_circle_rounded,
  }) {
    final overlay = Overlay.maybeOf(context);
    // No Overlay above this widget — nothing to insert into, and a celebration
    // is never worth throwing over.
    if (overlay == null) return;

    _current?.remove();
    _current = null;

    late final OverlayEntry entry;
    var removed = false;
    void remove() {
      if (removed) return;
      removed = true;
      if (identical(_current, entry)) _current = null;
      entry.remove();
    }

    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        // ⚠️ THE WHOLE POINT. The screen underneath stays live through the
        // flourish, so the next prayer can be logged immediately and nothing
        // behind it is unreachable while it plays.
        child: Center(
          child: LottiePlayer(
            asset: asset,
            size: size,
            fallbackIcon: fallbackIcon,
            onComplete: remove,
          ),
        ),
      ),
    );

    overlay.insert(entry);

    // ⚠️ A SAFETY NET, BECAUSE A LEAKED ENTRY IS PERMANENT. `LottiePlayer`
    // calls `onComplete` on a missing asset too, but an entry that never
    // reports would sit on top of the app until it is force-quit — with
    // `IgnorePointer` making it invisible to every attempt to dismiss it.
    Future.delayed(const Duration(seconds: 4), remove);
  }
}
