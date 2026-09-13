import 'dart:async';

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

/// The greeting.
///
/// ── ⚠️ ONE RAMADAN CARD, ONE EID CARD ─────────────────────────────────────
///
/// The owner's instruction: a single Ramadan card and a single Eid card, and
/// the ONLY thing that changes between Eid ul-Fitr and Eid ul-Adha is the
/// verse. That is why there is one screen here and a lookup in [_Ayah], rather
/// than three screens that would drift apart the first time one was touched.
///
/// ── ⚠️ THE MOTION IS THE FEATURE, AND ITS KIND CHANGED ────────────────────
///
/// The brief has not moved: "every single thing should be really animated to
/// the point it feels like everything is in a movie" — fluid, elegant,
/// graceful, with a wow to it, and "minimal" defined by him as UNCLUTTERED
/// rather than held back.
///
/// What changed is how that is spent. The first version bought it with
/// atmosphere — glow, bloom, particles, a gradient sky — which is four of the
/// triggers `TASTE/Visual-Language.md` names. This one buys it with ASSEMBLY:
/// the band wipes down, the hairline draws itself around the mihrab, the
/// crescent strokes on, lanterns drop and then swing, the corner rosettes
/// unfurl, the type arrives, a gold rule opens from the centre. A page being
/// made rather than a mood being set — which is also what "deliberate rather
/// than decorated" means.
class SeasonGreetingScreen extends ConsumerWidget {
  final IslamicSeason season;

