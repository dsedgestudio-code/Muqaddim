import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../app/theme.dart';

/// Every Lottie in the app, played the same way — SUGGESTIONS S1.2.
///
/// ── WHAT THIS EXISTS TO STOP ──────────────────────────────────────────────
///
/// `success_animation.dart` had to learn three things the hard way, and each
/// one is invisible until it bites:
///
///   * **A Lottie sized on one axis takes its other axis from the composition.**
///     `width: 160` with no height returns whatever shape the artwork is, and a
///     tall one overflowed a `Column` inside a `Center` — the yellow-and-black
///     stripes seen after assigning a role. Both dimensions, always, with
///     `BoxFit.contain` so the art letterboxes instead of stretching.
///   * **A Lottie repaints every frame.** Without a `RepaintBoundary` it drags
///     whatever it sits on into each of those repaints — on the cheapest
///     Android that is the difference between a smooth tick and a stutter.
///   * **A missing asset must never trap anyone.** `errorBuilder` degrades to a
///     plain icon rather than an empty box, so a JSON that failed to ship
///     costs a flourish and not a screen.
///
/// New placements should not have to rediscover those. `SuccessAnimation` keeps
/// its own copy because it also owns a full-screen overlay and a completion
/// timeout; this is for the small inline ones.
class LottiePlayer extends StatefulWidget {
  final String asset;
  final double size;

  /// Loops until disposed. For "working" states — never for a confirmation,
  /// which should finish and get out of the way.
  final bool repeat;

  /// Driven from outside, for animations that represent a STATE rather than an
  /// event: the month-close lock sits at one end or the other and animates
  /// between them. Ignored when [repeat] is true.
  final AnimationController? controller;

  /// Shown if the JSON is missing or unreadable.
  final IconData fallbackIcon;
  final Color? fallbackColor;

  /// Called once the animation finishes. Never called for [repeat], and called
  /// on an asset failure too, so a caller waiting on it is not left hanging.
  final VoidCallback? onComplete;

  const LottiePlayer({
    required this.asset,
    required this.size,
    this.repeat = false,
    this.controller,
    this.fallbackIcon = Icons.check_circle_rounded,
    this.fallbackColor,
    this.onComplete,
    super.key,
  });

  @override
  State<LottiePlayer> createState() => _LottiePlayerState();
}

class _LottiePlayerState extends State<LottiePlayer>
    with SingleTickerProviderStateMixin {
  AnimationController? _own;
  bool _finished = false;

  /// The externally supplied controller, or the one made here for a play-once.
  AnimationController? get _effective => widget.controller ?? _own;

  @override
  void initState() {
    super.initState();
    // A repeating player needs no controller — `Lottie`'s own `repeat: true`
    // drives it. A controlled one was handed a controller. Only play-once has
    // to make its own.
    if (!widget.repeat && widget.controller == null) {
      _own = AnimationController(vsync: this)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _finish();
        });
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onComplete?.call();
  }

  @override
  void dispose() {
    // Only the one this widget made. Disposing a caller's controller would
    // break the next play.
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Lottie.asset(
          widget.asset,
          controller: widget.repeat ? null : _effective,
          repeat: widget.repeat,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.contain,
          onLoaded: (composition) {
            final c = _effective;
            if (c == null) return;
            c.duration = composition.duration;
            // A controlled player is positioned by its owner, not started.
            if (widget.controller == null) c.forward();
          },
          errorBuilder: (_, __, ___) {
            // Post-frame: a caller may pop or setState on completion, and doing
            // that during a build is an error in itself.
            WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
            return Icon(
              widget.fallbackIcon,
              size: widget.size * 0.8,
              color: widget.fallbackColor ?? context.accent,
            );
          },
        ),
      );
}

/// Parse and cache a composition before anything needs to draw it.
///
/// ⚠️ THE COST IS THE PARSE, NOT THE PLAYBACK, AND UNTIL IT FINISHES THE
/// ANIMATION IS SIMPLY ABSENT. A Lottie is JSON; the library decodes the whole
/// file before it can paint frame one, and `Lottie.asset` renders NOTHING in
/// the meantime — not a fallback, not a box. So an asset that arrives late
/// does not look like it is loading, it looks like it was never there.
///
/// That is what happened to the podium wreaths: the leaderboard's laurels are
/// pinned to their last frame, so there is no animation to notice, and on a
/// run where the parse lost the race to the first paint the champion simply
/// appeared bare. Two captures of the same screen, one with wreaths and one
/// without, from identical code.
///
/// Called when a screen MOUNTS, the parse overlaps the query that screen is
/// waiting on, and the artwork is ready by the time there is anything to put
/// it behind.
///
/// Safe to call repeatedly: once per asset per session, then a set lookup.
/// Errors are swallowed on purpose — a warm-up is an optimisation, and one
/// that cannot warm must not take down the screen it was helping.
void warmLottie(String asset) {
  if (!_warmed.add(asset)) return;
  AssetLottie(asset).load().then((_) {}, onError: (_, __) {});
}

final Set<String> _warmed = <String>{};
