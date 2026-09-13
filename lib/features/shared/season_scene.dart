import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/islamic_calendar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// DIRECTION CONTRACT — the regal folio, 2026-09-13. Fourth direction.
//
// WHAT EACH REJECTION ACTUALLY SAID, IN ORDER:
//
//   v1  an atmospheric night sky — glow, bloom, motes, a gradient horizon.
//       Rejected: four of the triggers TASTE names outright.
//   v2  a flat paper-cut poster — arch, crescent, two lanterns, corner
//       rosettes. Rejected hand-painted ("lines upon lines rather than proper
//       design"), then rejected again rebuilt on real vector artwork.
//   v3  an illuminated manuscript folio — a 16-fold shamsa in gold on lapis,
//       a ruled jadwal, a verse marker. Rejected: *"it lacks the royal and
//       regal vibe"*.
//
// v3 IS THE USEFUL REJECTION, AND IT IS NOT ABOUT THE SUBJECT. The owner then
// supplied two references, and they are the same world v3 was built in — deep
// teal, gold ornament, an arch, a medallion. What separates them from v3 is
// not WHAT is on the page. It is HOW MUCH, HOW HEAVY, and WHAT THE GOLD IS
// MADE OF:
//
//   · DENSITY. v3 drew one medallion and four hairline corners on an empty
//     field. The references pack the frame: mandalas cropped into corners with
//     five rings apiece, a damask over every square inch of ground, lanterns,
//     finials down the edges. Restraint reads as thrift here, and thrift is
//     the opposite of regal.
//
//   · WEIGHT. v3's ornament was 0.9–1.4px strokes. The references' gold is
//     thick, filled, structural — a frame you could lift. A hairline is a
//     diagram of an ornament.
//
//   · MATERIAL. v3's gold was ONE FLAT COLOUR, which is the tell of vector
//     clipart. Real gilding has a ramp: deep where a form turns away, bright
//     where it catches. Every piece of metal here is now filled from a
//     gradient across the palette's own two golds. That single change is most
//     of the distance between "designed" and "regal", and it costs no new
//     colour.
//
//   · DEPTH IN THE GROUND. v3's field was flat. Both references sit on a
//     radial vignette — lit in the middle, falling to near-black at the edges
//     — which is what makes teal read as velvet rather than as a fill. This is
//     a gradient, and v1 was rejected for gradients: the difference is that v1
//     used one to fake atmosphere behind a scene, and this one IS the ground
//     of the reference the owner chose. The brief wins over the pattern
//     warning.
//
// WHAT SURVIVES FROM v3: the geometry is still exact. Every mandala, arch,
//   petal and ray below is computed from a radius and an integer — no freehand
//   contour anywhere, because that is what made v2 read as doodling. Density
//   is bought with MORE CONSTRUCTION, never with a looser hand.
//
// SAME BOOK AS THE APP: the 8- and 16-fold khatam system the app prints at 8%
//   on every hero card, the app's own bundled faces, `spaceScreen` margins,
//   `curveEmphasized` motion. Ceremonial scale, the palette's own registers.
//
// CHOREOGRAPHY: the page is gilded, in the order a workshop works. The ground
//   lights and its damask comes up, the arch rises from the floor and its gold
//   fills, the corners bloom ring by ring, the lanterns drop and settle, the
//   keystone medallion's corona ignites in one sweep of the compass, the type
//   arrives. Then stillness, bar the sway of the lamps.
// ═══════════════════════════════════════════════════════════════════════════

/// The metal, the ground, and the ink one season is worked in.
@immutable
class Illumination {
  /// The lit centre of the ground — the season's own deep colour.
  final Color fieldLit;

  /// The ground at the edges, where the vignette falls away.
  final Color fieldDark;

  /// Metal in shadow: the deep end of the gilding ramp.
  final Color goldDeep;

  /// Metal in light: the bright end.
  final Color goldLight;

  /// Ink for the greeting and the verse.
  final Color ink;

  /// Ink for the translation.
  final Color inkSoft;

  const Illumination({
    required this.fieldLit,
    required this.fieldDark,
    required this.goldDeep,
    required this.goldLight,
    required this.ink,
    required this.inkSoft,
  });

  /// ⚠️ BOTH REGISTERS OF ONE PALETTE, WHICH IS WHY THIS IS NOT A NEW WORLD.
  ///
  /// The ground wants the season's *day* accent — Ramadan's #1B4D56 teal,
  /// Eid's #3F6350 green — because that is the colour the owner's references
  /// are built on, and the only rich mid-tone either palette owns. The metal
  /// and the falling edges want the *night* register. Reading both and naming
  /// the roles here is what keeps every value on this screen a token somebody
  /// already approved.
  factory Illumination.of(IslamicSeason season) {
    final day = SeasonPalette.resolve(season, Brightness.light);
    final night = SeasonPalette.resolve(season, Brightness.dark);

    return Illumination(
      fieldLit: day.accent,
      fieldDark: night.page,
      goldDeep: night.accent,
      goldLight: day.accentSoft,
      ink: night.textPrimary,
      inkSoft: night.textSecondary,
    );
  }

