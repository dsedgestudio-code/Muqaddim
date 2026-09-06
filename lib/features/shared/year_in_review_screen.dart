import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/year_in_review.dart';
import '../../providers/year_in_review_provider.dart';
import '../../widgets/medal_badge.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/static_lottie.dart';

/// The year, told back to one person.
///
/// ── ⚠️ PRIVATE. NOT "MOSTLY PRIVATE" ──────────────────────────────────────
/// Owner instruction, 2026-09-06: "the whole ceremony is just for the person
/// themselves… this story isn't shown to anyone else." This screen renders
/// prayer counts, which are private even from the Circle In-Charge, and it is
/// fed by an RPC that cannot be asked for anybody else's year.
///
/// Nothing here is shareable, nothing is written back, and there is no version
/// of this screen that takes a profile id. If a "compare with the circle" idea
/// ever arrives, it needs its own data path and its own argument about
/// privacy — not a parameter added here.
///
/// ── WHY A SLIDESHOW AND NOT A PAGE ────────────────────────────────────────
/// Three screens swiped through, not one long scroll. A scroll is a report; a
/// swipe is a story, and the pacing is what makes a list of counts feel like a
/// year rather than a receipt. It is also why each slide holds ONE idea: the
/// opening, the figures, the moments.
class YearInReviewScreen extends ConsumerStatefulWidget {
  /// The year to tell. Defaults to the one just finished, which is what the
  /// notification links to.
  final int? year;

  const YearInReviewScreen({this.year, super.key});

  @override
  ConsumerState<YearInReviewScreen> createState() => _YearInReviewScreenState();
}

class _YearInReviewScreenState extends ConsumerState<YearInReviewScreen> {
  final _pages = PageController();
  int _page = 0;

  /// ⚠️ THE YEAR JUST ENDED, NOT THE CURRENT ONE. The ceremony fires when a
  /// year turns, so on 2 January "your year" means the one behind you. Opening
  /// it in June — from a notification kept, or a link — still means that year.
  int get _year => widget.year ?? DateTime.now().year - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myYearInReviewProvider(_year));

    return Scaffold(
      // The one screen in the app that is navy edge to edge. It is a ceremony;
      // it should not look like the rest of the furniture.
      backgroundColor: colorNavy,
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

          final slides = <Widget>[
            _Opening(r: r),
            _Figures(r: r),
            _Moments(r: r),
          ];

          return SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded, color: colorWhite),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: slides,
                  ),
                ),
                _Dots(count: slides.length, current: _page),
                const SizedBox(height: spaceLarge),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SLIDE 1 — the opening
// ═══════════════════════════════════════════════════════════════════════════

class _Opening extends StatelessWidget {
  final YearInReview r;

  const _Opening({required this.r});

