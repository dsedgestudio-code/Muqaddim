import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/islamic_calendar.dart';
import '../../core/supabase_service.dart';
import '../../providers/settings_provider.dart';
import 'season_scene.dart';

/// Shown once when a season begins — Ramadan Mubarak, Eid Mubarak.
///
/// ── ⚠️ ONCE PER SEASON, NOT ONCE PER DAY ──────────────────────────────────
///
/// The old Eid greeting on the Islamic date screen claimed a day at a time,
/// and its own comment explains why Ramadan was excluded: "a full-screen
/// overlay every day for thirty days would be an obstacle, not a greeting."
/// That was the right instinct and the wrong fix — the answer is to show it
/// ONCE, on the day the month turns, not to leave the biggest month of the
/// year without a moment.
///
/// The claim is keyed by season AND HIJRI YEAR — `ramadan:1448` — not by the
/// date it began. That distinction matters: if the Nazim withdraws a
/// declaration and re-declares it a day later, a date-keyed claim would count
/// as a new season and greet everybody a second time in the same week. The
/// year is the thing that actually identifies "this Ramadan".
///
/// ⚠️ AND IT IS KEYED PER ACCOUNT. Every device in this organisation is
/// shared — that is the whole reason `adhan.<uid>.<prayer>` exists — so a
/// device-wide key would mean the first person to open the app on a handset
/// spends the greeting for everybody else on it.
class SeasonGreetingGate {
  static const _prefix = 'season_greeting';

  /// Test seam, matching `OfficeOrientationGate`'s: production reads the app's
  /// own `SharedPreferences`, a test hands in a map.
  static Map<String, String>? debugStore;

  static String _key(String uid) => '$_prefix.$uid';

  static String? _read(String uid) => debugStore != null
      ? debugStore![_key(uid)]
      : appPrefs?.getString(_key(uid));

  static void _write(String uid, String v) {
    if (debugStore != null) {
      debugStore![_key(uid)] = v;
      return;
    }
    // Fire and forget: a failed write costs one repeated greeting, never
    // correctness.
    unawaited(appPrefs?.setString(_key(uid), v) ?? Future<bool>.value(false));
  }

  /// The signature of "this season, this year".
  static String signatureOf(IslamicSeason season, int hijriYear) =>
      '${season.name}:$hijriYear';

  /// True at most once for a given season in a given year. Claims it in the
  /// same breath, so two callers in one frame cannot both win.
  static bool claim(IslamicSeason season, int hijriYear, {String? uid}) {
    final who = uid ?? currentUserIdOrNull;
    if (who == null) return false;
    if (season == IslamicSeason.none) return false;

    final sig = signatureOf(season, hijriYear);
    if (_read(who) == sig) return false;
    _write(who, sig);
    return true;
  }
}

/// `currentUserId` reaches through `Supabase.instance.client`, which raises
/// when the client is not up. Nothing on this path should crash a launch.
String? get currentUserIdOrNull {
  try {
    return currentUserId;
  } catch (_) {
    return null;
  }
}

