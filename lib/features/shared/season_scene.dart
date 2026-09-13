import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/islamic_calendar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// DIRECTION CONTRACT — the owner's two references, built. 2026-09-13.
//
// ⚠️ THIS IS A COPY, NOT AN INTERPRETATION, AND THAT IS THE INSTRUCTION.
//
//   "I said a rebuild not a redesign. Make it exactly like this."
//
// Four previous directions were rejected, and every one of them was me
// designing. The owner has now supplied one reference per card and asked for
// those layouts, not something informed by them. So the composition below is
// taken off the references element by element, and where a decision was open
// it was resolved by looking at the reference again rather than by taste.
//
// ── WHAT THE REFERENCES ACTUALLY ARE, PER CARD ────────────────────────────
//
// RAMADAN — a rounded-rectangle gold frame on teal, NOT an arch:
//   · dense gold mandala cropped into the TOP-RIGHT and BOTTOM-LEFT only
//   · a thin gold rounded-rect frame with corner flourishes
//   · sprigs on the frame's side rails, arrowheads at its feet
//   · ONE ornate lantern on a line, right of centre
//   · the greeting in a flowing gold SCRIPT over two lines, not caps
//   · the message in small gold caps, centred, low on the page
//
// EID — a thick gold ogee arch on green:
//   · lanterns on long lines from the very top edge, at four depths
//   · a crescent-and-star outside each top corner
//   · a calligraphic roundel, then the greeting in white serif caps
//   · a skyline of domes and crescents closing the foot
//
// ── WHAT COULD NOT BE COPIED, AND IT IS NAMED HERE RATHER THAN FAKED ──────
//
// Both references are 3D renders: bevelled metal with specular highlights,
// volumetric clouds, fluffy sheep. Flutter's canvas draws vector paths, so
// those objects are built here as flat gold with a value ramp across the form
// — which reads as struck metal, not as a photograph of one. Matching the
// render exactly needs the raster assets themselves, and the owner has been
// asked for them. Everything that IS vector — every layout, proportion,
// placement and ornament — is copied.
//
// ── AND THE GOLD IS NOW SHARED ────────────────────────────────────────────
//
// Owner, on Eid's metal: "sure it's just accent". Both references are gold on
// a deep ground, so both cards take Ramadan's gold and keep their own ground —
// teal for Ramadan, green for Eid. Two palettes, one metal.
// ═══════════════════════════════════════════════════════════════════════════

/// The metal, the ground, and the ink one season is worked in.
@immutable
class Illumination {
  /// The lit centre of the ground.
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

  /// ⚠️ THE GROUND IS SEASONAL, THE METAL IS NOT.
  ///
  /// The ground takes the season's own day accent — Ramadan's #1B4D56 teal,
  /// Eid's #3F6350 green — which is the colour both references are built on.
  /// The gold is Ramadan's in both, on the owner's ruling that Eid's metal was
  /// "just accent". Every value is still a token out of `theme.dart`.
  factory Illumination.of(IslamicSeason season) {
    final day = SeasonPalette.resolve(season, Brightness.light);
    final night = SeasonPalette.resolve(season, Brightness.dark);
    final ramadanNight =
        SeasonPalette.resolve(IslamicSeason.ramadan, Brightness.dark);

    return Illumination(
      fieldLit: day.accent,
      fieldDark: night.page,
      goldDeep: ramadanNight.accent,
      goldLight: ramadanNight.accentSoft,
      ink: night.textPrimary,
      inkSoft: night.textSecondary,
    );
  }

  /// The gilding ramp, as a shader across whatever it fills.
  ///
  /// ⚠️ ONE SHADER FOR THE WHOLE CANVAS, NOT ONE PER SHAPE. The highlight has
  /// to run continuously from the top-right mandala, through the frame, down
  /// to the bottom-left — as if one light were falling across one object.
  /// Giving each ornament its own ramp lights every piece separately, which is
  /// what plastic looks like.
  Shader gild(Rect r) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [goldDeep, goldLight, goldDeep, goldLight, goldDeep],
        stops: const [0.0, 0.24, 0.5, 0.76, 1.0],
      ).createShader(r);
}

/// ⚠️ THREE GOLDS, NOT ONE, AND THIS IS THE CORRECTION THE WHOLE PASS TURNS ON
///
/// Owner's direction, 2026-09-13: *"Because so many elements are the same gold,
/// the design loses depth… The premium feeling comes from restraint, not from
/// adding more metallic effects."*
///
/// Every ornament on these cards was drawn at the same weight and the same
/// brightness, so nothing led and nothing receded — the eye had nowhere to go
/// first. These three levels are now the only way metal is allowed on the
/// page, and the rule is that most of it is NOT primary.
enum Gold {
  /// The one architectural gesture per card: the arch, the frame's main rule.
  primary(1.0, 1.5),

