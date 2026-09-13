import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme.dart';
import '../../core/islamic_calendar.dart';
import '../../widgets/geometric_pattern_overlay.dart';

/// The illuminated page the greeting screens are set on.
///
/// ── ⚠️ THIS REPLACED A NIGHT SKY, AND THE REPLACEMENT WAS A DIRECTION CHANGE
///
/// The first version was an atmospheric scene: a gradient sky, glowing
/// lanterns, a haloed moon, twinkling stars, drifting motes. It was polished
/// and it was wrong. `04 - DESIGN/TASTE/Visual-Language.md` names the owner's
/// rejection triggers outright — excessive glow, unnecessary gradients,
/// excessive blur, visual noise — and that scene was built out of four of
/// them. The same file names the failure mode it represents: *"polished work
/// is rejected when the visual language is generic or disconnected from the
/// established reference set"*, which is the one that looks like success right
/// up until it is rejected.
///
/// The owner then supplied two references. Both are FLAT: layered, matte,
/// paper-cut, with no glow anywhere. They are structured by an arch, by
/// geometry and by ornament rather than by atmosphere. So the direction was
/// restarted rather than adjusted — `Visual-Language.md` is explicit that a
/// minor mutation after a fundamental rejection is itself a rejection trigger.
///
/// ── ⚠️ THE REFERENCES SUPPLY STRUCTURE, NOT COLOUR ────────────────────────
///
/// `04 - DESIGN/TASTE/Color.md` carries a rule the owner set on 2026-09-01,
/// after rejecting a draft for exactly this: *"Reference images are
/// references. They are not the final design. Reference material informs
/// structure, typography, composition and rhythm. It does not supply
/// colour."* It goes further and names the specific habit to avoid —
/// "choosing a considered neutral" — because it invents a colour the product
/// does not have.
///
/// Both references are cream-and-sage. Not one of their colours is here. Every
/// tone below is a named constant from `theme.dart`, out of the Ramadan
/// palette the owner reviewed and approved.
///
/// ── ⚠️ AND THE GROUND IS LIGHT NOW, WHICH REVERSES AN EARLIER CALL ────────
///
/// The night-sky version argued this screen must always be dark because "a
/// light-mode night sky is not a thing". True, and no longer relevant: this is
/// an illuminated page, not a sky. It uses the Ramadan DAY palette in both
/// themes, which is a deliberate single-world decision rather than an
/// oversight.
///
/// ── THE GEOMETRY IS THE APP'S OWN ─────────────────────────────────────────
///
/// `pattern_geo.svg` is an 8-fold khatam star lattice — the same family as the
/// reference's band — and `pattern_radiate.svg` is a centre-anchored burst,
/// which is the corner rosette. Drawing girih by hand would have been a second
/// implementation of something the app already ships, and CLAUDE.md rule 7
/// asks for these patterns on an overlay like this, animated.
class SeasonScene extends StatefulWidget {
  final IslamicSeason season;