/// The greeting: an illuminated folio.
///
/// ── ⚠️ ONE RAMADAN CARD, ONE EID CARD ─────────────────────────────────────
///
/// The owner's instruction: a single Ramadan card and a single Eid card, and
/// the ONLY thing that changes between Eid ul-Fitr and Eid ul-Adha is the
/// verse. That is why there is one screen here and a lookup in [_Verse],
/// rather than three screens that would drift apart the first time one was
/// touched.
///
/// ── ⚠️ THE MOTION IS THE FEATURE, AND THIS IS ITS THIRD KIND ──────────────
///
/// The brief has not moved: "every single thing should be really animated to
/// the point it feels like everything is in a movie" — fluid, elegant,
/// graceful, with a wow to it, and "minimal" defined by him as UNCLUTTERED
/// rather than held back.
///
/// v1 bought that with atmosphere — glow, bloom, particles, a gradient sky —
/// which is four of the triggers `TASTE/Visual-Language.md` names outright.
/// v2 bought it with assembly: a band wiping down, lanterns dropping, corner
/// rosettes unfurling. Both were rejected, and the second time the artwork was
/// genuinely good, which is what finally located the fault: a greeting-card
/// poster is a generic object, and craft does not rescue a generic object.
///
/// This buys it with GILDING. The page is ruled, the medallion's rays ignite
/// in one sweep of the compass, the crescent is cut out of finished metal, the
/// cartouche closes around two words. One authored moment, in the order an
/// illuminator actually works, and then stillness — bar a raking light that
/// crosses the gold every nine seconds the way gold leaf does on a tilted
/// page.
///
/// ── LAYOUT: A FOLIO, NOT A SCREEN ─────────────────────────────────────────
///
/// From the 14th century a manuscript's opening was enclosed in a ruled frame,
/// and the text block on that opening is deliberately SMALLER than on ordinary
/// leaves — the margin is the ceremony. That is the whole justification for
/// how much air is on this page, and it is why the measure is narrower here
/// than anywhere else in the app.
class SeasonGreetingScreen extends ConsumerWidget {
  final IslamicSeason season;

  const SeasonGreetingScreen({required this.season, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Illumination.of(season).fieldDark,
      body: SeasonScene(
        season: season,
        child: SafeArea(
          // ⚠️ THE WHOLE PAGE SCROLLS, AND A VERSE IS NEVER CLIPPED.
          //
          // The first version put the verse in a `Flexible` with its own inner
          // scroll view. Al-Hajj 22:37 — the Eid ul-Adha verse — is roughly
          // twice the length of the other two, so the Flexible squeezed it and
          // the inner scroll silently hid the rest: the Arabic stopped
          // mid-sentence and the Urdu and the citation were not on the screen
          // at all. Truncating scripture to fit a layout is not a rounding
          // error.
          //
          // One scroll view around everything, no Flexible, no inner scroll.
          child: SingleChildScrollView(
            // ⚠️ INSIDE THE ARCH, NOT INSIDE THE SCREEN. At a flat 32pt the
            // verse ran under the jambs and into the finials on them — the
            // frame is not a border round the page, it is a room the text sits
            // in. The arch's moulding stands at 7.5% of the width plus its own
            // band and inner rule, so the measure clears all of it.
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width * 0.155,
            ),
            child: _Folio(season: season),
          ),
        ),
      ),
    );
  }
}

/// Everything inside the ruled frame, in the order an illuminator lays it.
class _Folio extends StatelessWidget {
  final IslamicSeason season;

  const _Folio({required this.season});

  @override
  Widget build(BuildContext context) {
    final t = SeasonSceneTiming.of(context);
    final h = MediaQuery.sizeOf(context).height;
    final w = MediaQuery.sizeOf(context).width;

    // The medallion is the head of the page, so it is sized off the page —
    // capped, because on a tablet a shamsa scaled to the full width stops
    // being an illumination and becomes a wallpaper.
    final radius = math.min(w * 0.255, 100.0);

    // ⚠️ THE RHYTHM IS TUNED SO THE ACTION IS VISIBLE AT REST.
    //
    // The first cut ran the medallion at 0.33w with 5% gaps, and on a 390×844
    // phone that pushed "Begin" under the fold — the reader's first frame was
    // a beautiful page with no way off it, and the button only existed if you
    // thought to scroll. Everything here lost roughly a third of its air.
    //
    // Eid ul-Adha still scrolls, and that is correct rather than a miss: its
    // verse is twice the length of the other two, and a page that shrinks
    // scripture to fit a button is the trade this file already refused once.
    final gap = h * 0.028;

    return Column(
      children: [
        SizedBox(height: h * 0.055),

        Shamsa(
          progress: t.gild,
          ill: t.ill,
          season: season,
          radius: radius,
        ),

        SizedBox(height: gap),

        _Cartouche(season: season, ill: t.ill),

        SizedBox(height: gap),

        _Verse(season: season, ill: t.ill, gild: t.gild),

        const SizedBox(height: spaceLarge),

        _Dismiss(season: season, ill: t.ill),

        SizedBox(height: h * 0.085),
      ],
    );
  }
}