  @override
  Widget build(BuildContext context) {
    return _Slide(
      children: [
        Text('Your', style: _quiet),
        Text('${r.year}', style: _huge),
        const SizedBox(height: spaceLarge),
        Text(
          r.joinedThisYear
              ? 'The year you joined Muqaddim.'
              : 'Another year of it.',
          style: _lead,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: spaceXL),
        if (r.gatherings > 0)
          Text(
            'You were there ${r.gatherings} times.',
            style: _lead.copyWith(color: colorSkyLight),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SLIDE 2 — the figures
// ═══════════════════════════════════════════════════════════════════════════

class _Figures extends StatelessWidget {
  final YearInReview r;

  const _Figures({required this.r});

  static const _months = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context) {
    return _Slide(
      children: [
        Text('In numbers', style: _quiet),
        const SizedBox(height: spaceLarge),

        if (r.gatherings > 0)
          _Line(value: '${r.gatherings}', label: 'gatherings attended'),
        // ⚠️ FAJR NAMED SEPARATELY. It is the one nobody logs by accident, so
        // it says something about the person that a total does not.
        if (r.fajr > 0) _Line(value: '${r.fajr}', label: 'Fajr prayers logged'),
        if (r.prayerDays > 0)
          _Line(value: '${r.prayerDays}', label: 'days you logged a prayer'),
        if (r.books > 0) _Line(value: '${r.books}', label: 'books borrowed'),
        if (r.achievements > 0)
          _Line(value: '${r.achievements}', label: 'honours earned'),
        if (r.bestStreak > 0)
          _Line(value: '${r.bestStreak}', label: 'your longest run, ever'),

        if (r.busiestMonth != null) ...[
          const SizedBox(height: spaceLarge),
          Text(
            '${_months[r.busiestMonth!]} was your busiest month.',
            style: _lead.copyWith(color: colorSkyLight),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  final String value;
  final String label;

  const _Line({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: spaceMedium),
      child: Column(
        children: [
          // FittedBox: a four-figure prayer count at 1.6x text scale is wider
          // than the phone.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: _big),
          ),
          Text(label,
              style: _quiet.copyWith(fontSize: 13),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SLIDE 3 — the moments
// ═══════════════════════════════════════════════════════════════════════════

class _Moments extends StatelessWidget {
  final YearInReview r;

  const _Moments({required this.r});

  static const _months = [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    // ⚠️ CAPPED. A member who borrowed forty books has forty moments, and a
    // slide that scrolls forever is not a slide. The list is already
    // oldest-first, so this keeps the START of the year — where joining and a
    // first gathering live — rather than an arbitrary tail.
    final shown = r.moments.take(9).toList();
    final medals = [
      for (final e in r.medals.entries) (medal: e.key, count: e.value),
    ]..sort((a, b) => a.medal.compareTo(b.medal));

    return _Slide(
      children: [
        Text('What happened', style: _quiet),
        const SizedBox(height: spaceLarge),

        if (medals.isNotEmpty) ...[
          MedalRow(counts: medals, size: 52, showLabels: false),
          const SizedBox(height: spaceLarge),
        ],

        for (final m in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: spaceMedium),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 58,
                  child: Text(
                    '${m.on.day} ${_months[m.on.month]}',
                    style: _quiet.copyWith(fontSize: 12),
                  ),
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Text(m.label,
                      style: _lead.copyWith(fontSize: 15),
                      textAlign: TextAlign.start),
                ),
              ],
            ),
          ),

        if (r.moments.length > shown.length)
          Text('…and ${r.moments.length - shown.length} more.',
              style: _quiet.copyWith(fontSize: 12)),

        const SizedBox(height: spaceXL),
        // The one piece of art on the ceremony, held still like every other
        // honour in the app.
        const StaticLottie(
          asset: 'assets/lottie/laurels.json',
          size: 72,
          fallbackIcon: Icons.emoji_events_rounded,
          fallbackColor: colorAccentLight,
        ),
        const SizedBox(height: spaceMedium),
        Text('Only you can see this.',
            style: _quiet.copyWith(fontSize: 12), textAlign: TextAlign.center),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Shared furniture
// ═══════════════════════════════════════════════════════════════════════════

/// ⚠️ FIXED COLOURS, NOT TOKENS. This screen is navy in both themes — it is a
/// ceremony, not a page, and a light-mode version of it would be a different
/// screen wearing the same words.
final _huge = AppTextStyles.displayLarge.copyWith(color: colorWhite, height: 1);
final _big = AppTextStyles.displayLarge.copyWith(color: colorWhite, fontSize: 52);
final _lead = AppTextStyles.headlineMedium.copyWith(color: colorWhite);
final _quiet = AppTextStyles.overline.copyWith(color: colorAccentLight);

class _Slide extends StatelessWidget {
  final List<Widget> children;

  const _Slide({required this.children});

  /// ⚠️ EVERY SLIDE CENTRES WHEN IT FITS AND SCROLLS WHEN IT DOES NOT, and
  /// that is not belt-and-braces — it is the fix for a real overflow.
  ///
  /// The first version let each slide declare whether it scrolled, and the
  /// figures slide said no. It holds up to six numbers plus a closing line,
  /// and on a 667dp phone that is 74 pixels too many — the preview golden
  /// threw `RenderFlex overflowed by 74 pixels` the first time it ran. The
  /// count varies per person, so no slide can know in advance whether it
  /// fits: somebody with medals, books and a long streak overflows where
  /// somebody with two figures does not.
  ///
  /// `ConstrainedBox(minHeight: viewport)` around a `Center` inside the
  /// scroll view is what buys both: short content sits in the middle of the
  /// page, long content scrolls from the top.
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceLarge, vertical: spaceMedium),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - spaceMedium * 2,
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
          ),
        ),
      );
    });
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int current;

  const _Dots({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: motionFast,
            curve: curveEmphasized,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == current ? 22 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: i == current ? colorAccent : colorWhite.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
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
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(spaceLarge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: _lead, textAlign: TextAlign.center),
              const SizedBox(height: spaceMedium),
              Text(body,
                  style: _quiet.copyWith(fontSize: 13),
                  textAlign: TextAlign.center),
              const SizedBox(height: spaceLarge),
              TextButton(
                onPressed: onClose,
                child: const Text('Close',
                    style: TextStyle(color: colorAccentLight)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
