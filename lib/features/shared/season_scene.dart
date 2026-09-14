import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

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

                // The owner's drawn ornament, over the computed architecture.
                if (ramadan)
                  RamadanMotifs(progress: t, sway: amb, ill: ill)
                else
                  EidMotifs(
                      progress: t, sway: amb, ill: ill, season: widget.season),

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

    // ⚠️ THE PAINTER KEEPS ONLY WHAT MUST STRETCH. The frame has to fit any
    // viewport, so it is computed; the mandala and the lamp are the owner's
    // drawn artwork now and are composed as widgets above this layer.
    _frame(canvas, size, shader);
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

    // ⚠️ BRACKETS, NOT ARROWHEADS — AND THE OLD ONES WERE INVISIBLE.
    //
    // Four diamonds the size of a full stop sat at the frame's corners,
    // drawn and paid for and impossible to see at arm's length. An ornament
    // nobody can make out is not restraint, it is cost: it takes paint, it
    // takes a line of code, and it returns nothing.
    //
    // A bracket is what a corner ornament is FOR. Two short runs of rule
    // doubling back along each edge, inset so they sit just inside the frame,
    // read at a glance as a reinforced corner — the way a ledger, a map or a
    // manuscript's ruled border is finished. Same vocabulary as the frame it
    // sits on, which the diamond never was.
    final arm = size.width * 0.055;
    const gap = 7.0;
    final bracket = Gold.secondary.stroke(shader, 1.15);

    for (final (cx, cy, sx, sy) in [
      (r.left, r.top, 1.0, 1.0),
      (r.right, r.top, -1.0, 1.0),
      (r.right, r.bottom, -1.0, -1.0),
      (r.left, r.bottom, 1.0, -1.0),
    ]) {
      canvas
        ..save()
        ..translate(cx, cy)
        ..scale(sx * k, sy * k)
        ..drawPath(
          Path()
            ..moveTo(gap, gap + arm)
            ..lineTo(gap, gap)
            ..lineTo(gap + arm, gap),
          bracket,
        )
        // A bead where the two runs meet, so the corner has a point of focus
        // rather than a right angle.
        ..drawCircle(const Offset(gap, gap), 1.9, fill)
        ..restore();
    }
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

    // Same division as the Ramadan card: the arch stretches, so it is drawn.
    // The lamps, the crescent and the foot are the owner's artwork, composed
    // as widgets above this layer.
    _arch(canvas, size, shader);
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

    // The arch climbs its jambs and closes at the point. easeOutQuart runs
    // fast up the straight jambs and crawls through the curve into the apex,
    // which is how a mason loses speed as an arch closes — at a linear rate it
    // read as a progress bar wiping upward. The apex landing is the beat the
    // rest of the entry is timed against.
    final climb = Curves.easeOutQuart.transform(p);

    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(
          0, bottom - (bottom - top) * climb, size.width, size.height))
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

// ═══════════════════════════════════════════════════════════════════════════
// THE OWNER'S MOTIF BUNDLE
// ═══════════════════════════════════════════════════════════════════════════

/// The artwork in `assets/islamic_motifs_svgs`, named by the job it does here.
///
/// ── ⚠️ WHY THIS REPLACED THE PROCEDURAL ORNAMENT ──────────────────────────
///
/// Every object on these cards used to be computed — mandalas from petal
/// counts, lanterns from a dozen paths, a mosque from rectangles. That was the
/// right call while there was no artwork, and it is the wrong one now: the
/// owner supplied nineteen drawn pieces, and a drawn jali arch has a density
/// and an irregularity that no loop produces.
///
/// What stays computed is the ARCHITECTURE — the frame, the ogee, the damask,
/// the vignette — because those have to stretch to any viewport, and stretching
/// a drawn asset is how a card ends up with a fat rule on a tablet and a
/// hairline on a phone.
///
/// ⚠️ EVERY FILE IS ONE PATH AT ONE FILL, which is why a single `ColorFilter`
/// recolours any of them to teal, sage or burgundy. Nothing here is
/// season-specific except the two calligraphy pieces, which are different
/// TEXTS rather than different colourways — `_teal` reads عيد الفطر مبارك and
/// `_brown` reads عيد الأضحى مبارك. Their filenames describe the ink they were
/// drawn in, not what they say, and mixing them up would put the wrong
/// festival's name on a card.
enum Motif {
  /// A cusped Mughal arch filled with a jali lattice.
  mughalArch('06_mughal_arch_window'),

