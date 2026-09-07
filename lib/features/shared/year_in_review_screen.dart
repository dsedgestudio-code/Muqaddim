import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/year_in_review.dart';
import '../../providers/year_in_review_provider.dart';
import '../../widgets/shimmer_list.dart';

// ═══════════════════════════════════════════════════════════════════════════
// DIRECTION CONTRACT — locked by the owner, 2026-09-07. Seed key 8f067b9c.
//
// THESIS: One person's year as a star chart nobody else could have. It refuses
//   the swiped stat-card deck this screen used to be, and the dashboard
//   painted navy before that.
// OWN-WORLD: Drenched deep navy field; sky and cyan point-light; hairline
//   graticule; Playfair Display for the year and the figure's name, Inter for
//   atlas annotation. No cards, no chips, no panels — a plate and its notes.
// STORY: This was your year, it has a shape, and the shape is yours.
// FIRST VIEWPORT: The year small at the top, then a full-width circular plate
//   owning the screen — twelve month ticks on the rim, a faint field of stars,
//   and every dated moment of the year placed by its own date, joined in order
//   into one figure. The only action is Close, top right.
// FORM: The Constellation — 5th of my seven, dealt and locked.
// FINISH: unreviewed and undocumented is unfinished; this build ends with the
//   finish review, the verdict, DESIGN.md, and every shipping raster carrying
//   its provenance.
// ═══════════════════════════════════════════════════════════════════════════

/// The year, told back to one person.
///
/// ── ⚠️ PRIVATE. NOT "MOSTLY PRIVATE" ──────────────────────────────────────
/// Owner instruction, 2026-09-06: "the whole ceremony is just for the person
/// themselves… this story isn't shown to anyone else." This screen renders
/// prayer counts, and it is fed by an RPC that cannot be asked for anybody
/// else's year.
///
/// Nothing here is shareable, nothing is written back, and there is no version
/// of this screen that takes a profile id. If a "compare with the circle" idea
/// ever arrives, it needs its own data path and its own argument about
/// privacy — not a parameter added here.
///
/// ── WHY A CHART AND NOT A SLIDESHOW ───────────────────────────────────────
/// It was three slides swiped through, on the argument that a swipe is a story
/// and a scroll is a report. Both were true and both produced the same thing:
/// counts, one at a time. A chart says something a sequence cannot — that the
/// year has a SHAPE, that March sits opposite September, that a quiet spring
/// and a crowded autumn look different from across the room.
///
/// ⚠️ AND IT ANSWERS THE RISK THE DIRECTION CARRIED. A member with four
/// moments would be four dots in a void. So the sky is genuinely full: a
/// seeded field of faint stars sits behind everything, and the reader's own
/// year is the handful that are BRIGHT and JOINED. A sparse year reads as a
/// small clear figure in a big sky, which is the honest and the better
/// picture. The seed is the year itself, so the same person's sky is the same
/// sky every time they open it.
class YearInReviewScreen extends ConsumerStatefulWidget {
  /// The year to tell. Defaults to the one just finished, which is what the
  /// notification links to.
  final int? year;

  const YearInReviewScreen({this.year, super.key});

  @override
  ConsumerState<YearInReviewScreen> createState() => _YearInReviewScreenState();
}