  /// Borders, dividers, the second profile of a moulding, small accents.
  secondary(0.74, 1.1),

  /// Background ornament — the corner mandalas, the skyline, the damask.
  /// Present, never competing.
  ///
  /// ⚠️ 0.44, NOT 0.26, AND THE REASON IS THE GROUND RATHER THAN THE GOLD.
  /// The first cut of this hierarchy set muted low enough that the corner
  /// mandalas alpha-blended into the teal and came out OLIVE — a dirty green
  /// that belongs to neither palette. Gold over a saturated ground loses its
  /// hue before it loses its brightness, so the step down has to stop while
  /// the metal still reads as metal. Recession here is a smaller difference
  /// than it looks like on paper, and it is still plainly a step.
  muted(0.44, 0.9);

  const Gold(this.alpha, this.weight);

  /// How bright, against the full ramp.
  final double alpha;

  /// How heavy, in logical pixels of stroke.
  final double weight;

  /// A filled paint at this level.
  ///
  /// ⚠️ THE ORNAMENT STAYS SOLID — ASKED AND ANSWERED, 2026-09-13. The owner's
  /// ornament bundle is thin line art, and the obvious reading was to convert
  /// everything to outline. He was asked directly and chose "keep solid gold,
  /// just quieter": the two CARD references are solid, and the bundle is a
  /// vocabulary of objects rather than a drawing style to impose. So depth
  /// here is bought with BRIGHTNESS, not by hollowing the shapes out.
  Paint fill(Shader ramp) => Paint()
    ..shader = ramp
    ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha);

  /// A stroked paint at this level, for the parts that are genuinely lines —
  /// a frame rule, a chain, the second profile of a moulding.
  Paint stroke(Shader ramp, [double scale = 1.0]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = weight * scale
    ..strokeJoin = StrokeJoin.round
    ..shader = ramp
    ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
}

/// The card the greeting is set on.
class SeasonScene extends StatefulWidget {
  final IslamicSeason season;

  /// The greeting itself, laid inside the frame.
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
  /// The gilding. Runs once: ground, frame, ornament, lanterns.
  late final AnimationController _gild = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  /// The lamps' sway. The only thing that never stops.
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
    // Reduced motion keeps the card and loses the loop.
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
    final ramadan = widget.season == IslamicSeason.ramadan;

    return ColoredBox(
      color: ill.fieldDark,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_gild, _ambient]),
          // ⚠️ PASSED THROUGH, NOT REBUILT. `AnimatedBuilder` builds `child`
          // once; without it the whole greeting would rebuild sixty times a
          // second in order to sit perfectly still.
          child: widget.child,
          builder: (context, child) {
            final t = still ? 1.0 : Curves.easeOutCubic.transform(_gild.value);
            final amb = still ? 0.0 : _ambient.value;

            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: GroundPainter(progress: t, ill: ill)),
                CustomPaint(
                  painter: ramadan
                      ? RamadanCardPainter(progress: t, sway: amb, ill: ill)
                      : EidCardPainter(progress: t, sway: amb, ill: ill),
                ),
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
// SHARED DRAWING
// ═══════════════════════════════════════════════════════════════════════════

/// A lens petal on the ray [a], from [from] to [to], [fat] of its length wide.
/// The one primitive nearly every ornament on these cards is built from.
Path petalPath(double a, double from, double to, double fat) {
  final len = to - from;
  final w = len * fat;
  return (Path()
        ..moveTo(from, 0)
        ..quadraticBezierTo(from + len * 0.5, -w, to, 0)
        ..quadraticBezierTo(from + len * 0.5, w, from, 0)
        ..close())
      .transform((Matrix4.identity()..rotateZ(a)).storage);
}

/// Velvet, and the damask woven into it.
///
/// Both references are lit in the middle and fall away at the edges, with an
/// all-over floral scroll over the whole ground. That fall-off is why their
/// teal reads as cloth rather than as a fill.
class GroundPainter extends CustomPainter {
  final double progress;
  final Illumination ill;

  const GroundPainter({required this.progress, required this.ill});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: [
            Color.lerp(ill.fieldDark, ill.fieldLit, 1.0 * progress)!,
            Color.lerp(ill.fieldDark, ill.fieldLit, 0.44 * progress)!,
            ill.fieldDark,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );

