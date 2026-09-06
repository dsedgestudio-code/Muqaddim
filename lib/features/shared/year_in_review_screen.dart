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
    // ⚠️ "Your" WAS AN EYEBROW OVER THE YEAR AND IT IS GONE. A label stacked
    // above a heading is banned outright in this app's quality bar — the
    // heading carries its own weight. The year stands alone as the subject and
    // the sentence beneath does the explaining.
    return _Slide(
      children: [
        Text('${r.year}', style: _huge),
        const SizedBox(height: spaceLarge),
        Text(
          r.joinedThisYear
              ? 'The year you joined Muqaddim.'
              : 'Another year of it.',
          style: _lead,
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

  /// ⚠️ THIS SLIDE WAS THE BANNED HERO-METRIC TEMPLATE, SIX TIMES OVER.
  ///
  /// Big number, small label, repeated — the quality bar names that shape
  /// explicitly as a thing to refuse, and stacking six of them made a dashboard
  /// painted navy rather than a story. TASTE/Layout: "tables and cards repeated
  /// page after page were explicitly rejected as reading generic."
  ///
  /// It is now sentences with the figure set inside them, which is how a person
  /// would actually say it out loud. TASTE/Typography: "where a design has
  /// personality, it should come from type and composition rather than from
  /// applied effects." The number carries the emphasis by weight and size; the
  /// words around it carry the meaning, so no label is needed under anything.
  @override
  Widget build(BuildContext context) {
    final lines = <({String lead, String figure, String tail})>[
      if (r.gatherings > 0)
        (lead: 'You were there ', figure: '${r.gatherings}', tail: ' times.'),
      // ⚠️ FAJR NAMED SEPARATELY. It is the one nobody logs by accident, so it
      // says something about the person that a total does not.
      if (r.fajr > 0)
        (lead: 'You logged ', figure: '${r.fajr}', tail: ' Fajr prayers.'),
      if (r.prayerDays > 0 && r.fajr == 0)
        (lead: 'You prayed on ', figure: '${r.prayerDays}', tail: ' days.'),
      if (r.books > 0)
        (
          lead: 'You borrowed ',
          figure: '${r.books}',
          tail: r.books == 1 ? ' book.' : ' books.'
        ),
      if (r.bestStreak > 0)
        (
          lead: 'Your longest run reached ',
          figure: '${r.bestStreak}',
          tail: '.'
        ),
    ];

    return _Slide(
      children: [
        for (final l in lines) ...[
          _Statement(lead: l.lead, figure: l.figure, tail: l.tail),
          const SizedBox(height: spaceLarge),
        ],
        if (r.busiestMonth != null)
          Text(
            '${_months[r.busiestMonth!]} was your busiest month.',
            style: _lead.copyWith(color: colorSkyLight, fontSize: 17),
            textAlign: TextAlign.center,
          ),
      ],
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
      textAlign: TextAlign.center,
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
        // ⚠️ NO HEADING HERE EITHER. "What happened" was an eyebrow over a
        // list; the dated rows say what they are without being announced, and
        // the medals above them are self-evident.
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
final _lead = AppTextStyles.headlineMedium.copyWith(color: colorWhite);
final _quiet = AppTextStyles.overline.copyWith(color: colorAccentLight);

/// The words of a statement, and the figure inside it. One scale step and one
/// weight step apart — enough that the number is the emphasis, close enough
/// that they read as one sentence rather than a number with a caption.
final _sentence = AppTextStyles.headlineMedium
    .copyWith(color: colorWhite, fontSize: 26, height: 1.35);
final _figure = AppTextStyles.displayLarge
    .copyWith(color: colorAccentLight, fontSize: 40, height: 1.35);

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