  /// The greeting itself, laid over the page.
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
  /// The assembly. Runs once: the band wipes down, the arch's hairline draws
  /// itself, the crescent strokes on, the lanterns drop, the corner mandalas
  /// unfurl.
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  /// The one thing that never stops — the lanterns swing. Both references hang
  /// lanterns on threads, and a thread that does not move is a drawn line.
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _entry.forward();
  }

  @override
  void dispose() {
    _entry.dispose();
    _ambient.dispose();
    super.dispose();
  }

  bool get _isRamadan => widget.season == IslamicSeason.ramadan;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    // ⚠️ READ ONCE, PASSED DOWN. A CustomPainter has no BuildContext, so the
    // palette cannot be looked up inside one — and the alternative, constants
    // baked into the painters, is exactly what made this card Ramadan-only.
    // Handed in, the same painters draw teal in Ramadan and sage at Eid.
    final pal = context.palette;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_entry, _ambient]),
        // ⚠️ PASSED THROUGH, NOT REBUILT. `AnimatedBuilder` builds `child`
        // once; without it the whole greeting's text tree would rebuild sixty
        // times a second to sit still.
        child: widget.child,
        builder: (context, child) {
          final t = still ? 1.0 : Curves.easeOutCubic.transform(_entry.value);
          final swing = still ? 0.0 : _ambient.value;

          return Stack(
            fit: StackFit.expand,
            children: [
              // 1 · The page.
              ColoredBox(color: pal.page),

              // ⚠️ NO FULL-PAGE WATERMARK HERE ANY MORE, AND THAT IS THE POINT.
              //
              // A `radiate` burst sat across the whole page at 5%, on both
              // cards, as a tone-on-tone print. `radiate` is a centre-anchored
              // burst: stretched over a 9:19.5 page its rings become metre-long
              // arcs running clear across the lower half, crossing under the
              // verse and the button. Faint, and still four stray lines — the
              // exact thing the owner rejected twice. Each card carries its own
              // ground instead: Ramadan the lattice inside its band, Eid its
              // own `background_pattern.svg`.

              if (_isRamadan)
                ..._ramadanLayers(t, swing, pal)
              else
                ..._eidLayers(t, swing, pal),

              child!,
            ],
          );
        },
      ),
    );
  }

  // ── Ramadan ───────────────────────────────────────────────────────────────

  List<Widget> _ramadanLayers(double t, double swing, SeasonPalette pal) {
    // The band wipes down from the top edge over the first third of the
    // assembly, carrying its lattice with it.
    final bandIn = (t / 0.34).clamp(0.0, 1.0);

    return [
      // 3 · The navy field, with the mihrab carved out of its lower edge.
      Align(
        alignment: Alignment.topCenter,
        child: FractionallySizedBox(
          heightFactor: 0.40,
          widthFactor: 1,
          child: ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: bandIn,
              child: ClipPath(
                clipper: const _MihrabBandClipper(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: pal.textPrimary),
                    // ⚠️ 0.16, NOT 0.08. Rule 7's 8% is for a hero card
                    // carrying text on top of it. Nothing sits on this band —
                    // it is the ornament — and at 8% the lattice is invisible
                    // against its own navy.
                    GeometricPatternOverlay(
                      opacity: 0.16,
                      variant: PatternVariant.geo,
                      color: pal.accentSoft,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),

      // 4 · The gold hairline, drawing itself around the arch.
      Align(
        alignment: Alignment.topCenter,
        child: FractionallySizedBox(
          heightFactor: 0.40,
          widthFactor: 1,
          child: CustomPaint(
            painter: _ArchOutlinePainter(
              progress: ((t - 0.22) / 0.40).clamp(0.0, 1.0),
              pal: pal,
            ),
          ),
        ),
      ),

      // 5 · The crescent and its hanging star, inside the arch.
      Align(
        alignment: Alignment.topCenter,
        child: FractionallySizedBox(
          heightFactor: 0.40,
          widthFactor: 1,
          child: CustomPaint(
            painter: _CrescentPainter(progress: t, pal: pal),
          ),
        ),
      ),

      // 6 · Two lanterns hanging inside the arch.
      //
      // ⚠️ THE SAME ARTWORK THE EID CARD USES, NOT A SECOND PAINTED ONE. The
      // painted pair here were four strokes and a dot apiece — the "lines upon
      // lines" the owner named. A lantern is not a seasonal object: the
      // designed lamp is gold on cream, which is this palette already.
      for (final l in const [(0.265, 0.115, 0.44, 0.00), (0.735, 0.132, 0.54, 0.41)])
        _HangingLantern(
          x: l.$1,
          drop: l.$2,
          delay: l.$3,
          phase: l.$4,
          progress: t,
          swing: swing,
        ),

      // 7 · Rosettes cropped into the bottom corners, closing the page the way
      // the arch opens it — the same motif as the Eid card, tinted to this
      // card's own gold so it reads as a watermark rather than as a second
      // palette. Flattened to one tone on purpose: at a cropped corner a
      // two-tone figure competes with the arch, a silhouette does not.
      _SvgOrnament(
        asset: 'assets/eid_svg_assets/arabesque_motif.svg',
        alignment: Alignment.bottomLeft,
        widthFactor: 0.40,
        bleed: const Offset(-0.40, 0.40),
        tint: pal.accentSoft,
        opacity: 0.50,
        progress: t,
        delay: 0.60,
        turn: 0.14,
      ),
      _SvgOrnament(
        asset: 'assets/eid_svg_assets/arabesque_motif.svg',
        alignment: Alignment.bottomRight,
        widthFactor: 0.40,
        bleed: const Offset(0.40, 0.40),
        tint: pal.accentSoft,
        opacity: 0.50,
        progress: t,
        delay: 0.70,
        turn: -0.14,
      ),
    ];
  }

  // ── Eid ───────────────────────────────────────────────────────────────────

  List<Widget> _eidLayers(double t, double swing, SeasonPalette pal) {
    return [
      // ⚠️ REAL ARTWORK, NOT PAINTER STROKES — THE OWNER'S CALL, AND HE WAS
      // RIGHT. The first Eid card drew its rosettes, its lanterns and its
      // mosque with  paths, and it read as what it was: lines upon
      // lines, a doodle rather than a design. These are his own SVGs from
      // , with real fills, real outlines and a
      // considered silhouette.
      //
      // They are still ANIMATED — the assets are the drawing, the motion is
      // still ours: the ground settles, the motifs unfurl, the lanterns drop
      // and swing, the architecture rises.

      // The tone-on-tone ground. Ships with its own cream rect, so it is the
      // page rather than a layer over it.
      Opacity(
        opacity: (t * 1.2).clamp(0.0, 1.0),
        child: SvgPicture.asset(
          'assets/eid_svg_assets/background_pattern.svg',
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        ),
      ),

      // Arabesque motifs, cropped into the two top corners. Small, and pushed
      // a third of their own width off the page on each axis: what shows is a
      // slice of a bigger figure, so it frames the corner instead of sitting
      // in it. The lanterns then have the whole top edge between them.
      _SvgOrnament(
        asset: 'assets/eid_svg_assets/arabesque_motif.svg',
        alignment: Alignment.topLeft,
        widthFactor: 0.30,
        bleed: const Offset(-0.34, -0.34),
        progress: t,
        delay: 0.40,
        turn: -0.10,
      ),
      _SvgOrnament(
        asset: 'assets/eid_svg_assets/arabesque_motif.svg',
        alignment: Alignment.topRight,
        widthFactor: 0.30,
        bleed: const Offset(0.34, -0.34),
        progress: t,
        delay: 0.52,
        turn: 0.12,
      ),

      // The bottom-left counterweight. The architecture anchors one bottom
      // corner and the other was a dead quarter of the page; the same motif,
      // quieter and cropped harder, closes the frame.
      _SvgOrnament(
        asset: 'assets/eid_svg_assets/arabesque_motif.svg',
        alignment: Alignment.bottomLeft,
        widthFactor: 0.34,
        bleed: const Offset(-0.42, 0.40),
        opacity: 0.55,
        progress: t,
        delay: 0.64,
        turn: 0.14,
      ),

      // The architecture, rising from the foot of the page.
      _SvgOrnament(
        asset: 'assets/eid_svg_assets/mosque_architecture.svg',
        alignment: Alignment.bottomRight,
        widthFactor: 0.52,
        bleed: const Offset(0.06, 0),
        progress: t,
        delay: 0.30,
        rise: 0.08,
      ),

      // Lanterns, dropping on their threads and then swinging. Spread across
      // the top edge INSIDE the corner motifs, with uneven drops — four lamps
      // hung at one height is a garland, not a composition.
      for (final l in const [
        (0.22, 0.052, 0.42, 0.00),
        (0.37, 0.022, 0.52, 0.34),
        (0.63, 0.034, 0.60, 0.61),
        (0.79, 0.064, 0.68, 0.18),
      ])
        _HangingLantern(
          x: l.$1,
          drop: l.$2,
          delay: l.$3,
          phase: l.$4,
          progress: t,
          swing: swing,
        ),
    ];
  }
}

// ════════════════════════════════════════════════════════════════════════════
// THE ARCH
// ════════════════════════════════════════════════════════════════════════════

/// The mihrab profile, in a box of [size].
///
/// ⚠️ A CUSPED ARCH, NOT A SEMICIRCLE. The reference's arch has a pointed apex
/// and stepped shoulders — that silhouette is what makes it read as a mihrab
/// rather than as a doorway, and it is the single most recognisable thing in
/// the reference. Built from cubics: an ogee rising to a point, with a lobe on
/// each shoulder.
Path mihrabPath(Size size) {
  final w = size.width;
  final h = size.height;

  // The opening occupies the middle 74% and rises to just under the top.
  final left = w * 0.13;
  final right = w * 0.87;
  final cx = w * 0.5;
  final springing = h * 0.86; // where the jambs meet the band's lower edge
  final shoulder = h * 0.46;
  final apex = h * 0.10;

  return Path()
    ..moveTo(left, springing)
    // Left jamb, rising.
    ..lineTo(left, shoulder + h * 0.16)
    // Shoulder lobe, bulging outward.
    ..cubicTo(
      left - w * 0.035, shoulder + h * 0.02,
      left + w * 0.055, shoulder - h * 0.06,
      left + w * 0.075, shoulder - h * 0.10,
    )
    // The ogee sweep up to the point.
    ..cubicTo(
      left + w * 0.10, apex + h * 0.16,
      cx - w * 0.055, apex + h * 0.10,
      cx, apex,
    )
    // Mirrored, back down the right.
    ..cubicTo(
      cx + w * 0.055, apex + h * 0.10,
      right - w * 0.10, apex + h * 0.16,
      right - w * 0.075, shoulder - h * 0.10,
    )
    ..cubicTo(
      right - w * 0.055, shoulder - h * 0.06,
      right + w * 0.035, shoulder + h * 0.02,
      right, shoulder + h * 0.16,
    )
    ..lineTo(right, springing);
}

/// The navy band with the mihrab cut out of it.
class _MihrabBandClipper extends CustomClipper<Path> {
  const _MihrabBandClipper();

  @override
  Path getClip(Size size) {
    final band = Path()..addRect(Offset.zero & size);

    // The opening: the arch profile closed along the band's lower edge.
    final opening = mihrabPath(size)
      ..lineTo(size.width * 0.87, size.height)
      ..lineTo(size.width * 0.13, size.height)
      ..close();

    return Path.combine(PathOperation.difference, band, opening);
  }

  @override
  bool shouldReclip(_MihrabBandClipper oldClipper) => false;
}

/// The gold hairline, drawn progressively around the arch.
///
/// ⚠️ `PathMetric.extractPath`, NOT AN OPACITY FADE. A line that fades in is a
/// line that was always there; a line that DRAWS has a hand behind it, which is
/// the difference between assembly and decoration. It is also the one motion
/// technique in this rebuild that the flat references could not have shown,
/// because a still image cannot.
class _ArchOutlinePainter extends CustomPainter {
  final double progress;
  final SeasonPalette pal;

  const _ArchOutlinePainter({required this.progress, required this.pal});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final full = mihrabPath(size);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = pal.accentSoft;

    // Drawn from both ends toward the apex, so the two jambs rise together and
    // meet at the point — a single sweep from one side reads as a machine
    // tracing, not as an arch being raised.
    for (final metric in full.computeMetrics()) {
      final half = metric.length / 2;
      canvas.drawPath(
          metric.extractPath(half - half * progress, half), paint);
      canvas.drawPath(
          metric.extractPath(half, half + half * progress), paint);
    }
  }

  @override
  bool shouldRepaint(_ArchOutlinePainter old) => old.progress != progress;
}

// ════════════════════════════════════════════════════════════════════════════
// WHAT HANGS INSIDE THE ARCH
// ════════════════════════════════════════════════════════════════════════════

/// A crescent, and a khatam star hanging from it.
///
/// ── ⚠️ FILLED AND OUTLINED, NOT HATCHED ───────────────────────────────────
///
/// This drew the moon as a stroked outline with three concentric ribs inside
/// it, after the reference poster's linework moon. At poster size that reads
/// as filigree; at 390pt it read as four stray arcs — the "lines upon lines"
/// the owner named, and he was right. A crescent is the difference of two
/// circles: exact geometry, no hand in it. Filled in gold with one ink
/// hairline, it is a shape rather than a sketch, and it is still flat — no
/// gradient, no glow, nothing this palette does not already contain.
class _CrescentPainter extends CustomPainter {
  final double progress;
  final SeasonPalette pal;

  const _CrescentPainter({required this.progress, required this.pal});

  @override
  void paint(Canvas canvas, Size size) {
    final p = ((progress - 0.34) / 0.42).clamp(0.0, 1.0);
    if (p <= 0) return;

    final c = Offset(size.width * 0.5, size.height * 0.40);
    final r = size.width * 0.105;

    // The moon waxes into place: the inner circle slides off the outer one, so
    // the crescent opens from a sliver instead of fading up as a finished
    // shape. It is the one thing a moon is known to do.
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final inner = Path()
      ..addOval(Rect.fromCircle(
        center: c.translate(r * (0.10 + 0.36 * p), -r * 0.14),
        radius: r * 0.90,
      ));
    final crescent = Path.combine(PathOperation.difference, outer, inner);

    canvas
      ..drawPath(crescent, Paint()..color = pal.accentSoft.withValues(alpha: p))
      ..drawPath(
        crescent,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round
          ..color = pal.textPrimary.withValues(alpha: p),
      );

    // The star on its thread, hanging in the crescent's mouth.
    final sp = ((progress - 0.58) / 0.30).clamp(0.0, 1.0);
    if (sp <= 0) return;

    final hang = Offset(c.dx + r * 0.52, c.dy - r * 0.72);
    final len = r * 0.95 * sp;
    canvas.drawLine(
      hang,
      hang.translate(0, len),
      Paint()
        ..strokeWidth = 0.9
        ..color = pal.textPrimary.withValues(alpha: 0.45 * sp),
    );
    _star(canvas, hang.translate(0, len + r * 0.20), r * 0.22, sp);
  }

  /// An eight-pointed khatam star — the same eight-fold geometry as the band's
  /// lattice, so the two read as one system.
  void _star(Canvas canvas, Offset c, double r, double a) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final rad = i.isEven ? r : r * 0.44;
      final ang = -math.pi / 2 + i * math.pi / 8;
      final p = Offset(c.dx + rad * math.cos(ang), c.dy + rad * math.sin(ang));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas
      ..drawPath(path, Paint()..color = pal.accentSoft.withValues(alpha: a))
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = pal.textPrimary.withValues(alpha: 0.65 * a),
      );
  }

  @override
  bool shouldRepaint(_CrescentPainter old) => old.progress != progress;
}


