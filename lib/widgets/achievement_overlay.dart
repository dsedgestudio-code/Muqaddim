import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import '../app/theme.dart';
import '../models/achievement.dart';
import 'geometric_pattern_overlay.dart';

/// Full-screen celebration for a MAJOR achievement (`is_major = true`).
///
/// The radiating pattern is centre-anchored and rotates slowly behind the
/// Lottie — that variant was drawn to be rotated about its centre without a
/// visible seam, unlike the tiling patterns.
///
/// CLAUDE.md rule 8: one animation at a time. The queue decides when this
/// shows; [onDismissed] hands control back.
class AchievementOverlay extends StatefulWidget {
  final Achievement achievement;
  final VoidCallback onDismissed;

  const AchievementOverlay({
    required this.achievement,
    required this.onDismissed,
    super.key,
  });

  @override
  State<AchievementOverlay> createState() => _AchievementOverlayState();
}

class _AchievementOverlayState extends State<AchievementOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lottie;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _lottie = AnimationController(vsync: this)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish();
      });

    // A full-screen overlay that cannot be escaped is far worse than one that
    // leaves early, so it always closes even if the Lottie never completes.
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && !_done) _finish();
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDismissed();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // ⚠️ SAME REASON AS `AchievementBanner` — see the long note there. This is
    // the OTHER overlay `RoleShell` mounts outside the Scaffold's Material, so
    // without this its text inherits the double yellow underline too.
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
      liveRegion: true,
      label: 'Achievement unlocked: ${widget.achievement.name}. '
          '${widget.achievement.description ?? ''}',
      child: GestureDetector(
        // Tap anywhere to dismiss — never trap someone in a celebration.
        onTap: _finish,
        child: ColoredBox(
          color: context.deep.withValues(alpha: 0.96),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: _Radiating(animate: !reduceMotion),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // AUDIT FIX [PASS 6]: the Lottie repaints every frame, and it
                  // sits over a continuously rotating _Radiating burst — two
                  // animations that would otherwise repaint each other.
                  RepaintBoundary(
                    child: Lottie.asset(
                      widget.achievement.lottieAsset,
                      controller: _lottie,
                      width: 220,
                      onLoaded: (c) {
                        _lottie
                          ..duration = c.duration
                          ..forward();
                      },
                      errorBuilder: (_, __, ___) {
                        WidgetsBinding.instance
                            .addPostFrameCallback((_) => _finish());
                        return Icon(Icons.emoji_events,
                            size: 120, color: context.accentSoft);
                      },
                    ),
                  ),
                  const SizedBox(height: spaceLarge),
                  Text(
                    'Achievement Unlocked',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.accentSoft, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: spaceSmall),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: spaceXL),
                    child: Text(
                      widget.achievement.name,
                      style: AppTextStyles.displayLarge
                          .copyWith(color: context.onHeader),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (widget.achievement.description != null) ...[
                    const SizedBox(height: spaceSmall),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: spaceXL),
                      child: Text(
                        widget.achievement.description!,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: context.onHeader.withValues(alpha: 0.75),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  @override
  void dispose() {
    _lottie.dispose();
    super.dispose();
  }
}

/// The slowly rotating burst behind the celebration.
class _Radiating extends StatelessWidget {
  final bool animate;
  const _Radiating({required this.animate});

  @override
  Widget build(BuildContext context) {
    const pattern = GeometricPatternOverlay(
      opacity: 0.30,
      variant: PatternVariant.radiate,
    );
    if (!animate) return pattern;
    return pattern
        .animate(onPlay: (c) => c.repeat())
        .rotate(duration: 24.seconds, begin: 0, end: 1);
  }
}