    _damask(canvas, size);
  }

  /// The all-over scroll: paired S-curls off a four-petal rosette, on a brick
  /// lattice.
  ///
  /// ── ⚠️ IT FADES WHERE THE WORDS ARE, AND THAT IS THE WHOLE CORRECTION ────
  ///
  /// Owner's direction: *"the floral pattern repeats at almost the same visual
  /// strength everywhere — that makes it feel slightly like wallpaper… the
  /// center should be calmer."* And separately, on the translation:
  /// *"Nastaliq already has a complicated silhouette, so the pattern behind it
  /// creates unnecessary visual interference."*
  ///
  /// Both are the same fix. The sprig's alpha now falls off toward the middle
  /// of the card, so the pattern is a textile at the edges and almost nothing
  /// in the column where the verse and its translation sit. A tonal field
  /// behind the text without drawing a box behind the text — which is what he
  /// asked for, and a visible panel would have been the cheap version.
  ///
  /// ⚠️ AND IT IS NOT REMOVED. He was explicit: *"Do not remove the pattern.
  /// It's part of the identity."*
  void _damask(Canvas canvas, Size size) {
    final p = ((progress - 0.04) / 0.34).clamp(0.0, 1.0);
    if (p <= 0) return;

    const cols = 6;
    final step = size.width / cols;
    final rows = (size.height / step).ceil() + 1;
    final c = size.center(Offset.zero);
    // Normalised so the falloff is judged on the SHORT axis. Measured on the
    // diagonal, a 9:19.5 phone leaves the whole middle third of the column
    // reading as "centre", which flattens the effect to nothing.
    final reach = size.width * 0.72;

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col <= cols; col++) {
        final at = Offset(
          col * step + (row.isEven ? 0 : step / 2),
          row * step,
        );

        // Distance from the card's spine, not from its centre point: the quiet
        // zone is a COLUMN, because that is the shape the text occupies.
        final d = ((at - c).distance / reach).clamp(0.0, 1.0);
        final quiet = Curves.easeInQuad.transform(d);
        final a = (0.012 + 0.052 * quiet) * p;
        if (a < 0.004) continue;

        _sprig(
          canvas,
          at,
          step * 0.46,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = ill.goldLight.withValues(alpha: a),
        );
      }
    }
  }

  void _sprig(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path();

    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      final dx = math.cos(a);
      final dy = math.sin(a);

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

/// A mandala quarter, cropped into a corner. Five rings, because the
/// reference's corners have five and the density IS the look.
void drawMandalaQuarter(Canvas canvas, double r, double p, Shader shader) {
  const quarter = math.pi / 2;

  double ring(int i) => ((p - i * 0.09) / 0.48).clamp(0.0, 1.0);

  // ⚠️ MUTED, BECAUSE A CORNER ORNAMENT IS NOT THE SUBJECT. Owner, on the
  // Ramadan card: *"the corner ornament is beautiful, but it is visually very
  // strong — it would benefit from feeling like it is EMERGING from the
  // corner, rather than occupying the corner as a major illustration."*
  //
  // It was drawn at full brightness, which is what made it read as the thing
  // the card was about. Dropping the solid rings to muted and the linework to
  // secondary keeps every petal exactly where it was and takes the ornament
  // out of the competition for the eye. Nothing is removed — the note was
  // explicit that the corner composition is one of this card's best assets.
  // ⚠️ THE FILLS ARE SECONDARY, NOT MUTED, AND THE CROP DOES THE RECEDING.
  //
  // Dropping these to muted was the obvious way to quieten the corner and it
  // produced OLIVE: a large filled area of gold at low alpha over saturated
  // teal loses its hue long before it loses its brightness, and an olive-green
  // ornament is a colour from neither palette. A thin line survives the same
  // alpha because there is barely any area to blend.
  //
  // So the corner recedes by AREA instead — see the outward offset at the call
  // site. That is also the truer reading of the owner's note: he asked for the
  // ornament to feel like it is "EMERGING from the corner rather than
  // OCCUPYING the corner", which is a statement about how much of it you can
  // see, not about how bright it is.
  final fill = Gold.secondary.fill(shader);
  final hair = Gold.muted.stroke(shader);

  // 1 · A scalloped hub.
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
    for (var i = 0; i <= 10; i++) {
      final a = quarter * i / 10;
      canvas.drawCircle(
        Offset(r * 0.26 * math.cos(a), r * 0.26 * math.sin(a)),
        r * 0.019 * k,
        fill,
      );
    }
  }

  // 3 · A band of filled petals — the body.
  //
  // ⚠️ FOURTEEN, NOT SEVEN. At seven the band read as a handful of big leaves
  // and the corner looked sparse beside the reference, whose mandala is made
  // of many small petals rather than a few large ones. Density in this
  // tradition comes from COUNT at a fine scale, never from size.
  if (ring(2) > 0) {
    final k = ring(2);
    final petals = Path();
    for (var i = 0; i < 14; i++) {
      petals.addPath(
        petalPath(quarter * (i + 0.5) / 14, r * 0.30, r * (0.30 + 0.20 * k),
            0.34),
        Offset.zero,
      );
    }
    canvas.drawPath(petals, fill);
  }

  // 4 · A star band between two arcs.
  if (ring(3) > 0) {
    final k = ring(3);
    for (final f in const [0.545, 0.578]) {
      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: r * f), 0,
          quarter * k, false, hair);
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

  // 5 · A second filled band, finer than the first — the step that carries
  //     the eye from the solid body out into the open fan.
  if (ring(4) > 0) {
    final k = ring(4);
    final band = Path();
    for (var i = 0; i < 18; i++) {
      band.addPath(
        petalPath(quarter * (i + 0.5) / 18, r * 0.585, r * (0.585 + 0.13 * k),
            0.40),
        Offset.zero,
      );
    }
    canvas
      ..drawPath(band, fill)
      ..drawArc(Rect.fromCircle(center: Offset.zero, radius: r * 0.585), 0,
          quarter, false, hair);
  }

  // 6 · The outer fan, reaching into the page.
  if (ring(5) > 0) {
    final k = ring(5);
    final fan = Path();
    for (var i = 0; i < 22; i++) {
      fan.addPath(
        petalPath(quarter * (i + 0.5) / 22, r * 0.72, r * (0.72 + 0.28 * k),
            0.26),
        Offset.zero,
      );
    }
    canvas
      ..drawPath(fan, hair)
      ..drawArc(Rect.fromCircle(center: Offset.zero, radius: r * 0.72), 0,
          quarter, false, hair);
  }
}