// ════════════════════════════════════════════════════════════════════════════
// ORNAMENT, SHARED BY BOTH CARDS
// ════════════════════════════════════════════════════════════════════════════


/// A piece of artwork anchored to a corner or edge, arriving in place.
///
/// ── ⚠️ THE ASSET IS THE DRAWING; THIS IS ONLY THE MOTION ──────────────────
///
/// The first Eid card drew its rosettes and its architecture with `Canvas`
/// paths and the owner named the result exactly: "lines upon lines rather than
/// proper design". He is right, and the fix is not a better painter — it is
/// real artwork. These are his own SVGs, with real fills, real outlines and a
/// considered silhouette.
///
/// What stays ours is the choreography: nothing here is a static sticker. It
/// scales up, turns a few degrees into place, and rises — and under reduced
/// motion it simply arrives, because [SeasonScene] holds the controller at its
/// finished value.
class _SvgOrnament extends StatelessWidget {
  final String asset;
  final Alignment alignment;

  /// Fraction of the screen's width the artwork spans.
  final double widthFactor;

  final double progress;

  /// Where in the assembly this piece starts, 0–1.
  final double delay;

  /// Radians of turn it unwinds as it settles. Small numbers: a rosette that
  /// spins is a loading spinner.
  final double turn;

  /// Fraction of its own height it rises through, for pieces that come up off
  /// the bottom edge rather than opening in place.
  final double rise;

