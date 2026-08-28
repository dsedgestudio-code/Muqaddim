import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../app/theme.dart';

/// A divider with a small khatam star at its centre.
///
/// Painted rather than drawn from the SVG assets: at this size those patterns
/// would scale down past legibility, and a painter costs no asset decode for a
/// line that repeats several times per screen.
class GeometricDivider extends StatelessWidget {
  final Color? color;
  final double height;

  const GeometricDivider({this.color, this.height = 24, super.key});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).dividerColor;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _DividerPainter(c)),
    );
  }
}

class _DividerPainter extends CustomPainter {
  final Color color;
  const _DividerPainter(this.color);

  /// Outer radius of the centre star.
  static const _r = 6.0;

  /// Inner vertices of a {8/2} star sit where two squares' edges cross:
  /// r_inner = r * 0.76537. Same construction as the pattern assets.
  static const _inner = _r * 0.76537;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final cx = size.width / 2;
    final cy = size.height / 2;
    const gap = _r + 8;

    canvas.drawLine(Offset(spaceScreen, cy), Offset(cx - gap, cy), paint);
    canvas.drawLine(
      Offset(cx + gap, cy),
      Offset(size.width - spaceScreen, cy),
      paint,
    );

    final path = Path();
    for (var i = 0; i < 16; i++) {
      final radius = i.isEven ? _r : _inner;
      final angle = i * 22.5 * math.pi / 180;
      final p = Offset(cx + radius * math.cos(angle), cy + radius * math.sin(angle));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _DividerPainter old) => old.color != color;
}