  /// The gilding ramp, as a shader across whatever it fills.
  ///
  /// ⚠️ THE SINGLE BIGGEST LEVER ON THIS SCREEN. Filled with one flat gold,
  /// every ornament below reads as vector clipart — which is precisely what
  /// "lacks the regal vibe" was describing. Real gold has a value ramp across
  /// a form. Five stops on the diagonal, alternating the palette's own two
  /// golds, and the same ornament reads as struck metal.
  ///
  /// ⚠️ ONE SHADER FOR THE WHOLE CANVAS, NOT ONE PER SHAPE. The highlight has
  /// to run continuously from the top-left corner mandala, through the arch,
  /// down to the bottom-right — as if one light were falling across one
  /// object. Giving each ornament its own ramp is the obvious way to build
  /// this and it is wrong: it lights every piece separately, which is what
  /// plastic looks like.
  Shader gild(Rect r) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [goldDeep, goldLight, goldDeep, goldLight, goldDeep],
        stops: const [0.0, 0.24, 0.5, 0.76, 1.0],
      ).createShader(r);
}

/// The folio the greeting is worked on.
class SeasonScene extends StatefulWidget {
  final IslamicSeason season;

  /// The greeting itself, laid inside the arch.
  final Widget child;

  const SeasonScene({
    required this.season,
    required this.child,
    super.key,
  });

  @override
  State<SeasonScene> createState() => _SeasonSceneState();
}

