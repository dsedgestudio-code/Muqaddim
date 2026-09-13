import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/year_in_review.dart';
import '../../providers/year_in_review_provider.dart';
import '../../widgets/shimmer_list.dart';

// ═══════════════════════════════════════════════════════════════════════════
// DIRECTION CONTRACT — rebuilt from the ground up, 2026-09-07.
//
// ⚠️ THIS REPLACES A REJECTED DIRECTION, IT DOES NOT ITERATE ON ONE.
// TASTE/Visual-Language §34–35: name the dimension that failed, and match the
// correction to the failure. What failed was VISUAL DIRECTION, wholesale — the
// previous build invented a ground colour the product does not own, ignored the
// supplied reference set, and was a mutation of the screen it was meant to
// replace. §32.8 names that exact behaviour: design iteration without diagnosis.
//
// THESIS: A year read as a numbered sequence on an arc — five chapters, one at
//   a time, the rest ghosted along the curve where they fall.
// OWN-WORLD: The product's OWN light palette and nothing else. Ground
//   #F7FAFD, ink #03045E, hairline #E2EAF4, one live accent #0077B6. Oversized
//   Poppins numerals, uppercase Inter labels at small size, enormous negative
//   space, a single hairline arc. No cards, no fills, no shadows, no gradients.
// STORY: Your year had chapters. Here they are, in order, with you inside one.
// FIRST VIEWPORT: A near-white page. A thin arc sweeping down the left from a
//   circle centred off-canvas. The active chapter's numeral set very large in
//   navy beside its stop, its label and one line of copy to the right. The
//   other chapters sit on the arc as pale ghosts, rotated to its tangent.
// FORM: Supplied reference (WOVE) for STRUCTURE, TYPOGRAPHY, COMPOSITION and
//   RHYTHM ONLY. TASTE/Color's standing rule: references do not supply colour,
//   and "choosing a considered neutral" is explicitly wrong here because it
//   invents a colour the product does not have. The reference's warm greys are
//   therefore absent; every value below is read out of `theme.dart`.
// ═══════════════════════════════════════════════════════════════════════════