class _YearInReviewScreenState extends ConsumerState<YearInReviewScreen>
    with SingleTickerProviderStateMixin {
  /// ⚠️ ONE CONTROLLER FOR THE WHOLE PLATE, NOT AN EFFECT PER ELEMENT.
  ///
  /// The authored moment is a chart being plotted: the field settles, the
  /// reader's own stars arrive in the order the year happened, and only then
  /// do the joins trace between them. Three phases off one clock, so they can
  /// never drift apart — and so the screen has exactly one thing to remember
  /// rather than a scatter of entrances.
  late final AnimationController _plot = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward();

  int get _year => widget.year ?? DateTime.now().year - 1;

  @override
  void dispose() {
    _plot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myYearInReviewProvider(_year));

    // ⚠️ REDUCE MOTION IS AN INSTANT CUT, NOT A FASTER PLOT. Both platforms
    // require the animation to be removed rather than hurried, and a 2.6s
    // chart drawing itself is exactly the kind of thing the setting exists
    // for. Jumping the controller lands the finished plate on the first frame.
    if (MediaQuery.disableAnimationsOf(context) && !_plot.isCompleted) {
      _plot.value = 1.0;
    }

    // The status and navigation bars belong to this world too. Without this a
    // full-bleed night screen pushed from a light route keeps the previous
    // screen's dark icons, unreadable on the ground underneath them.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: _night,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
      // Drenched. The surface IS the night — it is not a navy background with
      // content on it, and nothing on this screen sits on a lighter plane.
      backgroundColor: _night,
      body: async.when(
        loading: () => const ShimmerList(),
        error: (_, __) => _Message(
          title: 'Not just now',
          body: 'Your year could not be loaded. Try again in a moment.',
          onClose: () => Navigator.of(context).maybePop(),
        ),
        data: (r) {
          if (r == null || r.isEmpty) {
            return _Message(
              title: 'Your $_year',
              // ⚠️ SAYS SOMETHING TRUE RATHER THAN NOTHING. A member who
              // joined in December has an honest, empty year, and a blank
              // ceremony would read as a broken screen.
              body: 'There is not much to look back on yet — this is the year '
                  'it starts.',
              onClose: () => Navigator.of(context).maybePop(),
            );
          }

          return Stack(
            children: [
              SafeArea(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _Plate(r: r, plot: _plot)),
                    const SliverToBoxAdapter(child: _Horizon()),
                    SliverToBoxAdapter(child: _Notes(r: r)),
                  ],
                ),
              ),

              // ⚠️ A FADE ACROSS THE WHOLE TOP, NOT A DISC BEHIND THE BUTTON.
              //
              // The first attempt put a fixed 48dp circle under the Close.
              // That works at 1.0 and fails at the constraint this project
              // actually binds itself to: at 320dp and 1.6 text scale the "6"
              // of "You borrowed 6 books." grew straight out from behind the
              // disc and sat under the X. A scrim sized in dp cannot cover
              // content sized in scaled text — so the scrim spans the width
              // and lets anything scrolling under the top edge fade into the
              // ground instead.
              //
              // ⚠️ AND IT IS INSIDE A `SafeArea` WITH THE SCROLLER, so both
              // measure from the same top. The plate's own top padding clears
              // it, which means nothing sits under the fade AT REST — the
              // first attempt washed "2026" grey before a finger had touched
              // the screen. Only scrolled content passes beneath it, which is
              // the whole and only job.
              SafeArea(
                child: IgnorePointer(
                  child: Container(
                    height: 72,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_night, Color(0x0001021F)],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      // ⚠️ THE CLOSE SITS OVER THE PLATE, NOT IN AN APP BAR. An app bar would
      // put a horizontal rule across the top of the sky and turn the ceremony
      // back into a screen with chrome.
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
        floatingActionButton: IconButton(
          icon: const Icon(Icons.close_rounded, color: _dim),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE PLATE
// ═══════════════════════════════════════════════════════════════════════════

class _Plate extends StatelessWidget {
  final YearInReview r;
  final Animation<double> plot;

  const _Plate({required this.r, required this.plot});

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Top padding clears the 72dp scrim above, so nothing sits under the
      // fade at rest and the year is never dimmed before a finger has moved.
      padding: const EdgeInsets.fromLTRB(spaceScreen, 76, spaceScreen, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${r.year}', style: _yearStyle),
          const SizedBox(height: spaceMicro),
          Text(
            r.joinedThisYear
                ? 'The year you joined Muqaddim.'
                : 'Another year of it.',
            style: _lead,
          ),
          const SizedBox(height: spaceLarge),

          // The plate is square because a year is a circle. Anything else and
          // the month ticks stop being evenly spaced, which is the one thing
          // the graticule has to be.
          AspectRatio(
            aspectRatio: 1,
            child: AnimatedBuilder(
              animation: plot,
              builder: (_, __) => CustomPaint(
                painter: _SkyPainter(
                  r: r,
                  t: plot.value,
                  // ⚠️ THE RIM WAS THE ONE TEXT ON THIS SCREEN THAT IGNORED
                  // TEXT SCALE. `TextPainter` never consults MediaQuery, so
                  // the labels stayed 9px while every other word grew to 1.6x
                  // — the place somebody with poor sight most needed help was
                  // the one place that refused it.
                  textScale: MediaQuery.textScalerOf(context),
                ),
                // ⚠️ THE PLATE IS DECORATION TO A SCREEN READER, AND THAT IS
                // CORRECT. Every fact it draws is also set as dated text in
                // the notes below — the chart is a second telling, never the
                // only one, so nothing is carried by position or colour alone.
                child: const SizedBox.expand(),
              ),
            ),
          ),
          const SizedBox(height: spaceStandard),

          // ⚠️ A CONSTELLATION IS NAMED OR IT IS A SCATTER WITH LINES ON IT.
          // The thesis promises "a figure nobody else has", and a figure with
          // no name is not one — this was the signature element the direction
          // named and the first build shipped without.
          Text(figureName(r), style: _figureNameStyle),
        ],
      ),
    );
  }
}

/// What this person's year drew.
///
/// ⚠️ DERIVED, NEVER RANDOM AND NEVER INVENTED. The noun comes from what the
/// year was mostly made of and the month from when it was busiest, so the same
/// person opening it twice gets the same name, two people rarely get the same
/// one, and every part of it is a fact already on the screen underneath.
///
/// A year with nothing in it gets no name rather than a flattering one.
String figureName(YearInReview r) {
  if (r.moments.isEmpty) return 'An unwritten year';

  // ⚠️ ONE STAR IS NOT A FIGURE, AND THE SCREEN MUST NOT SAY IT IS. Below two
  // moments the painter draws no joins at all — there is nothing to join — so
  // a name in the form "The Lantern of March" would be the copy claiming a
  // shape the plate is visibly not showing. The direction card named this
  // exact risk; this is the sparse year getting its own telling rather than a
  // thinner version of the full one.
  if (r.moments.length < 2) return 'A single light';

  final counts = <String, int>{};
  for (final m in r.moments) {
    counts[m.kind] = (counts[m.kind] ?? 0) + 1;
  }
  final dominant = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;

  final noun = switch (dominant) {
    'medal' => 'The Crown',
    'book' => 'The Reader',
    'achievement' => 'The Ladder',
    'first' => 'The Threshold',
    _ => 'The Lantern',
  };

  const months = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  final month = r.busiestMonth ?? r.moments.last.on.month;
  return '$noun of ${months[month]}';
}

/// Where a moment sits on the plate, and how brightly it burns.
class _Placed {
  final Offset unit; // -1..1 on both axes, before the radius is applied
  final double magnitude; // drawn radius in logical pixels
  final Color colour;
  final int order; // chronological, for the trace

  const _Placed(this.unit, this.magnitude, this.colour, this.order);
}

class _SkyPainter extends CustomPainter {
  final YearInReview r;

  /// 0 → an empty field, 1 → the finished plate.
  final double t;

  /// The reader's own text scale, because a `TextPainter` will not go and get
  /// it. See the call site.
  final TextScaler textScale;

  _SkyPainter({required this.r, required this.t, required this.textScale});

  /// The rim is the year. Noon at the top, January clockwise — the direction a
  /// clock and a calendar both already run, so nobody has to be told.
  static double _angleFor(DateTime d) {
    final doy = d.difference(DateTime(d.year, 1, 1)).inDays;
    return -math.pi / 2 + (doy / 365.0) * 2 * math.pi;
  }

  /// ⚠️ RADIUS CARRIES KIND, SO THE FIGURE HAS DEPTH RATHER THAN SITTING ON
  /// ONE RING. Medals ride furthest out where the eye lands first; joining and
  /// a first gathering sit close in, near the year's centre, which is where
  /// they belong in the story too.
  /// ⚠️ THE OUTER RING CAME IN FROM 0.88. Raising the rim labels to a readable
  /// alpha traded invisibility for collision: "No" landed inside a gold star's
  /// glow and "Se" touched a white one's halo — on the plate's two brightest
  /// points, which is exactly where the eye goes first. Pulling the outermost
  /// ring in is the fix that costs the figure nothing; dimming the labels
  /// again would just restore the earlier defect.
  static double _ringFor(String kind) => switch (kind) {
        'medal' => 0.78,
        'book' => 0.64,
        'achievement' => 0.52,
        'first' => 0.40,
        _ => 0.30,
      };

  static double _magnitudeFor(String kind) => switch (kind) {
        'medal' => 5.4,
        'joined' => 4.2,
        'first' => 3.4,
        'book' => 3.0,
        _ => 3.2,
      };



  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 10;

    _paintField(canvas, size);
    _paintGraticule(canvas, centre, radius);

    final placed = _place();
    _paintJoins(canvas, centre, radius, placed);
    _paintStars(canvas, centre, radius, placed);
  }

  /// The sky behind the year. Seeded on the year itself, so it is the same sky
  /// every time this person opens it — a chart, not a screensaver.
  void _paintField(Canvas canvas, Size size) {
    final fade = Curves.easeOut.transform(_phase(0.0, 0.35));
    final centre = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // ⚠️ THE PLATE HAS TO READ AS A PLATE. Without a falloff the disc and the
    // page sit at exactly the same value and the rim is the only thing saying
    // an object is there at all — the chart floats rather than being mounted.
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _sky.withValues(alpha: 0.05 * fade),
            _sky.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: centre, radius: radius)),
    );

    final rnd = math.Random(r.year * 7919);
    final p = Paint();
    for (var i = 0; i < 150; i++) {
      final dx = rnd.nextDouble() * size.width;
      final dy = rnd.nextDouble() * size.height;
      final m = rnd.nextDouble();
      // ⚠️ FLOOR RAISED FROM 0.05. The whole answer to "a sparse year is three
      // stars in a void" rests on this field being VISIBLE, and 5% of #90E0EF
      // is a bet on a good screen — on the cheap Android in daylight that
      // PRODUCT.md names as the constraint, the mitigation simply was not
      // there. Nothing rests on a value that faint any more.
      p.color = _sky.withValues(alpha: (0.10 + m * 0.16) * fade);
      canvas.drawCircle(Offset(dx, dy), 0.5 + m * 1.1, p);
    }
  }

  /// Twelve ticks and their initials. This is what makes the plate readable as
  /// a YEAR rather than as a pretty scatter: it lets somebody find March.
  void _paintGraticule(Canvas canvas, Offset c, double radius) {
    final fade = Curves.easeOut.transform(_phase(0.05, 0.4));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _sky.withValues(alpha: 0.14 * fade);
    canvas.drawCircle(c, radius, ring);

    // ⚠️ TWO LETTERS, NOT ONE. Single initials gave three J's, two M's and two
    // A's — a rim that resembled an index without being one, because the whole
    // claim is that somebody can find March on it.
    const initials = [
      'Ja', 'Fe', 'Mr', 'Ap', 'My', 'Jn', 'Jl', 'Au', 'Se', 'Oc', 'No', 'De',
    ];
    final tick = Paint()
      ..strokeWidth = 1
      ..color = _sky.withValues(alpha: 0.35 * fade);

    for (var m = 0; m < 12; m++) {
      final a = -math.pi / 2 + (m / 12) * 2 * math.pi;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + dir * (radius - 6), c + dir * radius, tick);

      final tp = TextPainter(
        text: TextSpan(
          text: initials[m],
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10,
            height: 1,
            letterSpacing: 0.4,
            // Was 0.4 — roughly 2.8:1 on this ground, which is ornament
            // pretending to be a label. This clears the 4.5:1 body floor.
            color: _sky.withValues(alpha: 0.82 * fade),
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScale,
      )..layout();
      tp.paint(canvas, c + dir * (radius - 17) - Offset(tp.width / 2, tp.height / 2));
    }
  }

  List<_Placed> _place() {
    final out = <_Placed>[];
    var i = 0;
    for (final m in r.moments) {
      final a = _angleFor(m.on);
      // A deterministic nudge off the exact ring, so two books in one month do
      // not sit on top of each other and the figure looks drawn rather than
      // generated. Seeded on the date, so it never moves between openings.
      final jitter = math.Random(m.on.millisecondsSinceEpoch % 100000);
      final ring = _ringFor(m.kind) + (jitter.nextDouble() - 0.5) * 0.07;
      out.add(_Placed(
        Offset(math.cos(a) * ring, math.sin(a) * ring),
        _magnitudeFor(m.kind),
        colourForMoment(m),
        i++,
      ));
    }
    return out;
  }

  /// The joins trace in the order the year happened, one segment at a time.
  void _paintJoins(Canvas canvas, Offset c, double radius, List<_Placed> ps) {
    if (ps.length < 2) return;
    final progress = Curves.easeOutCubic.transform(_phase(0.55, 1.0));
    if (progress <= 0) return;

    final segments = ps.length - 1;
    final travelled = progress * segments;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = _sky.withValues(alpha: 0.45);

    for (var s = 0; s < segments; s++) {
      final done = (travelled - s).clamp(0.0, 1.0);
      if (done <= 0) break;
      final from = c + ps[s].unit * radius;
      final to = c + ps[s + 1].unit * radius;
      canvas.drawLine(from, Offset.lerp(from, to, done)!, line);
    }
  }

  void _paintStars(Canvas canvas, Offset c, double radius, List<_Placed> ps) {
    for (final p in ps) {
      // Each star has its own slot in the arrival, so they land in the order
      // the year happened rather than all at once.
      final slot = ps.length == 1 ? 0.0 : p.order / ps.length;
      final born = Curves.easeOutBack
          .transform(_phase(0.15 + slot * 0.45, 0.35 + slot * 0.45));
      if (born <= 0) continue;

      final at = c + p.unit * radius;
      final m = p.magnitude * born;

      // Glow first, then the core. A point light has both; a flat dot is a
      // bullet, and this plate has no bullets on it.
      canvas.drawCircle(
        at,
        m * 3.2,
        Paint()
          ..color = p.colour.withValues(alpha: 0.14 * born)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(at, m, Paint()..color = p.colour.withValues(alpha: born));
    }
  }

  /// Map global progress onto one phase's own 0..1.
  double _phase(double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  @override
  bool shouldRepaint(_SkyPainter old) => old.t != t || old.r != r;
}

/// The line the notes sit under. Not a Divider — a horizon.
class _Horizon extends StatelessWidget {
  const _Horizon();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceScreen, spaceLarge, spaceScreen, 0),
      child: Container(
        height: 1,
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [_line, _lineFade]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE NOTES — what the plate draws, said in words
// ═══════════════════════════════════════════════════════════════════════════

class _Notes extends StatelessWidget {
  final YearInReview r;

  const _Notes({required this.r});

  static const _months = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static const _short = [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// ⚠️ SENTENCES, NOT A STAT GRID. Six figures in six equal boxes is the
  /// hero-metric template this app's quality bar refuses by name, and it is
  /// what this screen shipped before. The figure carries the emphasis by
  /// weight and scale; the words around it carry the meaning, so no label is
  /// needed under anything.
  @override
  Widget build(BuildContext context) {
    // ⚠️ EVERY TAIL AGREES WITH ITS NUMBER. The sparse-year preview caught
    // "You were there 1 times." — a sentence the app only ever says to the
    // member who did the least, which is the worst possible person to say it
    // to. `books` was the only line that had been given this care.
    final lines = <({String lead, String figure, String tail})>[
      if (r.gatherings > 0)
        (
          lead: 'You were there ',
          figure: '${r.gatherings}',
          tail: r.gatherings == 1 ? ' time.' : ' times.'
        ),
      // ⚠️ FAJR NAMED SEPARATELY. It is the one nobody logs by accident, so it
      // says something about the person that a total does not.
      if (r.fajr > 0)
        (
          lead: 'You logged ',
          figure: '${r.fajr}',
          tail: r.fajr == 1 ? ' Fajr prayer.' : ' Fajr prayers.'
        ),
      if (r.prayerDays > 0 && r.fajr == 0)
        (
          lead: 'You prayed on ',
          figure: '${r.prayerDays}',
          tail: r.prayerDays == 1 ? ' day.' : ' days.'
        ),
      if (r.books > 0)
        (
          lead: 'You borrowed ',
          figure: '${r.books}',
          tail: r.books == 1 ? ' book.' : ' books.'
        ),
      // ⚠️ "TO DATE", BECAUSE `bestStreak` IS ALL-TIME. The model says so in
      // its own doc comment, and the first draft said "Your longest run
      // reached 31" on a screen titled 2026 — a sentence that is not a fact
      // about that year. PRODUCT.md: say what is true on the screen, not only
      // in a comment.
      if (r.bestStreak > 0)
        (
          lead: 'Your longest run to date is ',
          figure: '${r.bestStreak}',
          tail: '.'
        ),
    ];

    final medals = [
      for (final e in r.medals.entries) (medal: e.key, count: e.value),
    ]..sort((a, b) => a.medal.compareTo(b.medal));

    // ⚠️ UNCAPPED, AND THE CAP WAS A REAL DEFECT. It used to `take(9)` while
    // the painter drew every moment — so a member with more than nine had
    // stars on the plate whose meaning existed nowhere in text, carried by
    // position and colour alone. That is exactly what this screen's own
    // accessibility argument says is never the case. The plate is decorative
    // BECAUSE the notes are complete; capping them broke the trade.
    final shown = r.moments;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceLarge, spaceScreen, spaceSection),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in lines) ...[
            _Statement(lead: l.lead, figure: l.figure, tail: l.tail),
            const SizedBox(height: spaceStandard),
          ],
          if (r.busiestMonth != null) ...[
            const SizedBox(height: spaceSmall),
            Text('${_months[r.busiestMonth!]} was your busiest month.',
                style: _lead.copyWith(color: _sky)),
          ],
          if (medals.isNotEmpty) ...[
            const SizedBox(height: spaceXL),
            _MedalLine(medals: medals),
          ],
          const SizedBox(height: spaceXL),

          // ⚠️ THE PLATE'S OWN KEY, AND THE DOT IS WHAT MAKES IT ONE. Without
          // it these are a dated list that happens to sit under a picture; the
          // dot is drawn in the same colour that moment burns above, so a
          // reader can look up from "30 Aug — Silver" and find the star. It is
          // also the accessible telling of everything the chart carries by
          // position, which is why the plate itself is decorative.
          for (final m in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: spaceMedium),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: CustomPaint(
                      size: const Size(7, 7),
                      painter: _Dot(colour: colourForMoment(m)),
                    ),
                  ),
                  const SizedBox(width: spaceMedium),
                  // ⚠️ A MINIMUM, NOT A FIXED WIDTH. 52dp holds "30 Aug" at
                  // 12sp and clips it at 19sp, which is where the project's
                  // 1.6 scale constraint puts it. The column still aligns at
                  // the default scale and simply grows past it.
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 52),
                    child: Text('${m.on.day} ${_short[m.on.month]}',
                        style: _annotation),
                  ),
                  const SizedBox(width: spaceMedium),
                  Expanded(child: Text(m.label, style: _note)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One fact, said as a sentence with its number inside it.
class _Statement extends StatelessWidget {
  final String lead;
  final String figure;
  final String tail;

  const _Statement({
    required this.lead,
    required this.figure,
    required this.tail,
  });

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: lead, style: _sentence),
          // The figure is the only thing that changes weight and scale. That
          // IS the hierarchy — no colour change, no separate label row.
          TextSpan(text: figure, style: _figure),
          TextSpan(text: tail, style: _sentence),
        ],
      ),
    );
  }
}