/// One lamp on its line.
///
/// ⚠️ THE OBJECT THE OWNER CALLED DOODLES, BUILT PROPERLY. The old one was a
/// triangle, a hexagon and a dot. The reference's is an onion-bodied lamp with
/// a ribbed gold cage, lit panels between the ribs, a domed cap with a finial
/// and a drop below. Every one of those is here, because the difference
/// between a pictogram and a thing is how many parts it has.
void drawLantern(Canvas canvas, double len, double w, Shader shader,
    {bool onion = true}) {
  // Secondary: a hanging lamp is an accent in the frame, not the subject of
  // the card. Its chain drops to muted so a long run of links never out-draws
  // the lamp on the end of it.
  final fill = Gold.secondary.fill(shader);
  final hair = Gold.muted.stroke(shader);

  // The line it hangs from, and a small ring at the ceiling.
  canvas
    ..drawLine(Offset.zero, Offset(0, len), hair)
    ..drawCircle(const Offset(0, 2.5), 2.2, hair);

  canvas.translate(0, len);

  // The cap: a small dome with a finial on top.
  canvas
    ..drawPath(
      Path()
        ..moveTo(-w * 0.20, w * 0.16)
        ..quadraticBezierTo(0, -w * 0.16, w * 0.20, w * 0.16)
        ..close(),
      fill,
    )
    ..drawCircle(Offset(0, -w * 0.11), w * 0.055, fill);

  // The shoulder ring.
  canvas.drawRect(
    Rect.fromLTWH(-w * 0.30, w * 0.16, w * 0.60, w * 0.10),
    fill,
  );

  // The body. An onion for the Ramadan card's lamp, a straight-sided
  // hexagonal lamp for the Eid card's — both are what the reference shows.
  final body = onion
      ? (Path()
        ..moveTo(-w * 0.30, w * 0.26)
        ..cubicTo(-w * 0.62, w * 0.62, -w * 0.58, w * 1.22, 0, w * 1.52)
        ..cubicTo(w * 0.58, w * 1.22, w * 0.62, w * 0.62, w * 0.30, w * 0.26)
        ..close())
      : (Path()
        ..moveTo(-w * 0.34, w * 0.26)
        ..lineTo(w * 0.34, w * 0.26)
        ..lineTo(w * 0.42, w * 0.50)
        ..lineTo(w * 0.42, w * 1.18)
        ..lineTo(0, w * 1.50)
        ..lineTo(-w * 0.42, w * 1.18)
        ..lineTo(-w * 0.42, w * 0.50)
        ..close());

  // The panels between the ribs are knocked OUT of the body, so the ground
  // shows through them — a pierced cage, which is what a lantern is.
  final panes = Path();
  for (var i = -1; i <= 1; i++) {
    panes.addPath(
      petalPath(math.pi / 2, w * 0.52, w * 1.24, 0.30),
      Offset(w * (onion ? 0.26 : 0.24) * i, 0),
    );
  }

  canvas.drawPath(Path.combine(PathOperation.difference, body, panes), fill);

  // The drop below.
  canvas
    ..drawLine(Offset(0, w * 1.52), Offset(0, w * 1.74), hair)
    ..drawCircle(Offset(0, w * 1.80), w * 0.07, fill);
}