/// The title panel: two words between two rules.
///
/// ── ⚠️ A CARTOUCHE, WHICH IS A PANEL, NOT A HEADING WITH A LINE UNDER IT ──
///
/// In a manuscript the title sits in its own ruled compartment — closed above
/// and below — and the ruling is what tells the eye this block is not body
/// text. Two rules and no box: a filled panel here would make the one bold
/// object on the page compete with the medallion above it.
///
/// The rules OPEN from the centre outward as the words arrive, which is the
/// same gesture as the jadwal ruling itself, one scale down. Nothing on this
/// page slides in from off-screen; everything grows from its own centre, the
/// way ink spreads from where the pen touched.
class _Cartouche extends StatelessWidget {
  final IslamicSeason season;
  final Illumination ill;

  const _Cartouche({required this.season, required this.ill});

  /// ⚠️ TWO WORDS AT TWO SIZES, WHICH IS THE WHOLE TYPOGRAPHY. There is no
  /// third weight and no italic: the page already carries ornament, and
  /// `TASTE/Typography.md` asks the type to do the work rather than be
  /// decorated. The scale jump between the two lines IS the hierarchy.
  (String, String) get _words => switch (season) {
        IslamicSeason.ramadan => ('RAMADAN', 'MUBARAK'),
        _ => ('EID', 'MUBARAK'),
      };

  @override
  Widget build(BuildContext context) {
    final (first, second) = _words;

    return Column(
      children: [
        _Rule(ill: ill, delay: 1450),
        const SizedBox(height: spaceLarge),

        // ⚠️ THE WORD IS STRUCK, NOT COLOURED — and this is the same fix that
        // rescued the ornament. `color:` paints every letter one flat gold,
        // which is the tell of vector clipart at any size and unmissable at
        // 42pt. `foreground` takes a Paint, so the greeting is filled from the
        // page's own gilding ramp: deep at the R, bright through the middle,
        // deep again at the N. One light, falling across the word and the arch
        // and the mandalas alike.
        //
        // `FittedBox` rather than a smaller size — the word is the same size
        // on every phone that can hold it, and shrinks only where it must.
        LayoutBuilder(
          builder: (context, box) => FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              first,
              style: TextStyle(
                fontFamily: 'PlayfairDisplay',
                fontWeight: FontWeight.w700,
                fontSize: 42,
                height: 1.0,
                letterSpacing: 4.5,
                foreground: Paint()
                  ..shader = ill.gild(
                    Rect.fromLTWH(0, 0, box.maxWidth, 52),
                  ),
              ),
            ),
          ),
        )
            .animate()
            .fadeIn(delay: 1600.ms, duration: 700.ms, curve: curveEmphasized)
            .scaleXY(begin: 0.94, end: 1, curve: curveEmphasized),

        const SizedBox(height: spaceSmall),

        // The second word is ink, not metal. Two golds stacked would read as
        // one block of gold; the tonal change is what separates the lines
        // without a third size.
        Text(
          second,
          style: AppTextStyles.labelLarge.copyWith(
            color: ill.ink,
            letterSpacing: 9,
            fontSize: 13,
          ),
        ).animate().fadeIn(delay: 1800.ms, duration: 700.ms),

        const SizedBox(height: spaceLarge),
        _Rule(ill: ill, delay: 1500),
      ],
    );
  }
}

/// One rule of the cartouche, opening from its centre.
class _Rule extends StatelessWidget {
  final Illumination ill;
  final int delay;

  const _Rule({required this.ill, required this.delay});