class _SeasonSceneState extends State<SeasonScene>
    with TickerProviderStateMixin {
  /// The gilding. Runs once: ground, frame, corners, lanterns, medallion.
  late final AnimationController _gild = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  /// The lamps' sway. The only thing that never stops.
  ///
  /// Nine seconds is deliberately slower than anything else in the app. Motion
  /// you can time is an effect; motion you catch by accident is a room.
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  @override
  void initState() {
    super.initState();
    _gild.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion keeps the page and loses the loop — something that never
    // stops moving is exactly what the setting asks us not to do.
    if (MediaQuery.disableAnimationsOf(context)) {
      _ambient.stop();
    } else if (!_ambient.isAnimating) {
      _ambient.repeat();
    }
  }

  @override
  void dispose() {
    _gild.dispose();
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final ill = Illumination.of(widget.season);

    return ColoredBox(
      color: ill.fieldDark,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_gild, _ambient]),
          // ⚠️ PASSED THROUGH, NOT REBUILT. `AnimatedBuilder` builds `child`
          // once; without it the whole verse would rebuild sixty times a
          // second in order to sit perfectly still.
          child: widget.child,
          builder: (context, child) {
            final t = still ? 1.0 : Curves.easeOutCubic.transform(_gild.value);
            final amb = still ? 0.0 : _ambient.value;

            return Stack(
              fit: StackFit.expand,
              children: [
                // 1 · The velvet ground and its damask.
                CustomPaint(painter: GroundPainter(progress: t, ill: ill)),

                // 2 · Everything made of metal: corners, lanterns, the arch.
                CustomPaint(
                  painter: RegaliaPainter(
                    progress: t,
                    sway: amb,
                    ill: ill,
                    season: widget.season,
                  ),
                ),

                // 3 · The greeting, inside the arch.
                SeasonSceneTiming(gild: t, ill: ill, child: child!),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// What the greeting needs from the scene's clock, so the two files share one
/// controller instead of each running its own.
class SeasonSceneTiming extends InheritedWidget {
  final double gild;
  final Illumination ill;

  const SeasonSceneTiming({
    required this.gild,
    required this.ill,
    required super.child,
    super.key,
  });

  static SeasonSceneTiming of(BuildContext context) {
    final t = context.dependOnInheritedWidgetOfExactType<SeasonSceneTiming>();
    assert(t != null, 'SeasonSceneTiming is only available inside SeasonScene');
    return t!;
  }

  @override
  bool updateShouldNotify(SeasonSceneTiming old) => old.gild != gild;
}

// ═══════════════════════════════════════════════════════════════════════════
// THE GROUND
// ═══════════════════════════════════════════════════════════════════════════

/// Velvet, and the damask woven into it.
///
/// ── ⚠️ A VIGNETTE, WHICH IS THE ONE GRADIENT THIS PAGE NEEDS ──────────────
///
/// Both of the owner's references are lit in the middle and fall to near-black
/// at the edges. That fall-off is the whole reason their teal reads as cloth
/// rather than as a fill, and its absence is most of what made v3 feel thin.
///
/// The damask over it is DRAWN, not tiled from an asset: paired S-scrolls off
/// a four-petal rosette, on a brick lattice. At 5.5% it is texture rather than
/// pattern — the only setting at which a ground can be busy without competing
/// with what stands on it.
class GroundPainter extends CustomPainter {
  final double progress;
  final Illumination ill;

  const GroundPainter({required this.progress, required this.ill});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Lit from slightly above centre, where the medallion is. Dead-centre
    // reads as a spotlight aimed at the text.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.38),
          radius: 1.05,
          colors: [
            Color.lerp(ill.fieldDark, ill.fieldLit, 0.95 * progress)!,
            Color.lerp(ill.fieldDark, ill.fieldLit, 0.38 * progress)!,
            ill.fieldDark,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(rect),
    );

    _damask(canvas, size);
  }

  void _damask(Canvas canvas, Size size) {
    final p = ((progress - 0.04) / 0.34).clamp(0.0, 1.0);
    if (p <= 0) return;

    const cols = 7;
    final step = size.width / cols;
    final rows = (size.height / step).ceil() + 1;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = ill.goldLight.withValues(alpha: 0.055 * p);

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col <= cols; col++) {
        // Every other row offset half a step: a brick lattice, which is what
        // stops an all-over pattern reading as a grid of stamps.
        final cx = col * step + (row.isEven ? 0 : step / 2);
        _sprig(canvas, Offset(cx, row * step), step * 0.46, paint);
      }
    }
  }

  /// One unit of the damask: four S-scrolls off a rosette.
  void _sprig(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path();

    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      final dx = math.cos(a);
      final dy = math.sin(a);

      // Out along the diagonal and curling back — two cubics, the minimum
      // that reads as a scroll rather than as a comma.
      path
        ..moveTo(c.dx + dx * r * 0.22, c.dy + dy * r * 0.22)
        ..cubicTo(
          c.dx + dx * r * 0.62 - dy * r * 0.30,
          c.dy + dy * r * 0.62 + dx * r * 0.30,
          c.dx + dx * r * 0.98 - dy * r * 0.18,
          c.dy + dy * r * 0.98 + dx * r * 0.18,
          c.dx + dx * r,
          c.dy + dy * r,
        )
        ..cubicTo(
          c.dx + dx * r * 0.86 + dy * r * 0.16,
          c.dy + dy * r * 0.86 - dx * r * 0.16,
          c.dx + dx * r * 0.54 + dy * r * 0.22,
          c.dy + dy * r * 0.54 - dx * r * 0.22,
          c.dx + dx * r * 0.30,
          c.dy + dy * r * 0.30,
        );
    }

    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      path.addOval(Rect.fromCenter(
        center: Offset(
            c.dx + math.cos(a) * r * 0.16, c.dy + math.sin(a) * r * 0.16),
        width: r * 0.20,
        height: r * 0.20,
      ));
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(GroundPainter old) =>
      old.progress != progress || old.ill.fieldLit != ill.fieldLit;
}

// ═══════════════════════════════════════════════════════════════════════════
// THE REGALIA — everything on this page that is made of metal
// ═══════════════════════════════════════════════════════════════════════════

/// The corner mandalas, the lanterns on their chains, and the arch.
class RegaliaPainter extends CustomPainter {
  final double progress;
  final double sway;
  final Illumination ill;
  final IslamicSeason season;

  const RegaliaPainter({
    required this.progress,
    required this.sway,
    required this.ill,
    required this.season,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shader = ill.gild(Offset.zero & size);

    _corners(canvas, size, shader);
    _lanterns(canvas, size, shader);
    _arch(canvas, size, shader);
  }

  /// A lens petal on the ray [a], from [from] to [to], [fat] of its length
  /// wide. The one primitive every ornament on this page is built from.
  Path _petal(double a, double from, double to, double fat) {
    final len = to - from;
    final w = len * fat;
    return (Path()
          ..moveTo(from, 0)
          ..quadraticBezierTo(from + len * 0.5, -w, to, 0)
          ..quadraticBezierTo(from + len * 0.5, w, from, 0)
          ..close())
        .transform((Matrix4.identity()..rotateZ(a)).storage);
  }

  // ── The corner mandalas ──────────────────────────────────────────────────

  /// Five rings apiece, cropped into all four corners.
  ///
  /// ⚠️ FIVE RINGS, NOT ONE. The reference's corner mandalas are dense — an
  /// outer fan of petals, a bead ring, a star band, a petal body, a scalloped
  /// hub — and the density is not decoration. It is the whole difference
  /// between "ornamented" and "regal". v3 put a three-arc hairline here and
  /// the corner read as unfinished.
  void _corners(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.16) / 0.42).clamp(0.0, 1.0);
    if (p <= 0) return;

    final r = size.width * 0.44;

    const corners = <(double, double, double)>[
      (0, 0, 0.0),
      (1, 0, math.pi / 2),
      (1, 1, math.pi),
      (0, 1, -math.pi / 2),
    ];

    for (final (ux, uy, turn) in corners) {
      canvas
        ..save()
        ..translate(ux * size.width, uy * size.height)
        ..rotate(turn)
        ..clipRect(Rect.fromLTWH(-2, -2, r + 4, r + 4));

      _mandalaQuarter(canvas, r, p, shader);
      canvas.restore();
    }
  }

  void _mandalaQuarter(Canvas canvas, double r, double p, Shader shader) {
    const quarter = math.pi / 2;

    // Rings arrive outward, one after another, so the corner blooms rather
    // than appearing.
    double ring(int i) => ((p - i * 0.11) / 0.5).clamp(0.0, 1.0);

    final fill = Paint()..shader = shader;
    final hair = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..shader = shader;

    // 1 · The hub — a scalloped quarter-disc.
    if (ring(0) > 0) {
      final k = ring(0);
      final hub = Path()..moveTo(0, 0);
      for (var i = 0; i <= 10; i++) {
        final a = quarter * i / 10;
        final rad = r * (i.isEven ? 0.15 : 0.19) * k;
        hub.lineTo(rad * math.cos(a), rad * math.sin(a));
      }
      canvas.drawPath(hub..close(), fill);
    }

    // 2 · A ring of beads.
    if (ring(1) > 0) {
      final k = ring(1);
      for (var i = 0; i <= 6; i++) {
        final a = quarter * i / 6;
        canvas.drawCircle(
          Offset(r * 0.26 * math.cos(a), r * 0.26 * math.sin(a)),
          r * 0.022 * k,
          fill,
        );
      }
    }

    // 3 · A band of filled petals — the mandala's body.
    if (ring(2) > 0) {
      final k = ring(2);
      final petals = Path();
      for (var i = 0; i < 7; i++) {
        petals.addPath(
          _petal(quarter * (i + 0.5) / 7, r * 0.30, r * (0.30 + 0.22 * k), 0.30),
          Offset.zero,
        );
      }
      canvas.drawPath(petals, fill);
    }

    // 4 · A star band between two arcs.
    if (ring(3) > 0) {
      final k = ring(3);
      for (final f in const [0.545, 0.578]) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * f),
          0,
          quarter * k,
          false,
          hair,
        );
      }
      final star = Path();
      for (var i = 0; i <= 14; i++) {
        final a = quarter * i / 14 * k;
        final rad = r * (i.isEven ? 0.545 : 0.50);
        final pt = Offset(rad * math.cos(a), rad * math.sin(a));
        i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(star, hair);
    }

    // 5 · The outer fan, reaching into the page.
    if (ring(4) > 0) {
      final k = ring(4);
      final fan = Path();
      for (var i = 0; i < 9; i++) {
        fan.addPath(
          _petal(quarter * (i + 0.5) / 9, r * 0.60, r * (0.60 + 0.38 * k), 0.22),
          Offset.zero,
        );
      }
      canvas
        ..drawPath(fan, hair)
        ..drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * 0.60),
          0,
          quarter,
          false,
          hair,
        );
    }
  }

  // ── The arch ─────────────────────────────────────────────────────────────

  /// The mihrab: a thick ogee arch enclosing the text block.
  ///
  /// ⚠️ A BAND, NOT A LINE. The arch is the area between two offset ogee
  /// profiles, FILLED from the gild ramp, so it is a moulding with a light
  /// side and a dark side. Stroked at 2px it was a diagram of an arch; filled
  /// at 9px it is architecture, which is why both references put one on the
  /// page.
  void _arch(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.06) / 0.36).clamp(0.0, 1.0);
    if (p <= 0) return;

    final inset = size.width * 0.075;
    final top = size.height * 0.05;
    final bottom = size.height * 0.958;
    final rise = size.width * 0.32;

    final outer = _ogee(
        Rect.fromLTRB(inset, top, size.width - inset, bottom), rise);
    final inner = _ogee(
        Rect.fromLTRB(inset + 9, top + 9, size.width - inset - 9, bottom - 9),
        rise - 9);

    canvas
      ..save()
      // It rises out of the floor of the page: the frame is built before
      // anything is set inside it.
      ..clipRect(Rect.fromLTRB(
          0, bottom - (bottom - top) * p, size.width, size.height))
      ..drawPath(
        Path.combine(PathOperation.difference, outer, inner),
        Paint()..shader = shader,
      )
      // A hairline inside it, set off by a gap — the second rule that makes a
      // moulding read as a frame rather than as a stripe.
      ..drawPath(
        _ogee(
          Rect.fromLTRB(inset + 18, top + 18, size.width - inset - 18,
              bottom - 18),
          rise - 18,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..shader = shader,
      )
      ..restore();

    _finials(canvas, size, inset, bottom, shader);
  }

  /// A pointed ogee arch over a rectangle: the profile of every mihrab, and
  /// four curves plus two lines to describe exactly.
  Path _ogee(Rect r, double rise) {
    final midX = r.center.dx;
    final shoulder = r.top + rise;
    final w = r.width / 2;

    return Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, shoulder)
      // The haunch: out from the jamb and up toward the apex.
      ..cubicTo(
        r.left, shoulder - rise * 0.66,
        midX - w * 0.66, r.top + rise * 0.26,
        midX - w * 0.15, r.top + rise * 0.10,
      )
      // The point.
      ..quadraticBezierTo(
          midX, r.top - rise * 0.07, midX + w * 0.15, r.top + rise * 0.10)
      ..cubicTo(
        midX + w * 0.66, r.top + rise * 0.26,
        r.right, shoulder - rise * 0.66,
        r.right, shoulder,
      )
      ..lineTo(r.right, r.bottom)
      ..close();
  }

  /// Sprigs down the jambs and arrowheads at the foot — the small gold marks
  /// the reference runs along its frame, and what stops a frame reading as a
  /// border.
  void _finials(
      Canvas canvas, Size size, double inset, double bottom, Shader shader) {
    final k = ((progress - 0.40) / 0.30).clamp(0.0, 1.0);
    if (k <= 0) return;

    final fill = Paint()..shader = shader;
    final s = size.width * 0.019;

    for (final side in const [-1.0, 1.0]) {
      final x = side < 0 ? inset - s * 1.6 : size.width - inset + s * 1.6;

      for (var i = 0; i < 3; i++) {
        final sprig = Path();
        for (var j = 0; j < 4; j++) {
          sprig.addPath(
            _petal(-math.pi / 2 + j * math.pi / 2, s * 0.22,
                s * (j.isEven ? 1.0 : 0.66), 0.34),
            Offset.zero,
          );
        }
        canvas
          ..save()
          ..translate(x, size.height * (0.47 + i * 0.072))
          ..scale(k)
          ..drawPath(sprig, fill)
          ..restore();
      }
    }

    for (final side in const [-1.0, 1.0]) {
      canvas
        ..save()
        ..translate(side < 0 ? inset + s : size.width - inset - s,
            bottom - s * 1.5)
        ..scale(k)
        ..drawPath(
          Path()
            ..moveTo(0, -s * 1.5)
            ..lineTo(s * 0.55, 0)
            ..lineTo(0, s * 0.5)
            ..lineTo(-s * 0.55, 0)
            ..close(),
          fill,
        )
        ..restore();
    }
  }

  // ── The lanterns ─────────────────────────────────────────────────────────

  /// Lamps hanging on chains from the top edge, outside the arch's shoulders.
  ///
  /// ⚠️ THE PART THAT WAS CALLED DOODLES, REBUILT AS AN OBJECT. The painted
  /// lantern in v2 was a triangle, a hexagon and a dot: four strokes, and the
  /// owner was right about what that looks like. This one is constructed — a
  /// chain of real links, a crown, a scalloped collar, a faceted body filled
  /// in gold with a pierced lattice knocked OUT of it, ribs, and a finial.
  /// Density is the difference between a pictogram and a thing.
  void _lanterns(Canvas canvas, Size size, Shader shader) {
    final base = ((progress - 0.46) / 0.36).clamp(0.0, 1.0);
    if (base <= 0) return;

    final lamps = season == IslamicSeason.ramadan
        ? const [(0.115, 0.150, 0.0), (0.885, 0.205, 0.45)]
        : const [
            (0.085, 0.135, 0.0),
            (0.235, 0.205, 0.30),
            (0.765, 0.190, 0.62),
            (0.915, 0.125, 0.18),
          ];

    for (final (x, drop, phase) in lamps) {
      final p = (base * 1.4 - phase * 0.3).clamp(0.0, 1.0);
      if (p <= 0) continue;

      // A pendulum: sine, not a spring. The one thing everybody knows about a
      // hanging lamp is that it eases at the ends and is quickest through the
      // middle.
      final angle = 0.05 * math.sin(2 * math.pi * (sway * 2 + phase)) * p;

      canvas
        ..save()
        ..translate(size.width * x, 0)
        ..rotate(angle);

      _lantern(canvas, size.height * drop * p, size.width * 0.070, shader);
      canvas.restore();
    }
  }

  void _lantern(Canvas canvas, double len, double w, Shader shader) {
    final fill = Paint()..shader = shader;
    final hair = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..shader = shader;

    // The chain: real links, not a line. Below about 9px a link stops reading
    // as a link and the whole run reads as a thread.
    for (var i = 0; i < (len / 9).floor(); i++) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(0, i * 9 + 4.5), width: 4.6, height: 8.4),
        hair,
      );
    }

    canvas.translate(0, len);

    // The crown the chain enters.
    canvas.drawPath(
      Path()
        ..moveTo(-w * 0.15, 0)
        ..lineTo(w * 0.15, 0)
        ..lineTo(w * 0.27, w * 0.17)
        ..lineTo(-w * 0.27, w * 0.17)
        ..close(),
      fill,
    );

    // A scalloped collar over the body.
    final collar = Path()..moveTo(-w * 0.5, w * 0.44);
    for (var i = 0; i <= 6; i++) {
      collar.lineTo(-w * 0.5 + w * i / 6, w * (i.isEven ? 0.44 : 0.31));
    }
    canvas.drawPath(
      collar
        ..lineTo(w * 0.27, w * 0.17)
        ..lineTo(-w * 0.27, w * 0.17)
        ..close(),
      fill,
    );

    // The body, filled, with the lattice knocked out so the ground shows
    // through — pierced metal, the same reserve the medallion is built on.
    final body = Path()
      ..moveTo(-w * 0.5, w * 0.44)
      ..lineTo(w * 0.5, w * 0.44)
      ..lineTo(w * 0.40, w * 1.38)
      ..lineTo(0, w * 1.66)
      ..lineTo(-w * 0.40, w * 1.38)
      ..close();

    final pierce = Path();
    for (var i = -1; i <= 1; i++) {
      pierce.addPath(
        _petal(math.pi / 2, w * 0.64, w * 1.28, 0.36),
        Offset(w * 0.235 * i, 0),
      );
    }

    canvas
      ..drawPath(Path.combine(PathOperation.difference, body, pierce), fill)
      ..drawLine(Offset(-w * 0.17, w * 0.44), Offset(-w * 0.14, w * 1.44), hair)
      ..drawLine(Offset(w * 0.17, w * 0.44), Offset(w * 0.14, w * 1.44), hair)
      ..drawLine(Offset(0, w * 1.66), Offset(0, w * 1.90), hair)
      ..drawCircle(Offset(0, w * 1.97), w * 0.095, fill);
  }

  @override
  bool shouldRepaint(RegaliaPainter old) =>
      old.progress != progress ||
      old.sway != sway ||
      old.season != season ||
      old.ill.goldLight != ill.goldLight;
}