/// The year, told back to one person.
///
/// ── ⚠️ PRIVATE. NOT "MOSTLY PRIVATE" ──────────────────────────────────────
/// Owner instruction, 2026-09-06: "the whole ceremony is just for the person
/// themselves… this story isn't shown to anyone else." It renders prayer
/// counts, and is fed by an RPC that cannot be asked for anybody else's year.
/// Nothing here is shareable and nothing writes back.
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
  /// Where along the sequence the reader is, as a continuous value rather than
  /// an index — 1.5 means half-way between the second and third chapter.
  ///
  /// ⚠️ CONTINUOUS ON PURPOSE. Every numeral is positioned from its distance to
  /// this value, so the whole set slides along the arc together and the active
  /// one grows into place. An int index would mean each chapter cutting to the
  /// next, which is a slideshow — the thing this screen stopped being.
  late final AnimationController _slide = AnimationController(
    vsync: this,
    lowerBound: 0,
    upperBound: 1,
    duration: const Duration(milliseconds: 460),
  );

  int _index = 0;
  int _from = 0;

  int get _year => widget.year ?? DateTime.now().year - 1;

  double get _t => _from + (_index - _from) * Curves.easeOutCubic.transform(_slide.value);

  void _goTo(int i, int max) {
    final next = i.clamp(0, max);
    if (next == _index) return;
    setState(() {
      _from = _t.round() == _index ? _index : _t.round();
      _index = next;
    });
    _slide.forward(from: 0);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myYearInReviewProvider(_year));

    return Scaffold(
      // The product's own canvas. Not a chosen neutral, not a warm off-white —
      // `colorSurface`, the value every other light screen in this app stands on.
      backgroundColor: context.pageSurface,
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
              body: 'There is not much to look back on yet — this is the year '
                  'it starts.',
              onClose: () => Navigator.of(context).maybePop(),
            );
          }

          final chapters = _chaptersOf(r);
          final last = chapters.length - 1;

          return SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Vertical, because the sequence runs down the arc. A horizontal
              // swipe here would fight the direction the eye is already moving.
              onVerticalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v < -120) _goTo(_index + 1, last);
                if (v > 120) _goTo(_index - 1, last);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopBar(
                    year: r.year,
                    onClose: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    // The arc is a circle wider than the page; without this it
                    // reaches up and strikes through the year in the masthead.
                    child: ClipRect(
                      child: AnimatedBuilder(
                      animation: _slide,
                      builder: (_, __) => _Sequence(
                        chapters: chapters,
                        t: _t,
                        onTapStop: (i) => _goTo(i, last),
                        ),
                      ),
                    ),
                  ),
                  // ⚠️ `_t.round()`, NOT `_index`. `_index` is the DESTINATION
                  // and updates the instant a swipe starts, so mid-slide the
                  // counter read "03 / 05" under a numeral still showing 02 —
                  // caught on a device, invisible to every golden because a
                  // golden never photographs a slide in progress. Rounding the
                  // continuous position flips the counter when the active
                  // numeral actually changes, which is also when `_Words`
                  // swaps.
                  //
                  // ⚠️ AND IT HAS TO BE DRIVEN BY `_slide`. The footer sat
                  // outside the AnimatedBuilder, where `_t` is only re-read on
                  // setState — which happens once, at the START of a swipe.
                  // Reading the continuous position from there would have
                  // frozen the counter instead of fixing it.
                  AnimatedBuilder(
                    animation: _slide,
                    builder: (_, __) => _Footer(
                      count: chapters.length,
                      index: _t.round().clamp(0, chapters.length - 1),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE CHAPTERS — the year, cut into a numbered sequence
// ═══════════════════════════════════════════════════════════════════════════

/// One stop on the arc.
class _Chapter {
  final String label;
  final String body;

  const _Chapter(this.label, this.body);
}

const _months = [
  '', 'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// ⚠️ ONLY WHAT HAPPENED. A chapter with no figure behind it is not written,
/// so a quiet year is a short sequence rather than a long one full of noughts.
/// PRODUCT.md: nothing counts what was missed.
List<_Chapter> _chaptersOf(YearInReview r) {
  final out = <_Chapter>[];

  out.add(_Chapter(
    r.joinedThisYear ? 'Arrival' : 'Continuing',
    r.joinedThisYear
        ? 'You joined Muqaddim in ${_months[r.joinedOn.month]}.'
        : 'Another year of it, start to finish.',
  ));

  if (r.gatherings > 0) {
    out.add(_Chapter(
      'Present',
      'You were there ${r.gatherings} '
          '${r.gatherings == 1 ? 'time' : 'times'}'
          '${r.busiestMonth != null ? ', most often in ${_months[r.busiestMonth!]}' : ''}.',
    ));
  }

  if (r.prayerDays > 0) {
    out.add(_Chapter(
      'Prayer',
      r.fajr > 0
          ? 'You prayed on ${r.prayerDays} days, and logged ${r.fajr} Fajr.'
          : 'You prayed on ${r.prayerDays} days.',
    ));
  }

  if (r.books > 0) {
    out.add(_Chapter(
      'Reading',
      'You borrowed ${r.books} ${r.books == 1 ? 'book' : 'books'} '
          'from the library.',
    ));
  }

  final medals = r.medals.entries.fold<int>(0, (a, e) => a + e.value);
  if (medals > 0 || r.achievements > 0 || r.bestStreak > 0) {
    final parts = <String>[
      if (r.medals[1] != null) '${r.medals[1]} gold',
      if (r.medals[2] != null) '${r.medals[2]} silver',
      if (r.medals[3] != null) '${r.medals[3]} bronze',
    ];
    out.add(_Chapter(
      'Honours',
      parts.isNotEmpty
          ? '${parts.join(', ')}. Your longest run to date is ${r.bestStreak}.'
          : 'Your longest run to date is ${r.bestStreak}.',
    ));
  }

  return out;
}

// ═══════════════════════════════════════════════════════════════════════════
// THE SEQUENCE — the arc, its stops, and the one you are on
// ═══════════════════════════════════════════════════════════════════════════

/// Everything the composition needs, measured once from the real box.
///
/// ⚠️ NOTHING HERE IS A CONSTANT, AND THAT IS THE WHOLE POINT. The first build
/// hard-coded the numeral at 96px and both column positions in raw pixels. At
/// 320dp and 1.6 text scale — this project's binding constraint — the numerals
/// piled into a heap on the arc, "Arrival" broke to "Arr / iva / l", and the
/// body set one word per line. A composition that does not measure is a
/// composition that only works at the width it was drawn at.
class _Metrics {
  final double w;
  final double h;
  final Offset centre;
  final double radius;

  /// Vertical distance between neighbouring stops.
  final double stopGap;

  /// The active numeral's point size. Ghosts derive from it.
  final double numeral;

  /// Where the words start, and how much room they get.
  final double wordsLeft;
  final double wordsWidth;

  /// True when there is no honest room for words beside the numeral, so they
  /// go beneath it instead.
  final bool stacked;

  const _Metrics({
    required this.w,
    required this.h,
    required this.centre,
    required this.radius,
    required this.stopGap,
    required this.numeral,
    required this.wordsLeft,
    required this.wordsWidth,
    required this.stacked,
  });

  Offset at(double slot) {
    final a = slot * _Sequence._step;
    return centre + Offset(math.cos(a), math.sin(a)) * radius;
  }

  factory _Metrics.of(BoxConstraints box, double scale) {
    final w = box.maxWidth;
    final h = box.maxHeight;
    final centre = Offset(_Sequence._cx * w, h / 2);
    final radius = _Sequence._r * w;
    final stopGap = radius * _Sequence._step;

    // ⚠️ THE NUMERAL IS SIZED FROM THE GAP BETWEEN STOPS, not from a constant.
    // Tie it to the spacing and two numerals can never collide however narrow
    // the page gets — which is exactly what went wrong before.
    final numeral = math.min(w * 0.17, stopGap * 0.78);

    // Where the active numeral sits, and roughly how wide two digits run.
    final gutter = centre.dx + radius + 26;
    final digits = numeral * 1.26;
    final left = gutter + digits + 18;
    final room = w - spaceScreen - left;

    // Words need real measure. Below roughly ten characters of their own label
    // they stop being a column and start being a stack of syllables.
    //
    // ⚠️ TUNED SO A NORMAL PHONE KEEPS THE REFERENCE'S SIDE-BY-SIDE
    // ARRANGEMENT. The first pass was strict enough that a 390dp phone stacked
    // too, which reads well but is not the composition that was approved —
    // stacking is the fallback for when the room genuinely is not there, not
    // the default.
    final stacked = room < 118 * scale;

    return _Metrics(
      w: w,
      h: h,
      centre: centre,
      radius: radius,
      stopGap: stopGap,
      // Stacked, the numeral no longer competes for width, but it does compete
      // for height with the words underneath it.
      numeral: stacked ? math.min(numeral, stopGap * 0.62) : numeral,
      wordsLeft: stacked ? gutter : left,
      wordsWidth: stacked ? w - spaceScreen - gutter : room,
      stacked: stacked,
    );
  }
}

class _Sequence extends StatelessWidget {
  final List<_Chapter> chapters;
  final double t;
  final ValueChanged<int> onTapStop;

  const _Sequence({
    required this.chapters,
    required this.t,
    required this.onTapStop,
  });

  /// The arc's circle is centred well off the left edge, so only its right
  /// shoulder crosses the page — a long, slow curve rather than a visible ring.
  static const _cx = -1.35; // × width
  static const _r = 1.62; // × width

  /// How far apart the stops sit, in radians along that circle. Widened from
  /// 0.115: at the old spacing the numerals overlapped each other before the
  /// page was anywhere near its narrowest.
  static const _step = 0.160;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return LayoutBuilder(
      builder: (context, box) {
        final m = _Metrics.of(box, scale);

        // ⚠️ CLIPPED TO ITS OWN BOX. A CustomPaint does not clip, so the
        // arc — a circle wider than the page — drew straight over the year in
        // the masthead and the ghosts spilled into the footer rule. Cutting
        // the sequence at its own edges is also what the reference does: its
        // numerals run off the top and bottom rather than stopping politely.
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _ArcPainter(
                  centre: m.centre,
                  radius: m.radius,
                  stops: [
                    for (var i = 0; i < chapters.length; i++) m.at(i - t),
                  ],
                  activeIndex: t,
                  pal: context.palette,
                ),
              ),
            ),

            // Every chapter's numeral, placed by its distance from the reader.
            for (var i = 0; i < chapters.length; i++)
              _Numeral(
                index: i,
                offset: i - t,
                at: m.at(i - t),
                size: m.numeral,
                // ⚠️ STACKED, THE SLOT DIRECTLY BELOW THE ACTIVE ONE IS WHERE
                // THE WORDS GO. Drawn there it sits under the body text as a
                // smudge. The other ghosts are clear of it and stay, so the
                // arc keeps its texture; only the one that actually collides
                // is dropped, and the dot on the arc still marks the stop.
                hidden: m.stacked && (i - t) > 0.4 && (i - t) < 1.6,
                onTap: () => onTapStop(i),
              ),

            // The active chapter's words — beside the numeral when there is
            // room for a column, beneath it when there is not.
            _Words(chapters: chapters, t: t, m: m),
          ],
        );
      },
    );
  }
}