/// Medals in the plate's own grammar — stars of falling magnitude, drawn, not
/// a stock badge row and not an emoji.
class _MedalLine extends StatelessWidget {
  final List<({int medal, int count})> medals;

  const _MedalLine({required this.medals});

  static const _names = {1: 'gold', 2: 'silver', 3: 'bronze'};

  @override
  Widget build(BuildContext context) {
    // ⚠️ THE GLYPH SCALES WITH ITS LABEL. A `CustomPaint` takes a size in dp
    // and ignores text scale entirely, so at 1.6 the stars stayed put while
    // the words beside them grew — inverting the proportion they hold at 1.0
    // and making the medal look like a bullet next to its own name.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    // ⚠️ WRAP, NOT ROW. Three tiers is roughly 400dp of content, and the
    // binding constraint on this project is 320dp at 1.6 text scale — an
    // unwrapped Row overflows there, which is a yellow-and-black stripe across
    // the one screen that is supposed to be a ceremony.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: spaceMedium,
      children: [
        for (final m in medals) ...[
          CustomPaint(
            size: Size((28 - (m.medal - 1) * 4) * scale,
                (28 - (m.medal - 1) * 4) * scale),
            painter: _StarGlyph(
              colour: switch (m.medal) { 1 => _star, 2 => _silver, _ => _bronze },
            ),
          ),
          const SizedBox(width: spaceSmall),
          Text(
            m.count == 1 ? _names[m.medal]! : '${m.count} ${_names[m.medal]!}',
            style: _annotation.copyWith(fontSize: 13),
          ),
          const SizedBox(width: spaceLarge),
        ],
      ],
    );
  }
}