  @override
  Widget build(BuildContext context) {
    final rule = Container(
      height: 1,
      width: 210,
      color: ill.goldLight.withValues(alpha: 0.55),
    );

    if (context.reducedMotion) {
      return rule.animate().fadeIn(delay: delay.ms, duration: 500.ms);
    }

    return rule
        .animate()
        .fadeIn(delay: delay.ms, duration: 300.ms)
        .scaleX(begin: 0, end: 1, duration: 850.ms, curve: curveEmphasized);
  }
}

/// The verse, its translation, and where it is from.
class _Verse extends StatelessWidget {
  final IslamicSeason season;
  final Illumination ill;
  final double gild;

  const _Verse({
    required this.season,
    required this.ill,
    required this.gild,
  });

  static const _verses = <IslamicSeason, (String ar, String ur, String cite)>{
    IslamicSeason.ramadan: (
      'يَـٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُوا۟ كُتِبَ عَلَيْكُمُ ٱلصِّيَامُ كَمَا '
          'كُتِبَ عَلَى ٱلَّذِينَ مِن قَبْلِكُمْ لَعَلَّكُمْ تَتَّقُونَ',
      'اے ایمان والو! تم پر بھی روزہ رکھنا فرض کیا گیا ہے جیسے کہ فرض کیا گیا '
          'تھا تم سے پہلوں پر تاکہ تمہارے اندر تقویٰ پیدا ہوجائے۔',
      'AL-BAQARAH  ·  2:183',
    ),
    IslamicSeason.eidUlFitr: (
      'قُلْ بِفَضْلِ ٱللَّهِ وَبِرَحْمَتِهِۦ فَبِذَٰلِكَ فَلْيَفْرَحُوا۟ هُوَ '
          'خَيْرٌ مِّمَّا يَجْمَعُونَ',
      'فرمائیے! (یہ سب کچھ) اللہ کے فضل اور اس کی رحمت کے باعث ہے، پس چاہیے کہ '
          'وہ اس پر خوشیاں منائیں، یہ اس (سرمائے) سے کہیں بہتر ہے جو وہ جمع '
          'کرتے ہیں۔',
      'YUNUS  ·  10:58',
    ),
    IslamicSeason.eidUlAdha: (
      'لَن يَنَالَ ٱللَّهَ لُحُومُهَا وَلَا دِمَآؤُهَا وَلَـٰكِن يَنَالُهُ '
          'ٱلتَّقْوَىٰ مِنكُمْ ۚ كَذَٰلِكَ سَخَّرَهَا لَكُمْ لِتُكَبِّرُوا۟ '
          'ٱللَّهَ عَلَىٰ مَا هَدَىٰكُمْ ۗ وَبَشِّرِ ٱلْمُحْسِنِينَ',
      'اللہ کو نہ ان کا گوشت پہنچتا ہے اور نہ ان کا خون، بلکہ اسے تو تمہارے دل '
          'کی پرہیزگاری (تقویٰ) پہنچتی ہے، اسی طرح اللہ نے ان جانوروں کو '
          'تمہارا فرمانبردار کر دیا ہے تاکہ تم اس کی دی ہوئی ہدایت پر اس کی '
          'بڑائی بیان کرو، اور نیکی کرنے والوں کو خوشخبری سنا دیجئے۔',
      'AL-HAJJ  ·  22:37',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final verse = _verses[season];
    if (verse == null) return const SizedBox.shrink();
    final (arabic, urdu, cite) = verse;
    final rise = context.reducedMotion ? 0.0 : 10.0;

    return Column(
      children: [
        // ⚠️ NotoNaskhArabic FOR BOTH SCRIPTS, AND IT IS NOT OPTIONAL.
        // Poppins and Inter carry no Arabic glyphs at all — set in either,
        // every line here renders as a row of missing-glyph boxes. Noto Naskh
        // covers the full Arabic block including the Urdu-specific letters
        // (ٹ ڈ ڑ ں ے ھ), which is why it was bundled for the finance PDFs.
        //
        // ⚠️ URDU IS CONVENTIONALLY SET IN NASTALIQ, NOT NASKH. This renders
        // correctly and legibly but reads as Arabic-style Urdu. Shipping Noto
        // Nastaliq Urdu would be idiomatic; that is an asset decision, and it
        // is flagged for the owner rather than taken.
        Text(
          arabic,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'NotoNastaliqUrdu',
            // ⚠️ A FALLBACK, BECAUSE THE URDU RENDERED TOFU. Noto Naskh
            // Arabic carries no ASCII parentheses, and the owner's Eid
            // ul-Fitr and Eid ul-Adha translations both use them — they came
            // out as missing-glyph boxes mid-sentence. The text is his and is
            // not edited to suit a font; the font gets a fallback that has the
            // characters instead.
            fontFamilyFallback: const ['NotoNaskhArabic', 'Inter'],
            fontSize: 16,
            // Generous, because a mushaf is. Tight leading on vocalised
            // Arabic collides the harakat above one line with the letters
            // below it.
            height: 2.15,
            color: ill.ink,
          ),
        )
            .animate()
            .fadeIn(delay: 2050.ms, duration: 800.ms)
            .moveY(begin: rise, end: 0, curve: curveEmphasized),

        const SizedBox(height: spaceLarge),

        // The mark that ends a verse in a real mushaf, driven off the gilding
        // rather than a delay of its own — it is the last piece of metal laid
        // on the page, so it lands with the medallion's final rays.
        VerseMarker(
          progress: ((gild - 0.90) / 0.10).clamp(0.0, 1.0),
          ill: ill,
        ),

        const SizedBox(height: spaceLarge),

        Text(
          urdu,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'NotoNastaliqUrdu',
            fontFamilyFallback: const ['NotoNaskhArabic', 'Inter'],
            fontSize: 12,
            height: 2.1,
            color: ill.inkSoft,
          ),
        )
            .animate()
            .fadeIn(delay: 2350.ms, duration: 800.ms)
            .moveY(begin: rise, end: 0, curve: curveEmphasized),

        const SizedBox(height: spaceLarge),

        // The colophon. Gold rather than a grey label: on this ground the
        // muted step does not clear AA, and a citation set in the page's own
        // metal reads as part of the illumination instead of as metadata.
        Text(
          cite,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSmall.copyWith(
            color: ill.goldLight.withValues(alpha: 0.8),
            letterSpacing: 2.6,
          ),
        ).animate().fadeIn(delay: 2600.ms, duration: 700.ms),
      ],
    );
  }
}

class _Dismiss extends StatelessWidget {
  final IslamicSeason season;
  final Illumination ill;

  const _Dismiss({required this.season, required this.ill});

  @override
  Widget build(BuildContext context) {
    // Plain words, not "Get Started". A reference's button belongs to an
    // onboarding flow; this is a greeting, and the only thing after it is the
    // app the person was already using.
    final label = season == IslamicSeason.ramadan ? 'Begin' : 'Ameen';

    final button = TextButton(
      onPressed: () {
        AppFeedback.tap();
        Navigator.of(context).maybePop();
      },
      style: TextButton.styleFrom(
        foregroundColor: ill.goldLight,
        padding: const EdgeInsets.symmetric(horizontal: spaceXL, vertical: 14),
        side: BorderSide(color: ill.goldLight.withValues(alpha: 0.55)),
        shape: const StadiumBorder(),
        textStyle: AppTextStyles.labelLarge.copyWith(letterSpacing: 1.2),
      ),
      child: Text(label),
    );

    // Last in, well after the reader has had the verse — a way out offered
    // too early is an invitation to skip.
    return button.animate().fadeIn(delay: 2900.ms, duration: 700.ms);
  }
}