// ═══════════════════════════════════════════════════════════════════════════
// THE KEYSTONE MEDALLION
// ═══════════════════════════════════════════════════════════════════════════

/// The `shamsa` — "little sun" — set where the arch comes to its point.
///
/// ── WHAT IT IS, AND WHY IT SURVIVED THE REBUILD ───────────────────────────
///
/// A shamsa is the circular illumination that opens a manuscript: an n-fold
/// rosette ringed by rays, painted in gold. It stays because it is the one
/// object here that is pure compass-and-straightedge — every vertex computed —
/// and because a medallion in the tympanum is where a real mihrab puts its
/// ornament.
///
/// What changed is its weight. v3 drew it in 1.4px outline on an empty field
/// and it read as a diagram. Here the corona and the rosette are FILLED from
/// the gild ramp, and it sits inside an arch rather than alone on a page.
///
/// ── AND THE CENTRE IS A HOLE ──────────────────────────────────────────────
///
/// The void is cut out of every ring with `PathOperation.difference`, so what
/// shows through is the velvet ground. In Ramadan it is a crescent; at Eid an
/// eight-petalled rosette. Reserving a shape rather than painting one over the
/// top is the difference between metalwork and a sticker.
class Shamsa extends StatelessWidget {
  /// 0 → unstruck, 1 → fully gilded.
  final double progress;
  final Illumination ill;
  final IslamicSeason season;