class _StarGlyph extends CustomPainter {
  final Color colour;

  const _StarGlyph({required this.colour});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final outer = size.width / 2;
    final inner = outer * 0.4;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? outer : inner;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(
        path,
        Paint()
          ..color = colour.withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawPath(path, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_StarGlyph old) => old.colour != colour;
}

/// Loading failed, or there is genuinely nothing to tell.
class _Message extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback onClose;

  const _Message({
    required this.title,
    required this.body,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(spaceLarge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: _lead, textAlign: TextAlign.center),
              const SizedBox(height: spaceMedium),
              Text(body, style: _note, textAlign: TextAlign.center),
              const SizedBox(height: spaceLarge),
              TextButton(
                onPressed: onClose,
                child: const Text('Close', style: TextStyle(color: _cyan)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE WORLD
//
// ⚠️ DEEPER THAN `colorNavy`, DELIBERATELY. The app's navy is a header colour
// with white content on it. A sky has to be dark enough that a 1px hairline at
// 14% and a star at 5% both read, and #03045E is not — everything faint
// disappeared into it. This is the same hue taken down, so the screen still
// belongs to the app while being the only place in it that is genuinely night.
// ═══════════════════════════════════════════════════════════════════════════

/// ⚠️ ONE RULE FOR WHAT COLOUR A MOMENT BURNS, SHARED BY THE PLATE AND THE KEY.
///
/// The first draft coloured every medal warm from `kind` alone, so a silver
/// second place lit up gold on the chart while the note beneath it said
/// "Silver". Two places deciding the same thing is how they end up disagreeing;
/// the tier is read here, once.
Color colourForMoment(YearMoment m) => switch (m.kind) {
      'medal' => switch (m.medal) {
          1 => _star,
          2 => _silver,
          _ => _bronze,
        },
      'book' => _cyan,
      _ => _sky,
    };

const Color _night = Color(0xFF01021F);
const Color _sky = colorAccentLight; // #90E0EF — the reader's own stars
const Color _cyan = colorAccent; // #00B4D8 — books, and the close action
const Color _star = Color(0xFFFFF3C4); // gold — the only warm light in the sky
const Color _silver = Color(0xFFD9E4F0);
const Color _bronze = Color(0xFFE0A878);
const Color _dim = Color(0xFF8FA3C4);
const Color _line = Color(0x6690E0EF);
const Color _lineFade = Color(0x0090E0EF);

/// ⚠️ PLAYFAIR, AND IT IS ALREADY THIS APP'S CEREMONIAL VOICE. It is bundled
/// for the leaderboard podium — the one other screen that crowns somebody — so
/// using it here is consistency with a shipped commitment rather than reaching
/// for a display serif. It is also, straightforwardly, the lettering of a star
/// atlas: high-contrast Didone is what those plates were engraved in.
const TextStyle _yearStyle = TextStyle(
  fontFamily: 'PlayfairDisplay',
  fontWeight: FontWeight.w700,
  fontSize: 38,
  height: 1.0,
  letterSpacing: -0.8,
  color: colorWhite,
);

/// The figure's name, under its plate. Larger than the year, because on a star
/// chart the figure is the subject and the year is when it was observed.
const TextStyle _figureNameStyle = TextStyle(
  fontFamily: 'PlayfairDisplay',
  fontWeight: FontWeight.w700,
  fontSize: 30,
  height: 1.15,
  letterSpacing: -0.4,
  color: colorWhite,
);

const TextStyle _lead = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 16,
  height: 1.45,
  color: _dim,
);

const TextStyle _sentence = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 19,
  height: 1.5,
  color: colorWhite,
);

/// Inter for figures — it is the app's data face, and its tabular cut keeps a
/// column of numbers from shifting on the eye.
const TextStyle _figure = TextStyle(
  fontFamily: 'Inter',
  fontWeight: FontWeight.w600,
  fontSize: 30,
  height: 1.5,
  color: _sky,
);

const TextStyle _annotation = TextStyle(
  fontFamily: 'Inter',
  fontSize: 12,
  height: 1.5,
  letterSpacing: 0.4,
  color: _dim,
);

const TextStyle _note = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 15,
  height: 1.5,
  color: Color(0xFFDCE6F5),
);

/// A star from the plate, at note size — the key's own glyph.
class _Dot extends CustomPainter {
  final Color colour;

  const _Dot({required this.colour});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
        c,
        size.width * 1.6,
        Paint()
          ..color = colour.withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawCircle(c, size.width / 2, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_Dot old) => old.colour != colour;
}