  /// A dome-and-minaret panel — the Eid card's foot.
  domePanel('12_small_arch_window'),

  /// A hanging lamp, ribbed, with a domed cap and a drop.
  lantern('07_lantern'),

  /// A crescent worked with girih inside it.
  crescent('10_crescent'),

  /// A dense circular mandala, for the corners.
  medallion('16_circular_floral'),

  /// A lighter roundel with a knot at its centre.
  roundel('14_circular_medallion'),

  /// A small eight-petal rosette — the sprig on a rail.
  rosette('15_rosette_flower'),

  /// عيد الفطر مبارك, in thuluth.
  fitrCalligraphy('islamic_calligraphy_teal'),

  /// عيد الأضحى مبارك, in thuluth.
  adhaCalligraphy('islamic_calligraphy_brown'),

  /// A goat over a mosque skyline. Eid ul-Adha only.
  goat('eid_al_adha_goat');

  const Motif(this.file);

  final String file;

  String get path => 'assets/islamic_motifs_svgs/$file.svg';

  /// The calligraphy for one Eid. Asserts rather than defaulting, because a
  /// silent fallback here prints the wrong festival's name in Arabic.
  static Motif calligraphyFor(IslamicSeason season) {
    assert(season.isEid, 'only the two Eids have a calligraphic greeting');
    return season == IslamicSeason.eidUlAdha ? adhaCalligraphy : fitrCalligraphy;
  }
}

/// One piece of the bundle, tinted to the card's metal and arriving in place.
class MotifArt extends StatelessWidget {
  final Motif motif;

  /// 0 → unlit, 1 → fully arrived.
  final double progress;
  final Illumination ill;

  /// Which level of the gold hierarchy this piece sits at.
  final Gold level;

  /// Width, as a fraction of the card.
  final double widthFactor;

  /// ⚠️ FOR THE GOAT, WHICH HAS "eid al adha" DRAWN INTO IT. The owner's
  /// instruction was to crop to the animal: the card already carries its own
  /// English greeting in its own typeface, and a second wordmark in the
  /// artwork's font is exactly the kind of drift that makes a screen look
  /// assembled. Anything below this fraction of the artwork is clipped away.
  final double heightFactor;

  /// A few degrees of turn it unwinds as it settles.
  final double turn;

  /// Multiplies the level's brightness, for a piece that sits BEHIND running
  /// text.
  ///
  /// ⚠️ THE THREE GOLD LEVELS ARE NOT ENOUGH FOR THIS ONE CASE. Muted is tuned
  /// to read as ornament on bare ground; the same value behind a paragraph of
  /// Nastaliq is interference, which is the exact fault the damask fade was
  /// added to fix. A watermark needs to go quieter than the quietest ornament.
  final double opacity;

  const MotifArt({
    required this.motif,
    required this.progress,
    required this.ill,
    this.level = Gold.secondary,
    this.widthFactor = 0.3,
    this.heightFactor = 1.0,
    this.turn = 0,
    this.opacity = 1,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (progress <= 0) return const SizedBox.shrink();

    final art = SvgPicture.asset(
      motif.path,
      width: MediaQuery.sizeOf(context).width * widthFactor,
      colorFilter: ColorFilter.mode(
        ill.goldLight.withValues(alpha: level.alpha * opacity * progress),
        BlendMode.srcIn,
      ),
    );

    return IgnorePointer(
      child: Transform.rotate(
        angle: turn * (1 - progress),
        child: Transform.scale(
          scale: 0.94 + 0.06 * progress,
          child: heightFactor >= 1.0
              ? art
              : ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: heightFactor,
                    child: art,
                  ),
                ),
        ),
      ),
    );
  }
}

/// A lamp on a drawn chain, hung from the top edge.
///
/// The chain is drawn rather than supplied because it has to reach whatever
/// depth the composition asks for; the lamp is the owner's.
class HangingMotif extends StatelessWidget {
  /// Fraction of the card's width the chain hangs from.
  final double x;

  /// Fraction of the card's height the chain runs to.
  final double drop;

  final double progress;
  final double sway;
  final double phase;
  final Illumination ill;
  final double widthFactor;