  /// How far the artwork sits PAST its corner, in fractions of its own width.
  ///
  /// ⚠️ A CORNER ORNAMENT IS CROPPED, NOT PLACED. Sat flush in the corner at
  /// its full size, the first pass's rosettes read as two enormous flowers
  /// stuck to the top of the page — they swallowed the lanterns and left the
  /// middle empty. Both references bleed theirs off the edge so the corner
  /// shows a slice of a larger figure, which is what makes it read as a
  /// border rather than as a sticker.
  final Offset bleed;

  /// Multiplies the arrival opacity, for pieces that sit behind the type.
  final double opacity;

  /// Flattens the artwork to one colour.
  ///
  /// The motifs were drawn for the sage Eid palette. On the Ramadan card the
  /// same figure is wanted in the same ink as everything else on that page —
  /// one tone, like a watermark — so it is tinted rather than redrawn.
  final Color? tint;

  const _SvgOrnament({
    required this.asset,
    required this.alignment,
    required this.widthFactor,
    required this.progress,
    required this.delay,
    this.turn = 0,
    this.rise = 0,
    this.bleed = Offset.zero,
    this.opacity = 1,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final p = ((progress - delay) / 0.42).clamp(0.0, 1.0);
    if (p <= 0) return const SizedBox.shrink();

    final w = MediaQuery.sizeOf(context).width * widthFactor;

    return Align(
      alignment: alignment,
      child: Transform.translate(
        offset: Offset(bleed.dx * w, bleed.dy * w + rise * w * (1 - p)),
        child: Transform.rotate(
          angle: turn * (1 - p),
          alignment: alignment,
          child: Transform.scale(
            scale: 0.88 + 0.12 * p,
            alignment: alignment,
            child: Opacity(
              opacity: p * opacity,
              child: SvgPicture.asset(
                asset,
                width: w,
                colorFilter: tint == null
                    ? null
                    : ColorFilter.mode(tint!, BlendMode.srcIn),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One lantern on its thread, dropping into place and then swinging.
///
/// The lamp itself is the owner's artwork; the thread is a hairline this draws,
/// because a lantern with no visible thread is a lamp floating in mid-air —
/// and both references hang theirs.
class _HangingLantern extends StatelessWidget {
  /// Fraction of the width the thread hangs from.
  final double x;

  /// Fraction of the screen's height the thread runs to.
  final double drop;

  final double delay;
  final double phase;
  final double progress;
  final double swing;

  const _HangingLantern({
    required this.x,
    required this.drop,
    required this.delay,
    required this.phase,
    required this.progress,
    required this.swing,
  });

  @override
  Widget build(BuildContext context) {
    final p = ((progress - delay) / 0.36).clamp(0.0, 1.0);
    if (p <= 0) return const SizedBox.shrink();

    final size = MediaQuery.sizeOf(context);
    final threadLength = size.height * drop * p;
    final lampWidth = size.width * 0.085;

    // A pendulum: sine, not a spring. The one thing the eye knows about a
    // hanging lamp is that it eases at the ends and is quickest through the
    // middle.
    final angle = 0.055 * math.sin(2 * math.pi * (swing * 3 + phase)) * p;

    return Align(
      alignment: Alignment.topLeft,
      child: Transform.translate(
        offset: Offset(size.width * x - lampWidth / 2, 0),
        child: Transform.rotate(
          // About the top of the thread, where it is actually fixed.
          alignment: Alignment.topCenter,
          angle: angle,
          child: Opacity(
            opacity: p,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 1,
                  height: threadLength,
                  color: context.textPrimary.withValues(alpha: 0.35),
                ),
                SvgPicture.asset(
                  'assets/eid_svg_assets/hanging_lantern.svg',
                  width: lampWidth,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
