import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../app/theme.dart';

/// The app's one content-entrance animation.
///
/// Rows, cards and sections fade up on the house curve, each one a beat behind
/// the last, so a screen resolves as a single settling movement instead of a
/// hard cut to a finished list.
///
/// Three rules keep this from turning into confetti:
///
/// 1. **It starts from nearly-there.** 10px of travel and 0.42s, not 40px and a
///    second. Entrance motion is read once and then endured for the rest of the
///    session; anything showier becomes a tax on every navigation.
/// 2. **Only the first screenful animates.** Past [_maxStaggered] the child is
///    returned untouched. This is not just about row 40 waiting two seconds to
///    appear — it is what makes the widget safe inside a paged list. When page
///    two is appended, `ListView.builder` rebuilds the rows around the seam,
///    and an animation wrapper there would replay a fade-in on rows the reader
///    is looking straight at. Rows beyond the opening window are never wrapped,
///    so there is nothing to replay.
/// 3. **Reduced motion means no motion.** Not "less" — the OS switch exists
///    because this kind of movement makes some people ill. The content simply
///    renders.
///
/// One line at the call site: `Entrance(index: i, child: row)`.
class Entrance extends StatelessWidget {
  /// Position in the list. Sets the delay.
  final int index;

  final Widget child;

  /// Extra delay before the whole group starts — for a section that should
  /// arrive after the band above it.
  final Duration offset;

  const Entrance({
    required this.index,
    required this.child,
    this.offset = Duration.zero,
    super.key,
  });

  /// Rows past this index are not animated at all. See rule 2 above.
  static const _maxStaggered = 8;

  @override
  Widget build(BuildContext context) {
    if (context.reducedMotion || index >= _maxStaggered) return child;

    final delay = offset + (motionStagger * index);

    return child
        .animate(delay: delay)
        .fadeIn(duration: motionSlow, curve: curveEmphasized)
        .slideY(
          begin: 0.06,
          end: 0,
          duration: motionSlow,
          curve: curveEmphasized,
        );
  }
}

/// Wraps the children of a [ListView] or [Column] so they arrive in sequence.
///
/// Use for a fixed set of sections. For a long or lazily-built list, wrap the
/// individual row in [Entrance] inside `itemBuilder` instead — mapping a
/// thousand-row list here would build every row up front and undo the whole
/// point of `ListView.builder`.
List<Widget> staggered(List<Widget> children, {Duration offset = Duration.zero}) =>
    [
      for (var i = 0; i < children.length; i++)
        Entrance(index: i, offset: offset, child: children[i]),
    ];