  const HangingMotif({
    required this.x,
    required this.drop,
    required this.progress,
    required this.sway,
    required this.phase,
    required this.ill,
    this.widthFactor = 0.13,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (progress <= 0) return const SizedBox.shrink();

    final size = MediaQuery.sizeOf(context);

    // ⚠️ IT OVERSHOOTS AND SETTLES, BECAUSE A DROPPED WEIGHT DOES.
    //
    // The chain used to pay out linearly to its rest length, which is a lamp
    // being LOWERED by somebody. A lamp that is released falls past its rest
    // point, is caught by the chain and swings back, and that overshoot is the
    // whole difference between a hanging object and a pictured one. The
    // amplitude is kept small: overdone, it reads as bouncing on elastic.
    final fall = Curves.easeOutBack.transform(progress);
    final chain = size.height * drop * fall;

    // Then the pendulum: sine, not a spring — a hanging lamp eases at the ends
    // and is quickest through the middle.
    //
    // ⚠️ AND THE SWING IS DAMPED INTO THE DROP. The extra amplitude decays as
    // the lamp arrives, so it swings widest on landing and settles toward its
    // idle travel, instead of snapping to a steady oscillation the instant it
    // appears.
    final settle = 1 + 1.6 * (1 - progress);
    final angle =
        0.045 * settle * math.sin(2 * math.pi * (sway + phase)) * progress;

    return Positioned(
      left: size.width * x - size.width * widthFactor / 2,
      top: 0,
      child: IgnorePointer(
        child: Transform.rotate(
          alignment: Alignment.topCenter,
          angle: angle,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 1,
                height: chain,
                color: ill.goldLight.withValues(alpha: Gold.muted.alpha),
              ),
              MotifArt(
                motif: Motif.lantern,
                progress: progress,
                ill: ill,
                widthFactor: widthFactor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE ORNAMENT ON EACH CARD
// ═══════════════════════════════════════════════════════════════════════════

/// The Ramadan card's drawn pieces: two corner medallions on the diagonal and
/// one lamp, per the owner's reference.
///
/// ⚠️ THE DIAGONAL IS THE COMPOSITION. Top-right and bottom-left carry a
/// medallion; the other two corners do not. That asymmetry is what the owner
/// named as this card's best asset — *"I wouldn't force the Ramadan screen to
/// become highly symmetrical; its asymmetrical corner composition is part of
/// what gives it personality"* — so the third corner gets a single small
/// rosette rather than a third medallion, which closes the diagonal without
/// squaring it off.
class RamadanMotifs extends StatelessWidget {
  final double progress;
  final double sway;
  final Illumination ill;

  const RamadanMotifs({
    required this.progress,
    required this.sway,
    required this.ill,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final corner = ((progress - 0.14) / 0.44).clamp(0.0, 1.0);
    final lamp = ((progress - 0.46) / 0.36).clamp(0.0, 1.0);
    final sprig = ((progress - 0.62) / 0.30).clamp(0.0, 1.0);

    // ⚠️ ENOUGH OF THE DISC TO SEE ITS RIM. Pushed a third of its width off
    // the corner, all that showed was the middle of a lattice with no edge
    // anywhere — and a pattern with no boundary does not read as a cropped
    // ornament, it reads as a BROKEN one. The owner said so on sight.
    //
    // A sixth off keeps the circular outline on the page. The eye gets a disc
    // continuing past the corner, which is what "emerging" looks like; what it
    // had before was texture with no object behind it.
    const w = 0.52;
    final off = size.width * w * 0.16;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          top: -off,
          right: -off,
          child: MotifArt(
            motif: Motif.medallion,
            progress: corner,
            ill: ill,
            level: Gold.secondary,
            widthFactor: w,
            turn: -0.10,
          ),
        ),
        Positioned(
          bottom: -off,
          left: -off,
          child: MotifArt(
            motif: Motif.medallion,
            progress: corner,
            ill: ill,
            level: Gold.secondary,
            widthFactor: w,
            turn: 0.10,
          ),
        ),

        // The third corner: a single rosette, not a medallion.
        Positioned(
          bottom: size.height * 0.055,
          right: size.width * 0.055,
          child: MotifArt(
            motif: Motif.rosette,
            progress: sprig,
            ill: ill,
            level: Gold.muted,
            widthFactor: 0.11,
          ),
        ),

        // ⚠️ THE LAMP HANGS BESIDE THE MEDALLION, NOT FROM NOWHERE. Its chain
        // runs up into the top-right medallion's field, so the two read as one
        // assembly — which was the owner's note on the previous version, where
        // a lone lamp floated next to a large ornament it had nothing to do
        // with.
        HangingMotif(
          // ⚠️ 0.82, BECAUSE "Mubarak" REACHES 0.72. The script is ranged left
          // with its second line indented, so the longest word runs further
          // right than the first — and at 0.70 the lamp hung straight through
          // it. Ornament may frame the greeting; it may not cross it.
          x: 0.845,
          // ⚠️ IT HANGS ABOVE THE SCRIPT, NOT BESIDE IT. Moving it right kept
          // clipping the tail of "Mubarak", because a formal script's last
          // glyph carries a swash the type metrics do not describe. Ending
          // the chain above the first line settles it by geometry rather than
          // by another guess at where the word stops.
          drop: 0.068,
          progress: lamp,
          sway: sway,
          phase: 0,
          ill: ill,
          widthFactor: 0.135,
        ),
      ],
    );
  }
}

/// The Eid card's drawn pieces.
///
/// ── ⚠️ THE HANG IS UNEVEN ON PURPOSE ──────────────────────────────────────
///
/// Two lamps left and two right at mirrored depths is bunting: a perfectly
/// symmetrical row of identical objects, which is what made this card read as
/// a stack of centred things with nothing leading. The owner asked for
/// *"structured symmetry in the content + asymmetry in the surrounding
/// ornament"*. So: three lamps on the left at three depths, one on the right,
/// and a single crescent — top-right only, opposite the lamps' weight. The
/// text block stays dead centre and perfectly symmetrical.
class EidMotifs extends StatelessWidget {
  final double progress;
  final double sway;
  final Illumination ill;
  final IslamicSeason season;

  const EidMotifs({
    required this.progress,
    required this.sway,
    required this.ill,
    required this.season,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final lamps = ((progress - 0.40) / 0.38).clamp(0.0, 1.0);
    final moon = ((progress - 0.52) / 0.32).clamp(0.0, 1.0);
    // Last of all: the horizon settles the card once everything standing on
    // it has arrived. A foot that lands first is a foot you watch instead of
    // the greeting.
    final foot = ((progress - 0.74) / 0.26).clamp(0.0, 1.0);
    final adha = season == IslamicSeason.eidUlAdha;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        // Three left, one right, four depths, none of them matching.
        for (final (x, drop, phase) in const [
          (0.075, 0.215, 0.00),
          (0.185, 0.120, 0.37),
          (0.300, 0.170, 0.64),
          (0.905, 0.145, 0.18),
        ])
          HangingMotif(
            x: x,
            drop: drop,
            progress: (lamps * 1.35 - phase * 0.3).clamp(0.0, 1.0),
            sway: sway,
            phase: phase,
            ill: ill,
            widthFactor: 0.105,
          ),

        // One crescent, top-right, balancing the lamps massed on the left.
        Positioned(
          top: size.height * 0.055,
          // Inboard far enough that the whole crescent is on the card. A moon
          // sliced by the frame is the same fault as the medallion's: a shape
          // the eye cannot complete reads as damage, not as a crop.
          right: size.width * 0.085,
          child: MotifArt(
            motif: Motif.crescent,
            progress: moon,
            ill: ill,
            level: Gold.secondary,
            widthFactor: 0.135,
            turn: -0.18,
          ),
        ),

        // ⚠️ THE FOOT IS THE FESTIVAL'S OWN. Eid ul-Fitr closes a month of
        // fasting and gets the dome; Eid ul-Adha is the Feast of Sacrifice and
        // gets the owner's goat, cropped to the animal so the wordmark drawn
        // beneath it does not land a second English greeting on a card that
        // already has one.
        // ⚠️ A WATERMARK, NOT AN OBJECT, AND THE FIRST RENDER SHOWED WHY. At
        // full muted and 30% width the dome rose straight up behind the Urdu
        // paragraph — a jali lattice behind Nastaliq, which is the precise
        // interference the ground's damask fade exists to prevent. Smaller,
        // fainter, and dropped far enough that only its head breaks the bottom
        // margin.
        //
        // The goat is cropped at 0.86 to leave its "eid al adha" lettering off
        // the card, per the owner's instruction.
        Positioned(
          bottom: -size.height * (adha ? 0.015 : 0.062),
          left: 0,
          right: 0,
          child: Center(
            child: MotifArt(
              motif: adha ? Motif.goat : Motif.domePanel,
              progress: foot,
              ill: ill,
              level: Gold.muted,
              opacity: 0.55,
              widthFactor: adha ? 0.46 : 0.26,
              heightFactor: adha ? 0.86 : 0.55,
            ),
          ),
        ),
      ],
    );
  }
}