/// The hairline the sequence hangs on, and a dot at every stop.
class _ArcPainter extends CustomPainter {
  final Offset centre;
  final double radius;
  final List<Offset> stops;
  final double activeIndex;

  /// ⚠️ HANDED IN, NOT LOOKED UP. A CustomPainter has no BuildContext, so the
  /// season cannot be read inside one.
  final SeasonPalette pal;

  const _ArcPainter({
    required this.centre,
    required this.radius,
    required this.stops,
    required this.activeIndex,
    required this.pal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // ⚠️ ONE HAIRLINE, AT THE PRODUCT'S OWN BORDER VALUE. `colorBorder` is what
    // every rule in this app is drawn in; a bespoke grey here would be the
    // invented-neutral mistake in miniature.
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = pal.hairline,
    );

    for (var i = 0; i < stops.length; i++) {
      final d = (i - activeIndex).abs();
      final live = d < 0.5;
      canvas.drawCircle(
        stops[i],
        live ? 4.5 : 3,
        Paint()
          ..color = live
              ? pal.accent
              // Pale, but never invisible: these are the sequence's own
              // punctuation and a reader counts them.
              : pal.textSecondary.withValues(alpha: 0.28),
      );
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.activeIndex != activeIndex ||
      old.centre != centre ||
      old.pal.accent != pal.accent;
}

/// One oversized numeral, sitting on the arc and leaning with it.
/// One oversized numeral, sitting on the arc and leaning with it.
class _Numeral extends StatelessWidget {
  final int index;

  /// Distance from the reader, in stops. 0 is the active one.
  final double offset;
  final Offset at;

  /// The active numeral's point size, measured from the page — see [_Metrics].
  final double size;

  /// Suppressed because the words are standing where it would be drawn.
  final bool hidden;
  final VoidCallback onTap;

  const _Numeral({
    required this.index,
    required this.offset,
    required this.at,
    required this.size,
    required this.hidden,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (hidden) return const SizedBox.shrink();
    final d = offset.abs();

    // The active numeral is the subject; the rest are the sequence around it.
    final pt = size * (1 - (d * 0.20).clamp(0.0, 0.42));
    final t = (1 - d).clamp(0.0, 1.0);
    final colour = Color.lerp(context.hairline, context.deep, t * t)!;

    // Leaning with the curve is what makes this an arc and not a list. The
    // tangent at this stop is the arc's own angle.
    final lean = offset * _Sequence._step;

    return Positioned(
      left: at.dx + 26,
      top: at.dy - pt * 0.72,
      child: Transform.rotate(
        angle: lean,
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Text(
            // 01, 02 … the reference's own device, and it numbers a real
            // sequence rather than decorating one.
            (index + 1).toString().padLeft(2, '0'),
            // ⚠️ THE NUMERAL DOES NOT TAKE TEXT SCALE. It is a graphic mark,
            // sized from the arc's own geometry so two stops can never
            // collide; letting it grow to 1.6x is what turned the sequence
            // into a heap. Every WORD on this screen scales normally.
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: pt,
              height: 1,
              letterSpacing: -pt * 0.045,
              color: colour,
            ),
          ),
        ),
      ),
    );
  }
}

/// The active chapter's label and line.
///
/// Beside the numeral when the page can carry a column; beneath it when it
/// cannot. Both are the same composition — the words follow the numeral either
/// way — rather than a phone layout and a separate small-screen fallback.
class _Words extends StatelessWidget {
  final List<_Chapter> chapters;
  final double t;
  final _Metrics m;