  const SeasonGreetingScreen({required this.season, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final still = context.reducedMotion;

    // ⚠️ ONE WORLD, IN BOTH THEMES — AND IT IS A LIGHT ONE NOW.
    //
    // The night-sky version argued this screen must always be dark because "a
    // light-mode night sky is not a thing". True, and no longer relevant: the
    // references are illuminated pages, not skies. It is the Ramadan DAY
    // palette whatever the reader's theme says, which is a deliberate
    // single-world decision rather than an oversight.
    return Scaffold(
      backgroundColor: context.pageSurface,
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
          // One scroll view around everything, no Flexible, no inner scroll:
          // a long verse makes the page taller and the reader scrolls. Every
          // word is always reachable.
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Column(
              children: [
                // ⚠️ THE TYPE SITS INSIDE THE ARCH, NOT UNDER IT — WHICH IS
                // WHAT THE REFERENCE DOES. Placed below the band the opening
                // became a large empty panel with a small moon at the top of
                // it, and the greeting read as a caption to the ornament
                // rather than as the thing the arch frames. At 0.31 the first
                // line lands in the lower half of the opening, on paper,
                // comfortably inside the jambs.
                //
                // ⚠️ AND THE TWO CARDS ANCHOR DIFFERENTLY, BECAUSE THEY ARE
                // BUILT DIFFERENTLY. Ramadan has an arch to sit inside, so it
                // takes a measured offset. Eid has only corners and a footer,
                // and the same fixed offset left its shorter text stranded in
                // the upper half with a dead third beneath it — so it centres.
                SizedBox(
                  height: MediaQuery.sizeOf(context).height *
                      (season == IslamicSeason.ramadan ? 0.31 : 0.20),
                ),
                _Titles(season: season, still: still),
                const SizedBox(height: spaceLarge),
                _Ayah(season: season, still: still),
                const SizedBox(height: spaceXL),
                _Dismiss(season: season, still: still),
                // Clears the Eid footer's arch; on Ramadan the corners sit
                // low enough that the ordinary gap is enough.
                SizedBox(
                  height: MediaQuery.sizeOf(context).height *
                      (season == IslamicSeason.ramadan ? 0.04 : 0.20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Titles extends StatelessWidget {
  final IslamicSeason season;
  final bool still;

  const _Titles({required this.season, required this.still});

  /// ⚠️ TWO WORDS ON TWO LINES, AT TWO SIZES — THE REFERENCES' OWN TREATMENT.
  /// Both set the first word large and letterspaced with the second smaller and
  /// wider-tracked beneath it. That scale contrast IS the typography here:
  /// there is no third weight and no italic, because the page already carries
  /// ornament and `TASTE/Typography.md` asks the type to do the work rather
  /// than be decorated.
  (String, String) get _words => switch (season) {
        IslamicSeason.ramadan => ('RAMADAN', 'MUBARAK'),
        _ => ('EID', 'MUBARAK'),
      };

  @override
  Widget build(BuildContext context) {
    // Reduced motion keeps the sequence and drops the travel: things still
    // arrive in order, they simply fade rather than rise.
    final rise = still ? 0.0 : 16.0;
    final (big, small) = _words;

    return Column(
      children: [
        Text(
          big,
          textAlign: TextAlign.center,
          style: AppTextStyles.displayLarge.copyWith(
            fontFamily: 'PlayfairDisplay',
            color: context.textPrimary,
            fontSize: 40,
            height: 1.0,
            letterSpacing: 3,
          ),
        )
            .animate()
            .fadeIn(delay: 1500.ms, duration: 700.ms)
            .moveY(begin: rise, end: 0, curve: Curves.easeOutCubic),

        const SizedBox(height: 8),

        Text(
          small,
          textAlign: TextAlign.center,
          style: AppTextStyles.headlineMedium.copyWith(
            color: context.accent,
            fontSize: 19,
            letterSpacing: 9,
          ),
        )
            .animate()
            .fadeIn(delay: 1700.ms, duration: 700.ms)
            .moveY(begin: rise * 0.7, end: 0, curve: Curves.easeOutCubic),
      ],
    );
  }
}

/// The verse, in Arabic and Urdu, with its citation.
///
/// ── ⚠️ HARDCODED, AND THAT IS THE OWNER'S INSTRUCTION ─────────────────────
/// "You can hard code these into the cards themselves because they are timed
/// events. They come and go, so we don't really have to worry about it."
///
/// ── ⚠️ THE TEXT IS THE OWNER'S, NOT MINE ──────────────────────────────────
/// Every verse, translation and citation below was supplied by him verbatim.
/// Scripture is not copy to be written, paraphrased, or lifted from another
/// app's greeting card. If one of these ever needs to change it changes
/// because he says so — never because somebody was tidying.
class _Ayah extends StatelessWidget {
  final IslamicSeason season;
  final bool still;

  const _Ayah({required this.season, required this.still});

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
    final rise = still ? 0.0 : 12.0;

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
              fontFamily: 'NotoNaskhArabic',
              // ⚠️ A FALLBACK, BECAUSE THE URDU RENDERED TOFU. Noto Naskh
              // Arabic carries no ASCII parentheses, and the owner's Eid
              // ul-Fitr and Eid ul-Adha translations both use them — they came
              // out as missing-glyph boxes mid-sentence. The text is his and
              // is not edited to suit a font; the font gets a fallback that
              // has the characters instead.
              fontFamilyFallback: const ['Inter'],
              fontSize: 18,
              height: 2.0,
              color: context.textPrimary,
            ),
          )
              .animate()
              .fadeIn(delay: 2000.ms, duration: 800.ms)
              .moveY(begin: rise, end: 0, curve: Curves.easeOutCubic),

          const SizedBox(height: spaceStandard),
          _GoldRule(still: still),
          const SizedBox(height: spaceStandard),

          Text(
            urdu,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'NotoNaskhArabic',
              fontFamilyFallback: const ['Inter'],
              fontSize: 13,
              height: 1.95,
              color: context.textSecondary,
            ),
          )
              .animate()
              .fadeIn(delay: 2300.ms, duration: 800.ms)
              .moveY(begin: rise, end: 0, curve: Curves.easeOutCubic),

          const SizedBox(height: spaceMedium),

          Text(
            cite,
            textAlign: TextAlign.center,
            style: AppTextStyles.labelSmall.copyWith(
              color: context.textMuted,
              letterSpacing: 2.2,
            ),
          ).animate().fadeIn(delay: 2600.ms, duration: 700.ms),
        ],
    );
  }
}

/// A hairline that draws itself outward from the centre — the one piece of
/// pure ornament in the type block, and it earns its place by separating the
/// Arabic from the Urdu without a word of label.
class _GoldRule extends StatelessWidget {
  final bool still;
  const _GoldRule({required this.still});

  @override
  Widget build(BuildContext context) {
    final rule =
        Container(height: 1, width: 110, color: context.accentSoft);

    if (still) return rule.animate().fadeIn(delay: 2150.ms, duration: 500.ms);

    return rule
        .animate()
        .fadeIn(delay: 2150.ms, duration: 400.ms)
        .scaleX(begin: 0, end: 1, duration: 800.ms, curve: Curves.easeOutCubic);
  }
}

class _Dismiss extends StatelessWidget {
  final IslamicSeason season;
  final bool still;

  const _Dismiss({required this.season, required this.still});

  @override
  Widget build(BuildContext context) {
    // Plain words, not "Get Started". The reference's button belongs to an
    // onboarding flow; this is a greeting, and the only thing after it is the
    // app the person was already using.
    final label = season == IslamicSeason.ramadan ? 'Begin' : 'Ameen';

    final button = TextButton(
      onPressed: () {
        AppFeedback.tap();
        Navigator.of(context).maybePop();
      },
      style: TextButton.styleFrom(
        foregroundColor: context.textPrimary,
        padding: const EdgeInsets.symmetric(horizontal: spaceXL, vertical: 13),
        side: BorderSide(color: context.accentSoft),
        shape: const StadiumBorder(),
        textStyle: AppTextStyles.labelLarge,
      ),
      child: Text(label),
    );

    // Last in, well after the reader has had the verse — a way out offered too
    // early is an invitation to skip.
    return button.animate().fadeIn(delay: 2900.ms, duration: 700.ms);
  }
}