  /// Outer radius, in logical pixels.
  final double radius;

  const Shamsa({
    required this.progress,
    required this.ill,
    required this.season,
    required this.radius,
    super.key,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: radius * 2,
        height: radius * 2,
        // ⚠️ ITS OWN BOUNDARY. The medallion is around eighty filled paths and
        // never changes once struck, so isolating it keeps the lamps' sway
        // from re-tessellating all of them every frame — which on the cheap
        // Android phone this targets is the difference between a material and
        // a stutter.
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(radius * 2),
            painter: ShamsaPainter(
              progress: progress,
              ill: ill,
              season: season,
            ),
          ),
        ),
      );
}

/// Every vertex of the medallion, computed.
class ShamsaPainter extends CustomPainter {
  final double progress;
  final Illumination ill;
  final IslamicSeason season;

  const ShamsaPainter({
    required this.progress,
    required this.ill,
    required this.season,
  });

  /// The order of symmetry. 16 is the shamsa's own — and two doublings of the
  /// app's 8-fold khatam, so the medallion and the lattice on every hero card
  /// are the same system counted twice.
  static const int n = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final shader = ill.gild(Offset.zero & size);
    final reserve = _reserve(c, r);

    _corona(canvas, c, r, reserve, shader);
    _band(canvas, c, r, reserve, shader);
    _rosette(canvas, c, r, reserve, shader);
  }

  /// Rays igniting in angular order — one sweep of the compass.
  ///
  /// ⚠️ ANGULAR, NOT SIMULTANEOUS, AND NOT A ROTATION. Fading the whole corona
  /// up at once is a dissolve, and rotating it is a loading spinner. Lighting
  /// each ray in turn is the gesture of DRAWING one.
  void _corona(
      Canvas canvas, Offset c, double r, Path reserve, Shader shader) {
    final sweep = ((progress - 0.56) / 0.40).clamp(0.0, 1.0);
    if (sweep <= 0) return;

    const rays = n * 2;
    final inner = r * 0.70;

    for (var i = 0; i < rays; i++) {
      final lit = (sweep * 1.7 - i / rays).clamp(0.0, 1.0);
      if (lit <= 0) continue;

      final long = i.isEven;
      final tip = r * (long ? 1.0 : 0.86);
      final half = (math.pi / rays) * (long ? 0.38 : 0.70);
      final a = -math.pi / 2 + i * 2 * math.pi / rays;

      final ray = Path()
        ..moveTo(c.dx + tip * math.cos(a), c.dy + tip * math.sin(a))
        ..lineTo(c.dx + inner * math.cos(a - half),
            c.dy + inner * math.sin(a - half))
        ..lineTo(c.dx + inner * math.cos(a + half),
            c.dy + inner * math.sin(a + half))
        ..close();

      canvas.drawPath(
        Path.combine(PathOperation.difference, ray, reserve),
        Paint()
          ..shader = shader
          ..color = const Color(0xFFFFFFFF).withValues(alpha: lit),
      );
    }
  }

  /// A filled annulus: an edge you can see, rather than a hairline.
  void _band(Canvas canvas, Offset c, double r, Path reserve, Shader shader) {
    final p = ((progress - 0.60) / 0.28).clamp(0.0, 1.0);
    if (p <= 0) return;

    final ring = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.715)),
      Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.685)),
    );
    canvas.drawPath(
      Path.combine(PathOperation.difference, ring, reserve),
      Paint()
        ..shader = shader
        ..color = const Color(0xFFFFFFFF).withValues(alpha: p),
    );
  }

  /// A 16-point star with a filled petal in every concavity.
  void _rosette(
      Canvas canvas, Offset c, double r, Path reserve, Shader shader) {
    final p = ((progress - 0.64) / 0.30).clamp(0.0, 1.0);
    if (p <= 0) return;

    final tip = r * 0.66;
    final valley = r * 0.43;

    final star = Path();
    for (var i = 0; i < n * 2; i++) {
      final rad = i.isEven ? tip : valley;
      final a = -math.pi / 2 + i * math.pi / n;
      final pt = Offset(c.dx + rad * math.cos(a), c.dy + rad * math.sin(a));
      i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
    }
    star.close();

    canvas.drawPath(
      Path.combine(PathOperation.difference, star, reserve),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round
        ..shader = shader
        ..color = const Color(0xFFFFFFFF).withValues(alpha: p),
    );

    final petals = Path();
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + (2 * i + 1) * math.pi / n;
      petals.addPath(
        (Path()
              ..moveTo(valley * 0.96, 0)
              ..quadraticBezierTo(
                  (valley + tip) * 0.5, -(tip - valley) * 0.32, tip * 0.99, 0)
              ..quadraticBezierTo(
                  (valley + tip) * 0.5, (tip - valley) * 0.32, valley * 0.96, 0)
              ..close())
            .transform((Matrix4.identity()
                  ..translateByDouble(c.dx, c.dy, 0, 1)
                  ..rotateZ(a))
                .storage),
        Offset.zero,
      );
    }
    canvas.drawPath(
      Path.combine(PathOperation.difference, petals, reserve),
      Paint()
        ..shader = shader
        ..color = const Color(0xFFFFFFFF).withValues(alpha: p),
    );
  }

  /// The shape held back from the gold, so the ground shows through it.
  Path _reserve(Offset c, double r) {
    final p = ((progress - 0.72) / 0.28).clamp(0.0, 1.0);
    if (p <= 0) return Path();

    return season == IslamicSeason.ramadan
        ? _crescentVoid(c, r, p)
        : _rosetteVoid(c, r, p);
  }

  /// Ramadan: a crescent, which is the difference of two circles.
  ///
  /// ⚠️ AND IT WAXES. The inner circle slides off the outer one as the void
  /// opens, so the moon thins into a crescent instead of arriving as a
  /// finished shape at reduced size. It is the one thing everybody knows a
  /// moon does, and it costs one interpolated number.
  Path _crescentVoid(Offset c, double r, double p) {
    final rr = r * 0.35 * p;
    return Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: rr)),
      Path()
        ..addOval(Rect.fromCircle(
          center: c.translate(rr * (0.08 + 0.50 * p), -rr * 0.10),
          radius: rr * 0.82,
        )),
    );
  }

  /// Eid: an eight-petalled rosette — the page's own motif once more at the
  /// smallest scale.
  Path _rosetteVoid(Offset c, double r, double p) {
    final rr = r * 0.34 * p;
    final petals = Path();
    for (var i = 0; i < 8; i++) {
      final a = -math.pi / 2 + i * math.pi / 4;
      petals.addPath(
        (Path()
              ..moveTo(rr * 0.10, 0)
              ..quadraticBezierTo(rr * 0.55, -rr * 0.26, rr, 0)
              ..quadraticBezierTo(rr * 0.55, rr * 0.26, rr * 0.10, 0)
              ..close())
            .transform((Matrix4.identity()
                  ..translateByDouble(c.dx, c.dy, 0, 1)
                  ..rotateZ(a))
                .storage),
        Offset.zero,
      );
    }
    petals.addOval(Rect.fromCircle(center: c, radius: rr * 0.2));
    return petals;
  }

  @override
  bool shouldRepaint(ShamsaPainter old) =>
      old.progress != progress ||
      old.season != season ||
      old.ill.goldLight != ill.goldLight;
}