  const _Words({required this.chapters, required this.t, required this.m});

  @override
  Widget build(BuildContext context) {
    final i = t.round().clamp(0, chapters.length - 1);
    final c = chapters[i];

    // Fades through the crossing so the words never contradict the numeral
    // they belong to.
    final settle = (1 - (t - i).abs() * 2.4).clamp(0.0, 1.0);

    final at = m.at(0);
    final top = m.stacked
        // Below the numeral, clear of its descender.
        ? at.dy + m.numeral * 0.42
        : at.dy - 44;

    return Positioned(
      left: m.wordsLeft,
      width: math.max(m.wordsWidth, 96),
      top: top,
      child: Opacity(
        opacity: settle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(c.label, style: _labelStyle(context)),
            const SizedBox(height: spaceSmall),
            Text(c.body, style: _bodyStyle(context)),
          ],
        ),
      ),
    );
  }
}


// ═══════════════════════════════════════════════════════════════════════════
// CHROME
// ═══════════════════════════════════════════════════════════════════════════

class _TopBar extends StatelessWidget {
  final int year;
  final VoidCallback onClose;

  const _TopBar({required this.year, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceScreen, spaceMedium, spaceSmall, 0),
      child: Row(
        children: [
          // The year is the masthead, set the way the reference sets its brand:
          // small, tracked out, unmistakably a label rather than a headline.
          Text('$year', style: _mastheadStyle(context)),
          const Spacer(),
          IconButton(
            icon: Icon(Icons.close_rounded, color: context.textPrimary),
            tooltip: 'Close',
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// The reference's credit line, carrying something true instead.
class _Footer extends StatelessWidget {
  final int count;
  final int index;

  const _Footer({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, 0, spaceScreen, spaceLarge),
      child: Row(
        children: [
          Text('${(index + 1).toString().padLeft(2, '0')}'
              ' / ${count.toString().padLeft(2, '0')}',
              style: _footerStyle(context)),
          const SizedBox(width: spaceMedium),
          Expanded(child: Divider(height: 1, color: context.hairline)),
          const SizedBox(width: spaceMedium),
          Text('Swipe', style: _footerStyle(context)),
        ],
      ),
    );
  }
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
      child: Padding(
        padding: const EdgeInsets.all(spaceScreen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: _labelStyle(context)),
            const SizedBox(height: spaceSmall),
            Text(body, style: _bodyStyle(context)),
            const SizedBox(height: spaceLarge),
            TextButton(
              onPressed: onClose,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text('Close', style: _labelStyle(context)),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// TYPE
//
// Every colour below is a token out of `theme.dart`. Nothing is mixed, tinted
// or "chosen" here — TASTE/Color's rule is that the product's palette is the
// final design and a reference supplies structure, never colour.
// ═══════════════════════════════════════════════════════════════════════════

TextStyle _mastheadStyle(BuildContext context) => TextStyle(
  fontFamily: 'Inter',
  fontWeight: FontWeight.w600,
  fontSize: 13,
  letterSpacing: 3.4,
  color: context.textPrimary,
);

TextStyle _labelStyle(BuildContext context) => TextStyle(
  fontFamily: 'Poppins',
  fontWeight: FontWeight.w600,
  fontSize: 17,
  height: 1.3,
  color: context.textPrimary,
);

TextStyle _bodyStyle(BuildContext context) => TextStyle(
  fontFamily: 'Poppins',
  fontSize: 15,
  height: 1.55,
  color: context.textSecondary,
);

TextStyle _footerStyle(BuildContext context) => TextStyle(
  fontFamily: 'Inter',
  fontSize: 11,
  letterSpacing: 1.6,
  color: context.textSecondary,
);
