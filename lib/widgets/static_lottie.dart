import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// A Lottie held on one frame, for art that is a THING rather than an event.
///
/// ── ⚠️ THE LAST FRAME, NOT THE FIRST ──────────────────────────────────────
/// `Lottie.asset(animate: false)` renders progress 0, and every celebration
/// asset in this app begins empty — the medal, the laurel and the badge are
/// all drawn ON over the course of the animation. So `animate: false` gives a
/// widget that takes up its space and paints nothing at all, which is exactly
/// what shipped on the profile until a preview golden showed three labels
/// under three blank squares.
///
/// [progress] defaults to 1.0 for that reason. It is a position in an
/// animation, never a playback: the controller is created, set, and never
/// forwarded.
///
/// ── WHY NOT A PNG ─────────────────────────────────────────────────────────
/// One asset per honour means the badge on a profile and the animation at the
/// crowning cannot drift apart. A separately exported still is a second copy
/// of the same art, and the two only stay identical until somebody edits one.
class StaticLottie extends StatefulWidget {
  final String asset;
  final double size;

  /// Where in the animation to freeze. 1.0 is the finished artwork.
  final double progress;

  /// Drawn if the asset is missing or malformed, so a broken file reads as the
  /// right kind of thing rather than as a hole in the layout.
  final IconData fallbackIcon;
  final Color? fallbackColor;

  const StaticLottie({
    required this.asset,
    required this.size,
    this.progress = 1.0,
    this.fallbackIcon = Icons.workspace_premium_rounded,
    this.fallbackColor,
    super.key,
  });

  @override
  State<StaticLottie> createState() => _StaticLottieState();
}

class _StaticLottieState extends State<StaticLottie>
    with SingleTickerProviderStateMixin {
  late final AnimationController _held = AnimationController(vsync: this)
    ..value = widget.progress;

  @override
  void didUpdateWidget(StaticLottie old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress) _held.value = widget.progress;
  }

  @override
  void dispose() {
    _held.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Lottie.asset(
        widget.asset,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
        controller: _held,
        errorBuilder: (_, __, ___) => Icon(
          widget.fallbackIcon,
          size: widget.size * 0.8,
          color: widget.fallbackColor,
        ),
      ),
    );
  }
}