// ═══════════════════════════════════════════════════════════════════════════
// THE VERSE MARKER
// ═══════════════════════════════════════════════════════════════════════════

/// A `khatam al-ayah` — the gold rosette that closes a verse in a mushaf.
///
/// ── ⚠️ NOT A DIVIDER RULE, AND THE DIFFERENCE IS THE POINT ────────────────
///
/// An earlier version separated the Arabic from the Urdu with a 110px gold
/// line. A line is the generic answer: it belongs to no subject and says
/// nothing. In a real Qur'an manuscript the mark that ends a verse IS a gold
/// rosette, and the ones closing a group of five or ten verses are larger and
/// more worked than the single-verse marks. It costs the same pixels as a rule
/// and is a detail only this subject could have.
class VerseMarker extends StatelessWidget {
  final double progress;
  final Illumination ill;

  const VerseMarker({
    required this.progress,
    required this.ill,
    super.key,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 26,
        width: 210,
        child: CustomPaint(
          painter: _MarkerPainter(progress: progress, ill: ill),
        ),
      );
}

class _MarkerPainter extends CustomPainter {
  final double progress;
  final Illumination ill;

  const _MarkerPainter({required this.progress, required this.ill});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final c = size.center(Offset.zero);
    final r = size.height / 2;
    final shader = ill.gild(Offset.zero & size);