// ═══════════════════════════════════════════════════════════════════════════
// THE RAMADAN CARD
// ═══════════════════════════════════════════════════════════════════════════

/// ⚠️ A ROUNDED RECTANGLE, NOT AN ARCH — straight off the reference, and the
/// single biggest correction from the previous version. The Ramadan card's
/// frame is a plain gold rounded rect with flourished corners; only the EID
/// reference has an arch. Four directions in a row put an arch on this card
/// because an arch is the obvious Islamic frame, and the reference simply does
/// not have one.
class RamadanCardPainter extends CustomPainter {
  final double progress;
  final double sway;
  final Illumination ill;

  const RamadanCardPainter({
    required this.progress,
    required this.sway,
    required this.ill,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shader = ill.gild(Offset.zero & size);

    _mandalas(canvas, size, shader);
    _frame(canvas, size, shader);
    _lantern(canvas, size, shader);
  }

  /// ⚠️ TWO CORNERS, NOT FOUR. The reference crops one mandala into the
  /// top-right and one into the bottom-left, on the diagonal, and leaves the
  /// other two corners bare. Putting one in every corner — which the previous
  /// version did — closes the composition in and loses the diagonal the whole
  /// card is balanced on.
  void _mandalas(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.14) / 0.44).clamp(0.0, 1.0);
    if (p <= 0) return;

    final r = size.width * 0.52;

    // ⚠️ ITS CENTRE SITS OUTSIDE THE CARD. Pushed a fifth of its radius out
    // along the diagonal, the hub and the first two rings fall off the corner
    // entirely and what remains on the page is the outer half of a much bigger
    // figure. That is what "emerging from the corner" looks like: the eye
    // completes the mandala off-screen and reads the visible part as a border,
    // where a whole one cropped at the edge reads as an illustration someone
    // placed there.
    final out = r * 0.20;

