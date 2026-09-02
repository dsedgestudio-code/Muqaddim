import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Muqaddim's mark — an eight-point khatam star.
///
/// ── WHY THIS AND NOT THE JAMIYAT'S EMBLEM ─────────────────────────────────
///
/// The organisation's emblem — the shield with the crescent, the star and
/// «الله أكبر» — stays where it belongs: the login screen and the splash, at a
/// size where it can be read. It is not reduced to a launcher icon, because at
/// 48dp its calligraphy becomes a red smudge, and reproducing sacred text as
/// unreadable texture is worse than not reproducing it.
///
/// ── WHY A KHATAM STAR AND NOT A CRESCENT ──────────────────────────────────
///
/// A crescent is what every app in this category reaches for, and a mark that
/// could belong to any of them is the failure mode to avoid. This shape is
/// already **the app's own**: `pattern_geo.svg` is an eight-fold khatam
/// lattice and `pattern_hero.svg` an octagon tessellation, and one or the other
/// sits behind every hero card and empty state in the product. Promoting the
/// app's existing motif to its mark is the one move that cannot read as
/// borrowed.
///
/// ── THE GEOMETRY IS REAL ──────────────────────────────────────────────────
///
/// The classical Rub el Hizb construction: two squares sharing a centre, one
/// rotated 45° against the other. Their union is an eight-point star whose
/// outer vertices sit at every 45°, and whose inner vertices fall where the
/// squares' edges cross.
///
/// That inner radius is not eyeballed. A square of circumradius R has its edge
/// at the apothem R/√2. The crossing at 22.5° satisfies r·cos(22.5°) = R/√2,
/// so **r = R / (√2 · cos 22.5°) = 0.76537 R** — a deliberately fat star, which
/// is why it survives being 29dp wide on a launcher where a spiky one would
/// break up.
///
/// ── AND WHAT THE CENTRE MEANS ─────────────────────────────────────────────
///
/// The centre is not ornament. A centre with eight directions
/// around it is the organisation's own shape — a Nazim, and the circles held
/// around them — and it is what stops the mark reading as a solid lump at
/// small size. It carries the app's accent so the icon shares a colour with
/// the product it opens.
class AppMark extends StatelessWidget {
  final double size;

  /// Draws only the star and its centre, on nothing.
  ///
  /// Android's adaptive icon composites a foreground over a separate
  /// background layer, so the two have to be renderable apart.
  final bool foregroundOnly;

  const AppMark({required this.size, this.foregroundOnly = false, super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: AppMarkPainter(foregroundOnly: foregroundOnly),
        ),
      );
}

class AppMarkPainter extends CustomPainter {
  /// Draws only the star and its centre, on nothing. Android's adaptive icon
  /// composites a foreground over a separate background layer, so the two have
  /// to be renderable apart.
  final bool foregroundOnly;

  /// One flat silhouette for Android 13's themed icons.
  ///
  /// ⚠️ THE SYSTEM TINTS THIS ONE COLOUR, so the cyan diamond would vanish into
  /// the star and leave a blob. It is punched out as a HOLE instead, which is
  /// the only way the construction survives having its palette taken away.
  final bool monochrome;

  const AppMarkPainter({
    this.foregroundOnly = false,
    this.monochrome = false,
  });

  /// Where the crossing points of the two squares fall. Derived, not chosen —
  /// see the class comment.
  static final double innerRatio = 1 / (math.sqrt2 * math.cos(math.pi / 8));

  /// ⚠️ THE SAFE ZONE IS WHAT SIZES THIS MARK. An Android adaptive icon is
  /// 108dp and every launcher masks it — circle, squircle, rounded square — so
  /// only the centre **66dp** is guaranteed to survive. 66/108 = 0.611, and the
  /// star is drawn just inside that at 0.58 so its points are never shaved by
  /// a rounder mask than the one being designed against.
  static const double markDiameter = 0.58;

