import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/islamic_calendar.dart';

/// The night the greeting screens are set in — sky, moon, lanterns, skyline.
///
/// ── ⚠️ TWO CONTROLLERS FOR THE WHOLE SCENE, NOT ONE PER OBJECT ────────────
///
/// Everything here moves: three lanterns swinging on their own phases, forty
/// stars twinkling on theirs, a moon breathing, motes rising. Built the
/// obvious way that is fifty `AnimationController`s, fifty tickers and fifty
/// rebuilding widgets — on the cheapest Android phone this app targets, that
/// is a greeting that stutters, which is worse than no greeting.
///
/// So there are exactly two: [_ambient], an unbounded repeat that never stops,
/// and [_entry], which runs once. The painter reads both as plain numbers and
/// draws the whole frame itself. Adding another swinging object costs another
/// `sin()`, not another ticker.
///
/// ── ⚠️ REDUCED MOTION IS HONOURED, AND IT IS NOT A SETTING TO ROUTE AROUND ─
///
/// Vestibular disorders make large parallax and slide-ins genuinely unpleasant,
/// and this screen is the most motion in the app by a wide margin. With
/// reduced motion on: the scene still draws in full, still glows, still has its
/// moon and its lanterns — nothing is taken away — but nothing travels and
/// nothing swings. Fades stay; movement goes.
class SeasonScene extends StatefulWidget {
  final IslamicSeason season;

  /// The content laid over the scene — the greeting itself.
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
  /// The forever loop. 24 seconds is long enough that no two objects visibly
  /// share a rhythm, and every phase below is a fraction of it.
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  /// The arrival. Runs once and stops; the painter uses it to raise the
  /// skyline, drop the lanterns and open the moon.
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    _entry.forward();
  }

  @override
  void dispose() {
    _ambient.dispose();
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);

    return RepaintBoundary(
      child: AnimatedBuilder(
        // ⚠️ THE CHILD IS PASSED THROUGH, NOT REBUILT. `AnimatedBuilder`'s
        // `child` is built once and handed to the builder on every frame —
        // without it, the entire greeting's text tree would rebuild sixty
        // times a second to sit still.
        animation: Listenable.merge([_ambient, _entry]),
        child: widget.child,
        // ⚠️ A STACK, NOT `CustomPaint(child:)` — AND THE EID RENDER IS WHAT
        // EXPOSED IT. A `CustomPaint` WITH a child takes the child's size, and
        // this scene's child is padded content, so the sky stopped short of
        // both screen edges and left a black band down the side. On the
        // near-black Ramadan palette that was nearly invisible; on Eid's dawn
        // gradient it was a stripe. The painter now gets its own layer with
        // `StackFit.expand` and always fills the screen, whatever the content
        // above it is inset by.
        builder: (context, child) => Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _ScenePainter(
                season: widget.season,
                // Held at the end of its arrival when motion is reduced: the
                // scene is fully composed, it simply never got there by moving.
                t: still ? 0 : _ambient.value,
                entry: still ? 1 : Curves.easeOutCubic.transform(_entry.value),
                still: still,
              ),
              isComplex: true,
              willChange: !still,
            ),
            child!,
          ],
        ),
      ),
    );
  }
}

/// One lantern's fixed properties. Its motion is derived, never stored.
typedef _Lantern = ({
  double x, // fraction of width
  double drop, // fraction of height the hanging line runs to
  double size, // body height in logical pixels at a 400pt-wide screen
  double phase, // 0..1 into the ambient loop
  double swing, // radians of travel either side
});

class _ScenePainter extends CustomPainter {
  final IslamicSeason season;
  final double t;
  final double entry;
  final bool still;

  _ScenePainter({
    required this.season,
    required this.t,
    required this.entry,
    required this.still,
  });

  bool get _isEid => season.isEid;

  /// ⚠️ THREE, NOT SEVEN. The owner's word was "clean" alongside "wow" — and
  /// the reference hangs a row of lanterns across the top, which at phone width
  /// becomes a fringe rather than a scene. Three at different sizes and depths
  /// read as depth; seven read as a border.
  static const _lanterns = <_Lantern>[
    (x: 0.17, drop: 0.155, size: 46, phase: 0.00, swing: 0.085),
    (x: 0.50, drop: 0.085, size: 34, phase: 0.37, swing: 0.055),
    // ⚠️ FAR RIGHT AND SHORT, BECAUSE THE MOON IS AT 0.68. The first pass hung
    // this one at 0.82 with a long drop and it came down squarely across the
    // crescent — two gold objects occluding each other, which weakened both.
    // The render is the only way that shows up.
    (x: 0.89, drop: 0.150, size: 50, phase: 0.68, swing: 0.070),
  ];