    // The hairlines open OUTWARD from the marker, not inward to it: the
    // rosette is the subject, and the rules are what it sits on.
    final reach = (size.width / 2 - r - 10) * progress;
    if (reach > 0) {
      final rule = Paint()
        ..strokeWidth = 1.0
        ..shader = shader
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.65 * progress);
      canvas
        ..drawLine(Offset(c.dx - r - 10, c.dy),
            Offset(c.dx - r - 10 - reach, c.dy), rule)
        ..drawLine(Offset(c.dx + r + 10, c.dy),
            Offset(c.dx + r + 10 + reach, c.dy), rule);
    }

    // Eight lobes, filled, with the eye reserved out of them.
    final lobes = Path();
    for (var i = 0; i < 8; i++) {
      final a = -math.pi / 2 + i * math.pi / 4;
      lobes.addOval(Rect.fromCircle(
        center: Offset(
            c.dx + r * 0.46 * math.cos(a), c.dy + r * 0.46 * math.sin(a)),
        radius: r * 0.36,
      ));
    }

    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        lobes,
        Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.18)),
      ),
      Paint()
        ..shader = shader
        ..color = const Color(0xFFFFFFFF).withValues(alpha: progress),
    );
  }

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.progress != progress || old.ill.goldLight != ill.goldLight;
}