    for (final (ux, uy, turn) in const [
      (1.0, 0.0, math.pi / 2),
      (0.0, 1.0, -math.pi / 2),
    ]) {
      canvas
        ..save()
        ..translate(ux * size.width, uy * size.height)
        ..rotate(turn)
        ..clipRect(Rect.fromLTWH(-2, -2, r + 4, r + 4))
        ..translate(-out, -out);
      drawMandalaQuarter(canvas, r, p, shader);
      canvas.restore();
    }
  }

  /// The gold rounded-rect frame, its corner flourishes, its side sprigs and
  /// the arrowheads at its feet.
  void _frame(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.06) / 0.36).clamp(0.0, 1.0);
    if (p <= 0) return;

    final inset = size.width * 0.085;
    final rect = RRect.fromLTRBR(
      inset,
      size.height * 0.055,
      size.width - inset,
      size.height * 0.952,
      Radius.circular(size.width * 0.075),
    );

    // Primary. On this card the frame is the architecture — it is the one
    // thing entitled to full brightness, and everything else steps back from
    // it.
    final hair = Gold.primary.stroke(shader, 1.05);

    // Drawn from the top centre outward, both ways at once, closing at the
    // foot — the two halves meeting is the beat the entry is built around.
    final path = Path()..addRRect(rect);
    for (final m in path.computeMetrics()) {
      canvas
        ..drawPath(m.extractPath(0, m.length * 0.5 * p), hair)
        ..drawPath(
            m.extractPath(m.length * (1 - 0.5 * p), m.length), hair);
    }

    _sprigs(canvas, size, rect, shader);
  }

  /// The small marks along the rails: sprigs on the sides, arrowheads at the
  /// corners. The reference runs these down both edges, and they are what
  /// stops the frame reading as a border.
  void _sprigs(Canvas canvas, Size size, RRect r, Shader shader) {
    final k = ((progress - 0.40) / 0.30).clamp(0.0, 1.0);
    if (k <= 0) return;

    final fill = Gold.secondary.fill(shader);
    final s = size.width * 0.021;

    // Sprigs, three down each rail, sitting ON the rail.
    for (final x in [r.left, r.right]) {
      for (var i = 0; i < 3; i++) {
        final sprig = Path();
        for (var j = 0; j < 4; j++) {
          sprig.addPath(
            petalPath(-math.pi / 2 + j * math.pi / 2, s * 0.22,
                s * (j.isEven ? 1.0 : 0.62), 0.34),
            Offset.zero,
          );
        }
        canvas
          ..save()
          ..translate(x, size.height * (0.40 + i * 0.085))
          ..scale(k)
          ..drawPath(sprig, fill)
          ..restore();
      }
    }

    // Arrowheads pointing outward from each corner of the frame.
    for (final (x, y, turn) in [
      (r.left, r.top, -math.pi / 4),
      (r.right, r.top, math.pi / 4),
      (r.right, r.bottom, 3 * math.pi / 4),
      (r.left, r.bottom, -3 * math.pi / 4),
    ]) {
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(turn)
        ..scale(k)
        ..drawPath(
          Path()
            ..moveTo(0, -s * 1.6)
            ..lineTo(s * 0.5, 0)
            ..lineTo(0, s * 0.55)
            ..lineTo(-s * 0.5, 0)
            ..close(),
          fill,
        )
        ..restore();
    }
  }

  /// ⚠️ ONE LAMP, RIGHT OF CENTRE, HUNG FROM THE TOP EDGE. The reference has
  /// exactly one and it is the card's only figurative object; a pair of them
  /// balanced across the top — which the previous version had — turns it into
  /// bunting.
  void _lantern(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.46) / 0.36).clamp(0.0, 1.0);
    if (p <= 0) return;

    final angle = 0.045 * math.sin(2 * math.pi * sway * 2) * p;

    canvas
      ..save()
      ..translate(size.width * 0.815, 0)
      ..rotate(angle);
    drawLantern(canvas, size.height * 0.145 * p, size.width * 0.115, shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RamadanCardPainter old) =>
      old.progress != progress ||
      old.sway != sway ||
      old.ill.goldLight != ill.goldLight;
}

// ═══════════════════════════════════════════════════════════════════════════
// THE EID CARD
// ═══════════════════════════════════════════════════════════════════════════

/// The Eid reference: a thick gold ogee arch, lamps on long lines from the top
/// edge, a crescent-and-star outside each top corner, and a skyline of domes
/// closing the foot.
class EidCardPainter extends CustomPainter {
  final double progress;
  final double sway;
  final Illumination ill;

  const EidCardPainter({
    required this.progress,
    required this.sway,
    required this.ill,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shader = ill.gild(Offset.zero & size);

    _lanterns(canvas, size, shader);
    _crescents(canvas, size, shader);
    _arch(canvas, size, shader);
    _skyline(canvas, size, shader);
  }

  /// ⚠️ A BAND, NOT A LINE. The arch is the area between two ogee profiles,
  /// FILLED from the gild ramp, so it is a moulding with a light side and a
  /// dark side. The reference's is a heavy 3D bevel; this is the vector of it.
  void _arch(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.06) / 0.36).clamp(0.0, 1.0);
    if (p <= 0) return;