  /// A pendulum's angle at time [t]. Sine, not a spring: a hanging lamp is a
  /// pendulum, and the one thing the eye knows about a pendulum is that it
  /// eases at the ends and is quickest through the middle.
  double _swing(_Lantern l) =>
      still ? 0 : l.swing * math.sin(2 * math.pi * (t * 2.5 + l.phase));

  @override
  void paint(Canvas canvas, Size size) {
    _sky(canvas, size);
    _stars(canvas, size);
    _moon(canvas, size);
    _motes(canvas, size);
    // The skyline occludes the lanterns' lines where they meet it, so it is
    // painted before them but after the sky: the lanterns hang in FRONT of the
    // city, which is what makes the city read as far away.
    _skyline(canvas, size);
    for (final l in _lanterns) {
      _lantern(canvas, size, l);
    }
  }

  // ── Sky ─────────────────────────────────────────────────────────────────

  void _sky(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Eid is a dawn; Ramadan is a night. Same geometry, different hour.
    final colors = _isEid
        ? const [Color(0xFF241536), Color(0xFF5B2E4A), Color(0xFF9A4A3C)]
        : const [Color(0xFF070A16), Color(0xFF141026), colorRamadanNightBg];

    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          colors,
          const [0.0, 0.55, 1.0],
        ),
    );

    // A slow warm bloom low on the horizon — the light the city throws up.
    // Breathes across the whole ambient loop, so it never repeats visibly.
    final breath = still ? 0.5 : 0.5 + 0.5 * math.sin(2 * math.pi * t);
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.5, size.height * 0.92),
          size.width * (0.85 + 0.06 * breath),
          [
            (_isEid ? const Color(0xFFE0894F) : colorRamadanGold)
                .withValues(alpha: (0.16 + 0.05 * breath) * entry),
            const Color(0x00000000),
          ],
          const [0.0, 1.0],
        ),
    );
  }

  // ── Stars ───────────────────────────────────────────────────────────────

  /// Deterministic, so the sky is the same sky every time it opens rather than
  /// a different one on each launch — and so a golden of this screen means
  /// something.
  static final List<(double, double, double, double)> _starField = () {
    final rnd = math.Random(1448);
    return List.generate(46, (_) {
      return (
        rnd.nextDouble(), // x
        rnd.nextDouble() * 0.62, // y — none below the skyline
        0.6 + rnd.nextDouble() * 1.5, // radius
        rnd.nextDouble(), // twinkle phase
      );
    });
  }();

  void _stars(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white;
    for (final (fx, fy, r, phase) in _starField) {
      final twinkle = still
          ? 0.7
          : 0.45 + 0.55 * (0.5 + 0.5 * math.sin(2 * math.pi * (t * 3 + phase)));
      // Stars arrive first, before anything else moves.
      final a = twinkle * (entry.clamp(0.0, 1.0)) * (_isEid ? 0.5 : 0.85);
      canvas.drawCircle(
        Offset(fx * size.width, fy * size.height),
        r,
        p..color = Colors.white.withValues(alpha: a),
      );
    }
  }

  // ── Moon ────────────────────────────────────────────────────────────────

  void _moon(Canvas canvas, Size size) {
    final c = Offset(size.width * 0.68, size.height * 0.185);
    final r = size.width * 0.085;
    // Opens between 0.25 and 0.7 of the arrival.
    final open = ((entry - 0.25) / 0.45).clamp(0.0, 1.0);
    if (open <= 0) return;

    final breath =
        still ? 0.5 : 0.5 + 0.5 * math.sin(2 * math.pi * (t * 1.5 + 0.2));

    // The halo. Painted first and wide, so the crescent sits inside its own
    // light rather than on top of a disc.
    canvas.drawCircle(
      c,
      r * (3.4 + 0.35 * breath),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(c, r * (3.4 + 0.35 * breath), [
          colorRamadanGoldSoft.withValues(alpha: 0.20 * open),
          const Color(0x00000000),
        ]),
    );

    // ⚠️ A CRESCENT IS A DIFFERENCE OF TWO CIRCLES, NOT AN ARC. Drawn as a
    // stroked arc it has two blunt ends of equal width; the real shape tapers
    // to points, and that taper is the whole silhouette. `difference` gives it
    // for free and stays correct at any size.
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final inner = Path()
      ..addOval(Rect.fromCircle(
        center: c.translate(r * 0.42, -r * 0.16),
        radius: r * 0.92,
      ));
    final crescent = Path.combine(PathOperation.difference, outer, inner);

    canvas.save();
    // Scales up as it opens, about its own centre.
    canvas.translate(c.dx, c.dy);
    canvas.scale(0.82 + 0.18 * open);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawPath(
      crescent,
      Paint()
        ..shader = ui.Gradient.linear(
          c.translate(-r, -r),
          c.translate(r, r),
          [colorRamadanGoldSoft, colorRamadanGold],
        )
        ..color = Colors.white.withValues(alpha: open),
    );
    canvas.restore();
  }

  // ── Motes ───────────────────────────────────────────────────────────────

  static final List<(double, double, double)> _moteField = () {
    final rnd = math.Random(9);
    return List.generate(14, (_) => (
          rnd.nextDouble(),
          rnd.nextDouble(),
          0.7 + rnd.nextDouble() * 1.3,
        ));
  }();

  /// Slow specks of light drifting up out of the city. The one element that is
  /// pure atmosphere — and the first thing reduced motion drops, because
  /// drifting particles are exactly what that setting exists for.
  void _motes(Canvas canvas, Size size) {
    if (still) return;
    for (final (fx, seed, r) in _moteField) {
      final cycle = (t * 0.9 + seed) % 1.0;
      final y = size.height * (1.02 - cycle * 0.55);
      // Fades in at the bottom and out at the top, so nothing pops.
      final a = math.sin(cycle * math.pi) * 0.55 * entry;
      canvas.drawCircle(
        Offset(size.width * fx, y),
        r,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = colorRamadanGoldSoft.withValues(alpha: a),
      );
    }
  }

  // ── Skyline ─────────────────────────────────────────────────────────────

  /// Domes and minarets across the foot of the screen, in silhouette with a
  /// gold rim.
  ///
  /// Drawn rather than shipped as an asset: a PNG would need three densities
  /// and would not take the season's colours, and the shape is a handful of
  /// arcs. See `_RosePainter` in the Qibla screen — the same call.
  void _skyline(Canvas canvas, Size size) {
    // Rises into place over the first two-thirds of the arrival.
    final rise = ((entry - 0.05) / 0.6).clamp(0.0, 1.0);
    final base = size.height;
    final lift = (1 - rise) * size.height * 0.10;

    final path = Path()..moveTo(0, base);

    // A silhouette in fractions of the width, so it composes the same on a
    // 320dp phone and a tablet.
    const skyline = <(double x, double w, double h, bool dome)>[
      (0.00, 0.10, 0.055, false),
      (0.10, 0.035, 0.150, true), // minaret
      (0.14, 0.16, 0.100, true), // the big dome
      (0.30, 0.035, 0.165, true),
      (0.34, 0.12, 0.062, false),
      (0.46, 0.10, 0.085, true),
      (0.56, 0.030, 0.140, true),
      (0.59, 0.14, 0.070, false),
      (0.73, 0.13, 0.105, true),
      (0.86, 0.032, 0.155, true),
      (0.89, 0.11, 0.060, false),
    ];

    for (final (fx, fw, fh, dome) in skyline) {
      final x = fx * size.width;
      final w = fw * size.width;
      // ⚠️ 0.45, NOT 0.62. The taller city put its minarets through the
      // "Begin" button — the control and the ornament occupied the same band,
      // which read as clutter rather than as depth.
      final h = fh * size.height * 0.45;
      final top = base - h + lift;

      path.lineTo(x, base + lift);
      if (dome) {
        // The body, then a half-round cap, then a finial.
        path.lineTo(x, top + w * 0.5);
        path.arcToPoint(
          Offset(x + w, top + w * 0.5),
          radius: Radius.circular(w * 0.52),
          clockwise: true,
        );
        path.lineTo(x + w, base + lift);
      } else {
        path.lineTo(x, top);
        path.lineTo(x + w, top);
        path.lineTo(x + w, base + lift);
      }
    }
    path
      ..lineTo(size.width, base + lift)
      ..lineTo(size.width, size.height + lift)
      ..lineTo(0, size.height + lift)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = (_isEid ? const Color(0xFF1B0F1E) : const Color(0xFF04060C))
            .withValues(alpha: 0.97),
    );

    // The rim: the same path stroked, which lights only the edge facing the
    // sky and leaves the mass dark.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = colorRamadanGold.withValues(alpha: 0.34 * rise),
    );
  }

  // ── Lanterns ────────────────────────────────────────────────────────────

  void _lantern(Canvas canvas, Size size, _Lantern l) {
    // Each drops in turn: 0.30, 0.44, 0.58 of the arrival, 0.42 long.
    final i = _lanterns.indexOf(l);
    final start = 0.30 + i * 0.14;
    final drop = ((entry - start) / 0.42).clamp(0.0, 1.0);
    if (drop <= 0) return;

    final hang = Offset(size.width * l.x, 0);
    final len = size.height * l.drop * drop;
    final scale = size.width / 400;
    final body = l.size * scale;
    final angle = _swing(l) * drop;

    canvas.save();
    canvas.translate(hang.dx, hang.dy);
    canvas.rotate(angle);

    // The cord.
    canvas.drawLine(
      Offset.zero,
      Offset(0, len),
      Paint()
        ..strokeWidth = 1.1
        ..color = colorRamadanGoldSoft.withValues(alpha: 0.40 * drop),
    );

    final top = Offset(0, len);
    final w = body * 0.62;

    // The glow it throws. Wide, soft, and flickering on its own rhythm — a
    // flame is never steady, and a lamp that is steady reads as an LED.
    final flicker = still
        ? 1.0
        : 0.88 + 0.12 * math.sin(2 * math.pi * (t * 9 + l.phase * 3));
    canvas.drawCircle(
      top.translate(0, body * 0.55),
      body * 2.1 * flicker,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          top.translate(0, body * 0.55),
          body * 2.1 * flicker,
          [
            colorRamadanGold.withValues(alpha: 0.30 * drop * flicker),
            const Color(0x00000000),
          ],
        ),
    );

    final gold = Paint()
      ..color = colorRamadanGold.withValues(alpha: drop)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * scale.clamp(0.8, 1.6);

    // Cap.
    canvas.drawPath(
      Path()
        ..moveTo(-w * 0.34, top.dy + body * 0.10)
        ..lineTo(0, top.dy)
        ..lineTo(w * 0.34, top.dy + body * 0.10)
        ..close(),
      Paint()..color = colorRamadanGold.withValues(alpha: drop),
    );

    // The body: a lamp, wider at the shoulder than at the foot.
    final bodyTop = top.dy + body * 0.10;
    final lamp = Path()
      ..moveTo(-w * 0.30, bodyTop)
      ..lineTo(-w * 0.50, bodyTop + body * 0.28)
      ..lineTo(-w * 0.40, bodyTop + body * 0.78)
      ..lineTo(0, bodyTop + body * 0.96)
      ..lineTo(w * 0.40, bodyTop + body * 0.78)
      ..lineTo(w * 0.50, bodyTop + body * 0.28)
      ..lineTo(w * 0.30, bodyTop)
      ..close();

    // Lit from within.
    canvas.drawPath(
      lamp,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(0, bodyTop + body * 0.45),
          body * 0.8,
          [
            Color.lerp(colorRamadanGoldSoft, Colors.white, 0.45)!
                .withValues(alpha: 0.95 * drop * flicker),
            colorRamadanGold.withValues(alpha: 0.55 * drop),
          ],
        ),
    );
    canvas.drawPath(lamp, gold);

    // The finial under it.
    canvas.drawLine(
      Offset(0, bodyTop + body * 0.96),
      Offset(0, bodyTop + body * 1.14),
      gold,
    );
    canvas.drawCircle(
      Offset(0, bodyTop + body * 1.18),
      body * 0.055,
      Paint()..color = colorRamadanGold.withValues(alpha: drop),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.t != t || old.entry != entry || old.season != season;
}