  /// The centre square, as a fraction of the star's own circumradius.
  ///
  /// ⚠️ A SQUARE, AND NOT THE OCTAGON THIS STARTED AS. The first render put a
  /// regular octagon at the centre, and at 48dp the result read as a **settings
  /// gear** — stubby points around a round hub is exactly a gear's silhouette,
  /// and an app icon mistaken for a system glyph has failed before anybody
  /// opens it.
  ///
  /// A square rotated to sit on its point is not a hub. It also says something
  /// true: this star IS two squares, and the centre one names the construction
  /// rather than hiding it.
  static const double centreRatio = 0.49;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * markDiameter / 2;

    if (!foregroundOnly) {
      // The product's own header gradient, not a decorative one: navy at the
      // top-left falling to ocean, exactly as every dashboard hero is painted.
      // An icon that shares its ground with the screen it opens is the whole
      // job of an icon.
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colorNavy, colorPrimary],
          ).createShader(Offset.zero & size),
      );

      // ⚠️ THE GHOST STAR — the owner's refinement, and the best idea in it.
      //
      // A second khatam at 1.42× the mark, stroked at 7% white, running off
      // past the edge of the tile. It says the star is one node of a lattice
      // that continues rather than a badge sitting on a square, which is
      // exactly what `pattern_geo` does on every empty state in the app.
      //
      // It lives on the BACKGROUND layer deliberately. It is texture, so being
      // cropped by a launcher's mask costs nothing — whereas putting it in the
      // foreground would push real content outside the safe zone.
      canvas.drawPath(
        _star(c, r * 1.42),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * 0.006
          ..color = colorWhite.withValues(alpha: 0.07),
      );
    }

    if (monochrome) {
      // `evenOdd`, so the inner square subtracts from the star rather than
      // sitting on top of it.
      canvas.drawPath(
        Path.from(_star(c, r))
          ..addPath(_centreSquare(c, r * centreRatio), Offset.zero)
          ..fillType = PathFillType.evenOdd,
        Paint()..color = colorWhite,
      );
      return;
    }

    // A real shadow: offset down and blurred, cast by a light above. Not the
    // symmetric halo that gets used as a substitute for one — that reads as a
    // glow, and the owner rejects glow.
    //
    // It is what lifts the star off the ground rather than letting it sit flat
    // on it, and at 48dp it survives as a hairline of separation on the lower
    // edge, which is the only place it is doing any work.
    canvas.drawPath(
      _star(c.translate(0, size.shortestSide * 0.008), r),
      Paint()
        ..color = const Color(0xFF001233).withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          size.shortestSide * 0.012,
        ),
    );

    canvas.drawPath(_star(c, r), Paint()..color = colorWhite);

    // The diamond takes the accent as a gradient rather than a flat fill: cyan
    // at the top-left corner falling to ocean at the bottom-right, lit from the
    // same direction as the ground behind it and the shadow above. One light
    // source for the whole mark.
    final diamond = _centreSquare(c, r * centreRatio);
    canvas.drawPath(
      diamond,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colorAccent, colorPrimary],
        ).createShader(diamond.getBounds()),
    );
  }

  /// Sixteen vertices: eight points at [r], eight crossings at `r · 0.765`,
  /// alternating every 22.5°.
  Path _star(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final radius = i.isEven ? r : r * innerRatio;
      // Start at -90° so a point sits at the top. A star resting on a flat
      // edge reads as tilted, and the eye is unforgiving about it at 48dp.
      final a = -math.pi / 2 + i * math.pi / 8;
      final p = Offset(c.dx + radius * math.cos(a), c.dy + radius * math.sin(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  /// One of the two squares the star is made of, shrunk and centred.
  ///
  /// Its vertices sit at top, right, bottom and left — the same four bearings
  /// as four of the star's own points — so it lines up with the construction
  /// instead of floating inside it.
  Path _centreSquare(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final a = -math.pi / 2 + i * math.pi / 2;
      final p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(AppMarkPainter old) =>
      old.foregroundOnly != foregroundOnly || old.monochrome != monochrome;
}

/// The adaptive icon's background layer: the ground, with no mark on it.
class AppMarkBackgroundPainter extends CustomPainter {
  const AppMarkBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colorNavy, colorPrimary],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(AppMarkBackgroundPainter old) => false;
}