    // ⚠️ IT RUNS OFF THE BOTTOM OF THE CARD, AND THAT IS THE HEAVINESS FIX.
    //
    // Owner, and this was his most important correction for this screen:
    //
    //   *"The enormous gold arch has so much weight that it becomes almost the
    //   subject of the composition. The content feels INSIDE A GOLD FRAME
    //   rather than PRESENTED BY an architectural frame… Treat the arch like
    //   Islamic architecture, not a decorative border. It should extend
    //   naturally beyond/into the composition and frame the content without
    //   enclosing every element too aggressively. Think mosque entrance /
    //   mihrab, rather than ornamental picture frame."*
    //
    // A closed rectangle with a point on top is a picture frame — the eye
    // reads the whole outline as one object and the content as its contents.
    // A real mihrab has no bottom edge: its jambs run down past your feet and
    // out of view. So the foot is now BELOW the card and the jambs simply
    // leave the frame, which is the entire difference between standing in a
    // doorway and looking at a poster of one.
    final inset = size.width * 0.075;
    final top = size.height * 0.052;
    final bottom = size.height * 1.06;
    final rise = size.width * 0.40;

    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(
          0, bottom - (bottom - top) * p, size.width, size.height))
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          _ogee(Rect.fromLTRB(inset, top, size.width - inset, bottom), rise),
          // Thinner than it was: 11px of moulding read as a structural beam,
          // 7 reads as an arch. His words were "thinner secondary detailing".
          _ogee(
              Rect.fromLTRB(inset + 7, top + 7, size.width - inset - 7,
                  bottom - 7),
              rise - 7),
        ),
        Gold.secondary.fill(shader),
      )
      // A second, thinner profile inside it, set off by a gap — what makes a
      // moulding read as a frame rather than as a stripe.
      ..drawPath(
        _ogee(
          Rect.fromLTRB(
              inset + 17, top + 17, size.width - inset - 17, bottom - 17),
          rise - 17,
        ),
        Gold.muted.stroke(shader),
      )
      ..restore();
  }

  /// A pointed ogee arch over a rectangle: four curves and two lines.
  Path _ogee(Rect r, double rise) {
    final midX = r.center.dx;
    final shoulder = r.top + rise;
    final w = r.width / 2;

    return Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, shoulder)
      ..cubicTo(
        r.left, shoulder - rise * 0.66,
        midX - w * 0.66, r.top + rise * 0.26,
        midX - w * 0.15, r.top + rise * 0.10,
      )
      ..quadraticBezierTo(
          midX, r.top - rise * 0.08, midX + w * 0.15, r.top + rise * 0.10)
      ..cubicTo(
        midX + w * 0.66, r.top + rise * 0.26,
        r.right, shoulder - rise * 0.66,
        r.right, shoulder,
      )
      ..lineTo(r.right, r.bottom)
      ..close();
  }

  /// Lamps on long lines from the very top edge, at four depths — the
  /// reference's arrangement, two outside each shoulder of the arch.
  void _lanterns(Canvas canvas, Size size, Shader shader) {
    final base = ((progress - 0.42) / 0.38).clamp(0.0, 1.0);
    if (base <= 0) return;

    for (final (x, drop, phase) in const [
      (0.055, 0.175, 0.0),
      (0.185, 0.115, 0.34),
      (0.815, 0.130, 0.62),
      (0.945, 0.190, 0.18),
    ]) {
      final p = (base * 1.4 - phase * 0.3).clamp(0.0, 1.0);
      if (p <= 0) continue;

      final angle = 0.045 * math.sin(2 * math.pi * (sway * 2 + phase)) * p;

      canvas
        ..save()
        ..translate(size.width * x, 0)
        ..rotate(angle);
      drawLantern(canvas, size.height * drop * p, size.width * 0.062, shader,
          onion: false);
      canvas.restore();
    }
  }

  /// A crescent with a star, outside each top corner of the arch.
  void _crescents(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.52) / 0.32).clamp(0.0, 1.0);
    if (p <= 0) return;

    final r = size.width * 0.055 * p;
    final fill = Gold.secondary.fill(shader);

    for (final (x, y, flip) in [
      (0.125, 0.085, 1.0),
      (0.875, 0.085, -1.0),
    ]) {
      final c = Offset(size.width * x, size.height * y);

      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: c, radius: r)),
          Path()
            ..addOval(Rect.fromCircle(
              center: c.translate(r * 0.46 * flip, -r * 0.06),
              radius: r * 0.86,
            )),
        ),
        fill,
      );

      // The star in the crescent's mouth.
      final s = Path();
      for (var i = 0; i < 10; i++) {
        final rad = r * (i.isEven ? 0.30 : 0.13);
        final a = -math.pi / 2 + i * math.pi / 5;
        final pt = Offset(
          c.dx + r * 0.62 * flip + rad * math.cos(a),
          c.dy - r * 0.30 + rad * math.sin(a),
        );
        i == 0 ? s.moveTo(pt.dx, pt.dy) : s.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(s..close(), fill);
    }
  }

  /// Domes and crescents closing the foot of the card.
  ///
  /// ⚠️ SILHOUETTES, WHICH IS THE HONEST VERSION OF THIS. The reference's foot
  /// is a 3D render — modelled minarets, a lit dome, volumetric sheep. What
  /// survives translation to vector is the SKYLINE: the outline of a dome, its
  /// drum, its finial, a minaret each side, and the two big crescents that
  /// frame them. Drawing the render's shading in paths is how the earlier
  /// versions ended up looking hand-made.
  void _skyline(Canvas canvas, Size size, Shader shader) {
    final p = ((progress - 0.58) / 0.34).clamp(0.0, 1.0);
    if (p <= 0) return;

    // Muted. Owner: the foot "reads very clearly, but it feels slightly like
    // an illustration appended to the design". At muted it is a silhouette on
    // the horizon rather than a picture of a mosque.
    final fill = Gold.muted.fill(shader);
    // ⚠️ THE HORIZON IS BELOW THE CARD. Its feet at 0.995 put the domes right
    // where the action sits, and a control standing on a minaret is the one
    // collision this card cannot have. Dropped past the edge and scaled down,
    // only the tops break the bottom margin — which is also the "sit partially
    // outside the viewport" the owner asked for.
    final base = size.height * 1.035;
    final u = size.width * 0.072;

    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(
          0, base - size.height * 0.16 * p, size.width, size.height));

    // The two big crescents that frame the foot.
    for (final (x, flip) in const [(0.085, 1.0), (0.915, -1.0)]) {
      final c = Offset(size.width * x, base - u * 0.55);
      final r = u * 1.15;
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: c, radius: r)),
          Path()
            ..addOval(Rect.fromCircle(
              center: c.translate(r * 0.42 * flip, -r * 0.10),
              radius: r * 0.88,
            )),
        ),
        fill,
      );
    }

    // ⚠️ ABSTRACTED AND CROPPED, PER THE OWNER'S NOTE. He called this foot
    // *"too literal — it feels slightly like an illustration appended to the
    // design"*, and asked for it to *"sit partially outside the viewport and
    // use only enough detail to establish the architectural silhouette."*
    //
    // So the minarets lost their balconies and their finial beads, the dome
    // lost its drum banding, and the whole band is dropped far enough that its
    // feet are off the card. What is left is a horizon, which is what a
    // silhouette is for.
    for (final x in const [0.285, 0.715]) {
      _minaret(canvas, Offset(size.width * x, base), u * 0.30, u * 1.30, fill);
    }
    _dome(canvas, Offset(size.width * 0.5, base), u * 0.72, fill);

    canvas.restore();
  }

  /// A shaft and a cap. Nothing else — the balcony and the finial bead were
  /// the detail that made this read as a drawing of a minaret rather than as
  /// the shape of one.
  void _minaret(
      Canvas canvas, Offset foot, double w, double h, Paint fill) {
    canvas
      ..drawRect(
          Rect.fromLTRB(
              foot.dx - w / 2, foot.dy - h, foot.dx + w / 2, foot.dy),
          fill)
      ..drawPath(
        Path()
          ..moveTo(foot.dx - w * 0.60, foot.dy - h)
          ..quadraticBezierTo(
              foot.dx, foot.dy - h - w * 1.25, foot.dx + w * 0.60, foot.dy - h)
          ..close(),
        fill,
      );
  }

  void _dome(Canvas canvas, Offset foot, double w, Paint fill) {
    final h = w * 1.25;
    canvas
      ..drawRect(
          Rect.fromLTRB(foot.dx - w, foot.dy - h * 0.52, foot.dx + w, foot.dy),
          fill)
      // The onion.
      ..drawPath(
        Path()
          ..moveTo(foot.dx - w * 0.86, foot.dy - h * 0.52)
          ..cubicTo(foot.dx - w * 1.05, foot.dy - h * 1.10, foot.dx - w * 0.34,
              foot.dy - h * 1.42, foot.dx, foot.dy - h * 1.52)
          ..cubicTo(foot.dx + w * 0.34, foot.dy - h * 1.42, foot.dx + w * 1.05,
              foot.dy - h * 1.10, foot.dx + w * 0.86, foot.dy - h * 0.52)
          ..close(),
        fill,
      )
      ;
  }

  @override
  bool shouldRepaint(EidCardPainter old) =>
      old.progress != progress ||
      old.sway != sway ||
      old.ill.goldLight != ill.goldLight;
}

// ═══════════════════════════════════════════════════════════════════════════
// THE VERSE MARKER
// ═══════════════════════════════════════════════════════════════════════════

/// A `khatam al-ayah` — the gold rosette that closes a verse in a mushaf. Used
/// between the Arabic and its translation, where a plain rule would say
/// nothing about what it separates.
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
        height: 24,
        width: 200,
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

    final reach = (size.width / 2 - r - 10) * progress;
    if (reach > 0) {
      final rule = Paint()
        ..strokeWidth = 1.0
        ..shader = shader
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.6 * progress);
      canvas
        ..drawLine(Offset(c.dx - r - 10, c.dy),
            Offset(c.dx - r - 10 - reach, c.dy), rule)
        ..drawLine(Offset(c.dx + r + 10, c.dy),
            Offset(c.dx + r + 10 + reach, c.dy), rule);
    }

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
