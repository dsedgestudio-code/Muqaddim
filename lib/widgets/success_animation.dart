import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../app/theme.dart';

/// Which celebration to play. CLAUDE.md rule 5 requires one on every form
/// submission; the Rudad variant marks the month's significant action.
enum SuccessKind {
  /// Any form submission.
  general('assets/lottie/success_check.json'),

  /// A Rudad was filed.
  rudad('assets/lottie/rudad_submitted.json'),

  /// A streak milestone was reached.
  streak('assets/lottie/streak_milestone.json');

  final String asset;
  const SuccessKind(this.asset);
}

/// Full-screen Lottie overlay shown after a successful submission.
///
/// Calls [onComplete] when the animation finishes. It is also called if the
/// Lottie fails to load or never reports a duration — otherwise a missing
/// asset would leave the user staring at a frozen overlay with no way out.
class SuccessAnimation extends StatefulWidget {
  final VoidCallback onComplete;
  final SuccessKind kind;
  final String? message;

  const SuccessAnimation({
    required this.onComplete,
    this.kind = SuccessKind.general,
    this.message,
    super.key,
  });

  @override
  State<SuccessAnimation> createState() => _SuccessAnimationState();
}

class _SuccessAnimationState extends State<SuccessAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      });

    // Safety net: if the asset never loads, do not trap the user.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_done) _finish();
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // ⚠️ THIS OVERLAY MUST NOT OVERFLOW, AND IT COULD.
    //
    // The Lottie was sized `width: 160` with NO height. Lottie then takes its
    // height from the composition's aspect ratio — so a tall composition
    // returns a tall box, into a `Column` sitting in a `Center` that has no
    // room to give. Add a message that grows with the reader's text size and
    // the column runs past the bottom of the screen, which is the yellow-and-
    // black stripes seen after assigning a role.
    //
    // Three changes, so the overlay is bounded whatever the asset turns out to
    // be: the art is boxed to 160x160 and letterboxed inside it, the whole
    // stack scrolls rather than overflowing, and the message is capped.
    return ColoredBox(
      color: theme.colorScheme.surface.withValues(alpha: 0.92),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(spaceScreen),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // AUDIT FIX [PASS 6]: the Lottie repaints every frame. Without a
              // boundary it drags the tinted full-screen overlay it sits on into
              // each of those repaints.
              RepaintBoundary(
                child: Lottie.asset(
                  widget.kind.asset,
                  controller: _controller,
                  // Both dimensions, plus contain: the box is fixed and the
                  // composition letterboxes inside it, whatever shape it is.
                  width: 160,
                  height: 160,
                  fit: BoxFit.contain,
                  onLoaded: (comp) {
                    _controller
                      ..duration = comp.duration
                      ..forward();
                  },
                  errorBuilder: (_, __, ___) {
                    // Never leave the overlay stuck on a missing asset.
                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => _finish());
                    return Icon(
                      Icons.check_circle_rounded,
                      size: 96,
                      color: context.highlight,
                    );
                  },
                ),
              ),
              if (widget.message != null) ...[
                const SizedBox(height: spaceStandard),
                Text(
                  widget.message!,
                  style: AppTextStyles.headlineMedium
                      .copyWith(color: theme.colorScheme.onSurface),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
