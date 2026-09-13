import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';

/// The white card under the header: one ring, one headline, one way in.
///
/// It answers the single question the role opens the app to ask — "how much of
/// this month is done?" — and nothing else. A second number on this card is a
/// second question, and then it is a dashboard rather than an answer.
///
/// The ring animates from zero on build. It is the only motion on the page at
/// rest, which is what makes it read as the thing to look at (rule 8: one
/// animation at a time).
class ProgressCard extends StatelessWidget {
  /// 0.0–1.0.
  final double value;

  /// The bold line: "Organization", "This Circle", "Your Attendance".
  final String title;

  /// The quiet line under it: what the percentage is OF.
  final String subtitle;

  /// Overrides the ring colour. Defaults to the theme accent, going amber
  /// under [warnBelow].
  final Color? color;

  /// Below this fraction the ring turns amber. Null disables the warning.
  final double? warnBelow;

  final VoidCallback? onTap;

  const ProgressCard({
    required this.value,
    required this.title,
    required this.subtitle,
    this.color,
    this.warnBelow = 1.0,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final pct = value.clamp(0.0, 1.0);
    final ring = color ??
        (warnBelow != null && pct < warnBelow! ? colorWarning : colorSuccess);

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceSmall),
      child: Material(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        child: InkWell(
          borderRadius: BorderRadius.circular(radiusCard),
          onTap: onTap == null
              ? null
              : () {
                  AppFeedback.tap();
                  onTap!();
                },
          child: Container(
            padding: const EdgeInsets.all(spaceStandard),
            decoration: BoxDecoration(
              // ⚠️ The fill has to be HERE, not only on the Material above.
              // A BoxDecoration paints its shadows first and its fill second;
              // with no fill, the blurred shadow was being drawn straight over
              // the white Material underneath, which turned the whole card a
              // dirty lavender-grey instead of leaving the wash outside it.
              // Invisible at one faint shadow layer, immediately obvious once
              // the elevation system gained its second.
              color: context.cardSurface,
              borderRadius: BorderRadius.circular(radiusCard),
              border: Border.all(color: context.hairline),
              boxShadow: context.shadowCard,
            ),
            child: Row(
              children: [
                ProgressRing(value: pct, color: ring),
                const SizedBox(width: spaceStandard),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.chevron_right, color: context.textSecondary),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(delay: 120.ms, duration: 380.ms).slideY(
          begin: 0.08,
          end: 0,
          curve: Curves.easeOutCubic,
        );
  }
}

/// A percentage ring with the number in the middle.
///
/// Hand-painted rather than a `CircularProgressIndicator`: that widget cannot
/// give the track and the arc different stroke weights or round the arc's cap,
/// and those two details are most of why this reads as designed rather than
/// as a loading spinner someone stopped.
class ProgressRing extends StatelessWidget {
  final double value;
  final Color color;

  /// 56 inside a ProgressCard; the budgets header wants it larger, because
  /// there it IS the headline rather than a marker beside one.
  final double size;

  const ProgressRing({
    required this.value,
    required this.color,
    this.size = 56,
    super.key,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value),
          duration: 900.ms,
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(
            painter: _RingPainter(
              value: v,
              color: color,
              track: context.insetSurface,
            ),
            child: Center(
              child: Text(
                '${(v * 100).round()}%',
                style: AppTextStyles.labelLarge.copyWith(
                  color: context.textPrimary,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  // Scales with the ring. Left fixed, a 96pt ring would hold
                  // a 15pt number rattling around inside it.
                  fontSize: size <= 56 ? null : size * 0.24,
                ),
              ),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  final Color track;

  const _RingPainter({
    required this.value,
    required this.color,
    required this.track,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 5.0;
    final rect = Offset.zero & size;
    final centre = rect.center;
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke - 1.5
        ..color = track,
    );

    if (value <= 0) return;

    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius),
      -math.pi / 2, // 12 o'clock
      2 * math.pi * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}
