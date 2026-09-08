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
      backgroundColor: colorSurface,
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
                  _Footer(count: chapters.length, index: _index),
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

  /// How far apart the stops sit, in radians along that circle.
  static const _step = 0.115;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final centre = Offset(_cx * w, h / 2);
        final radius = _r * w;

        Offset at(double slot) {
          // slot 0 is the active stop, dead centre; negatives sit above.
          final a = slot * _step;
          return centre + Offset(math.cos(a), math.sin(a)) * radius;
        }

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
                  centre: centre,
                  radius: radius,
                  stops: [
                    for (var i = 0; i < chapters.length; i++) at(i - t),
                  ],
                  activeIndex: t,
                ),
              ),
            ),

            // Every chapter's numeral, placed by its distance from the reader.
            for (var i = 0; i < chapters.length; i++)
              _Numeral(
                index: i,
                offset: i - t,
                at: at(i - t),
                onTap: () => onTapStop(i),
              ),

            // The active chapter's words, beside its stop.
            _Words(chapters: chapters, t: t, at: at(0)),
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

  const _ArcPainter({
    required this.centre,
    required this.radius,
    required this.stops,
    required this.activeIndex,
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
        ..color = colorBorder,
    );

    for (var i = 0; i < stops.length; i++) {
      final d = (i - activeIndex).abs();
      final live = d < 0.5;
      canvas.drawCircle(
        stops[i],
        live ? 4.5 : 3,
        Paint()
          ..color = live
              ? colorPrimary
              // Pale, but never invisible: these are the sequence's own
              // punctuation and a reader counts them.
              : colorTextSecondary.withValues(alpha: 0.28),
      );
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.activeIndex != activeIndex || old.centre != centre;
}

/// One oversized numeral, sitting on the arc and leaning with it.
class _Numeral extends StatelessWidget {
  final int index;

  /// Distance from the reader, in stops. 0 is the active one.
  final double offset;
  final Offset at;
  final VoidCallback onTap;

  const _Numeral({
    required this.index,
    required this.offset,
    required this.at,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final d = offset.abs();

    // The active numeral is the subject; the rest are the sequence around it.
    final size = 96 - (d * 22).clamp(0.0, 40.0);
    final t = (1 - d).clamp(0.0, 1.0);
    final colour = Color.lerp(colorBorder, colorNavy, t * t)!;

    // Leaning with the curve is what makes this an arc and not a list. The
    // tangent at this stop is the arc's angle plus a quarter turn.
    final lean = offset * _Sequence._step;

    return Positioned(
      left: at.dx + 26,
      top: at.dy - size * 0.72,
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
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: size,
              height: 1,
              letterSpacing: -size * 0.045,
              color: colour,
            ),
          ),
        ),
      ),
    );
  }
}

/// The active chapter's label and line, set beside its numeral.
class _Words extends StatelessWidget {
  final List<_Chapter> chapters;
  final double t;
  final Offset at;

  const _Words({required this.chapters, required this.t, required this.at});

  @override
  Widget build(BuildContext context) {
    final i = t.round().clamp(0, chapters.length - 1);
    final c = chapters[i];

    // Fades through the crossing so the words never contradict the numeral
    // they belong to.
    final settle = (1 - (t - i).abs() * 2.4).clamp(0.0, 1.0);

    return Positioned(
      left: at.dx + 168,
      right: spaceScreen,
      top: at.dy - 44,
      child: Opacity(
        opacity: settle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(c.label, style: _labelStyle),
            const SizedBox(height: spaceSmall),
            Text(c.body, style: _bodyStyle),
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
          Text('$year', style: _mastheadStyle),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: colorTextPrimary),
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
              style: _footerStyle),
          const SizedBox(width: spaceMedium),
          const Expanded(child: Divider(height: 1, color: colorBorder)),
          const SizedBox(width: spaceMedium),
          const Text('Swipe', style: _footerStyle),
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
            Text(title, style: _labelStyle),
            const SizedBox(height: spaceSmall),
            Text(body, style: _bodyStyle),
            const SizedBox(height: spaceLarge),
            TextButton(
              onPressed: onClose,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: const Text('Close', style: _labelStyle),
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

const TextStyle _mastheadStyle = TextStyle(
  fontFamily: 'Inter',
  fontWeight: FontWeight.w600,
  fontSize: 13,
  letterSpacing: 3.4,
  color: colorTextPrimary,
);

const TextStyle _labelStyle = TextStyle(
  fontFamily: 'Poppins',
  fontWeight: FontWeight.w600,
  fontSize: 17,
  height: 1.3,
  color: colorTextPrimary,
);

const TextStyle _bodyStyle = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 15,
  height: 1.55,
  color: colorTextSecondary,
);

const TextStyle _footerStyle = TextStyle(
  fontFamily: 'Inter',
  fontSize: 11,
  letterSpacing: 1.6,
  color: colorTextSecondary,
);
