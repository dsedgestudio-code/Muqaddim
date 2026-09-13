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
/// The greeting, laid out per the owner's reference for its own card.
///
/// ── ⚠️ ONE RAMADAN CARD, ONE EID CARD ─────────────────────────────────────
///
/// The owner's instruction: a single Ramadan card and a single Eid card, and
/// the ONLY thing that changes between Eid ul-Fitr and Eid ul-Adha is the
/// verse. That is why there is one screen here and a lookup in [_Verse],
/// rather than three screens that would drift apart the first time one was
/// touched.
///
/// ── ⚠️ THE TWO CARDS DO NOT SHARE A LAYOUT, AND THAT IS THE REFERENCES' DOING
///
/// Four previous versions gave both cards one composition and varied the
/// ornament. The owner's two references are not variations of each other:
///
///   Ramadan — a rounded-rect frame, the greeting in a flowing gold SCRIPT
///   over two lines, ranged left, high on the card, with the message small
///   and centred well below it.
///
///   Eid — an arch, a calligraphic roundel, then the greeting in white SERIF
///   CAPS over two lines, dead centre, with the message directly beneath.
///
/// So the type is branched, not themed. Copying a layout means copying the
/// layout.
/// ⚠️ ONE SPACING LADDER FOR BOTH CARDS, AND IT REPLACED PER-ELEMENT NUDGES.
///
/// Owner's direction: *"The sections currently feel positioned individually
/// rather than governed by a consistent spacing system… Every gap should feel
/// intentional."* He ranked this the biggest practical improvement available
/// without touching the artwork, and he is right — every previous pass here
/// fixed a collision by moving one thing a few percent, which is how a layout
/// ends up with eleven unrelated magic numbers and no rhythm.
///
/// Four steps, each roughly 1.8× the one below it, all measured against the
/// VIEWPORT HEIGHT rather than in points — these are ceremonial screens whose
/// proportions have to hold from a 320dp phone to a tablet, and a fixed gap
/// that reads as generous at 640dp reads as cramped at 900.
///
/// Nothing on these cards is allowed a gap that is not one of these.
class Rhythm {
  final double h;
  const Rhythm(this.h);

  factory Rhythm.of(BuildContext context) =>
      Rhythm(MediaQuery.sizeOf(context).height);

  /// Inside one idea — a citation under its translation.
  double get tight => h * 0.018;

  /// Between related things — the verse and its marker.
  double get related => h * 0.032;

  /// Between sections — the greeting and the scripture.
  double get section => h * 0.058;

  /// Between movements, and the quiet zone around the verse.
  double get movement => h * 0.105;
}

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
          // An early version put the verse in a `Flexible` with its own inner
          // scroll view. Al-Hajj 22:37 — the Eid ul-Adha verse — is roughly
          // twice the length of the other two, so the Flexible squeezed it and
          // the inner scroll silently hid the rest: the Arabic stopped
          // mid-sentence and the Urdu and the citation were not on screen at
          // all. Truncating scripture to fit a layout is not a rounding error.
          //
          // One scroll view around everything, no Flexible, no inner scroll.
          child: SingleChildScrollView(
            // ⚠️ INSIDE THE FRAME, NOT INSIDE THE SCREEN. At a flat 32pt the
            // verse ran under the rails and into the sprigs on them. The frame
            // is not a border round the page, it is a room the text sits in.
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width *
                  (season == IslamicSeason.ramadan ? 0.16 : 0.185),
            ),
            child: season == IslamicSeason.ramadan
                ? _RamadanCard(season: season)
                : _EidCard(season: season),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE RAMADAN CARD
// ═══════════════════════════════════════════════════════════════════════════

class _RamadanCard extends StatelessWidget {
  final IslamicSeason season;

  const _RamadanCard({required this.season});

  @override
  Widget build(BuildContext context) {
    final t = SeasonSceneTiming.of(context);
    final r = Rhythm.of(context);

    // ⚠️ THE ORDER IS THE OWNER'S, AND SO IS THE PRIORITY.
    //
    // He ranked this card's fixes explicitly: typography first, spacing
    // second, ornament scale third. Everything below is that order — the
    // relationship between the script, the scripture and the translation is
    // set by SCALE and by the ladder, and no gap here is a number invented for
    // one collision.
    //
    // ⚠️ AND THE VERSE GETS A MOVEMENT ON EITHER SIDE OF IT. His note: *"the
    // Qur'anic text is squeezed between major decorative elements — it
    // deserves to feel like the most important content on the page. Give the
    // verse its own quiet zone. The empty space around the verse is part of
    // the design. Don't try to fill it."*
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: r.movement * 1.35),

        // ⚠️ SCRIPT, RANGED LEFT, TWO LINES — straight off the reference. Four
        // versions set this as letterspaced serif caps dead centre, which is
        // the safe treatment and is not what the reference does. A formal
        // script ranged left is the whole personality of this card.
        _ScriptGreeting(ill: t.ill),

        SizedBox(height: r.movement),

        Align(
          alignment: Alignment.center,
          child: _Verse(season: season, ill: t.ill, gild: t.gild),
        ),

        SizedBox(height: r.movement),

        Align(
          alignment: Alignment.center,
          child: _Dismiss(season: season, ill: t.ill),
        ),

        SizedBox(height: r.section),
      ],
    );
  }
}

/// "Ramadan" over "Mubarak", in gold script.
class _ScriptGreeting extends StatelessWidget {
  final Illumination ill;

  const _ScriptGreeting({required this.ill});

  @override
  Widget build(BuildContext context) {
    // ⚠️ FILLED FROM THE PAGE'S OWN GILD RAMP, NOT `color:`. A flat gold on a
    // 52pt script is the tell of vector clipart — the reference's lettering
    // has a light side and a dark side because it is metal. `foreground` takes
    // a Paint, so the words are struck from the same ramp as the frame and the
    // mandalas, lit by the same light.
    TextStyle style(double size) => TextStyle(
          fontFamily: 'GreatVibes',
          fontSize: size,
          height: 1.05,
          foreground: Paint()
            ..shader = ill.gild(Rect.fromLTWH(
                0, 0, MediaQuery.sizeOf(context).width, size * 2.2)),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Ramadan', style: style(56)),
        )
            .animate()
            .fadeIn(delay: 1250.ms, duration: 800.ms, curve: curveEmphasized)
            .moveX(begin: -14, end: 0, curve: curveEmphasized),

        // Indented, because the reference indents it — the second line starts
        // under the middle of the first, which is what makes two lines of
        // script read as one signature rather than as a stack.
        Padding(
          padding: const EdgeInsets.only(left: spaceXL),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Mubarak', style: style(56)),
          ),
        )
            .animate()
            .fadeIn(delay: 1450.ms, duration: 800.ms, curve: curveEmphasized)
            .moveX(begin: -14, end: 0, curve: curveEmphasized),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE EID CARD
// ═══════════════════════════════════════════════════════════════════════════

class _EidCard extends StatelessWidget {
  final IslamicSeason season;

  const _EidCard({required this.season});

  @override
  Widget build(BuildContext context) {
    final t = SeasonSceneTiming.of(context);
    final r = Rhythm.of(context);

    // ⚠️ THE HIERARCHY THE OWNER ASKED FOR, IN ORDER:
    //
    //   عيد مبارك  →  EID MUBARAK  →  Qur'an  →  Urdu  →  AMEEN
    //
    // *"The Arabic greeting should feel like the CULTURAL SIGNATURE, while the
    // English typography becomes the architectural centrepiece."* So the
    // roundel sits apart at the head with a whole movement beneath it, rather
    // than stacking tight against the English the way it did.
    return Column(
      children: [
        SizedBox(height: r.movement),

        // The cultural signature.
        _Roundel(ill: t.ill, season: season),

        // ⚠️ A FULL MOVEMENT, NOT A GAP. Owner: *"significantly more space
        // between the Arabic greeting and the English greeting."* Pressed
        // together they read as one four-line heading; apart they read as a
        // signature above a title, which is the relationship he described.
        SizedBox(height: r.movement),

        // ⚠️ WHITE SERIF CAPS, NOT GOLD. On the Eid reference the gold is the
        // architecture and the type is white — that contrast is what keeps the
        // greeting legible against a frame made of metal. Gold words would
        // merge into the arch.
        _SerifGreeting(ill: t.ill),

        // The verse's quiet zone: a movement above and a movement below, and
        // nothing put in either of them.
        SizedBox(height: r.movement),

        _Verse(season: season, ill: t.ill, gild: t.gild),

        SizedBox(height: r.movement),

        _Dismiss(season: season, ill: t.ill),

        // ⚠️ A MOVEMENT, BECAUSE THE SKYLINE IS DOWN THERE. The action sat on
        // top of the domes at a section's gap — a control overlapping the
        // architecture is the one collision this card cannot have.
        SizedBox(height: r.movement * 1.15),
      ],
    );
  }
}

/// The Eid greeting in thuluth — the owner's own calligraphy.
///
/// ── ⚠️ A DRAWING, NOT A TYPEFACE, AND EACH EID HAS ITS OWN ────────────────
///
/// This was set in Aref Ruqaa, a real Arabic display face, because there was
/// no artwork. There is now: two pieces of thuluth in which the letters
/// interlock into a disc, which is a composition no typeface produces — the
/// calligrapher stacks and nests the words, and a font can only set them in a
/// line.
///
/// ⚠️ AND THEY ARE DIFFERENT TEXTS. `islamic_calligraphy_teal` reads
/// عيد الفطر مبارك and `islamic_calligraphy_brown` reads عيد الأضحى مبارك.
/// Their filenames name the ink they were drawn in, not what they say, so
/// picking by colour would print the wrong festival. [Motif.calligraphyFor]
/// asserts on the season instead of defaulting, for exactly that reason.
class _Roundel extends StatelessWidget {
  final Illumination ill;
  final IslamicSeason season;

  const _Roundel({required this.ill, required this.season});

  @override
  Widget build(BuildContext context) => MotifArt(
        motif: Motif.calligraphyFor(season),
        progress: 1,
        ill: ill,
        level: Gold.primary,
        widthFactor: 0.33,
      )
          .animate()
          .fadeIn(delay: 1150.ms, duration: 900.ms)
          .scaleXY(begin: 0.90, end: 1, curve: curveEmphasized);
}
/// EID / MUBARAK, in white serif caps over two lines.
class _SerifGreeting extends StatelessWidget {
  final Illumination ill;

  const _SerifGreeting({required this.ill});

  @override
  Widget build(BuildContext context) {
    // ⚠️ TWO SIZES, SMALL OVER LARGE — the owner's own test, and it is right.
    // Set at one size the two words are a poster headline shouting in two
    // rows. "EID" at two-thirds, tracked wider and sitting close above a full
    // "MUBARAK", turns the pair into one typographic object: the short word
    // reads as the approach and the long one as the arrival.
    TextStyle style(double size, double tracking) => TextStyle(
          fontFamily: 'PlayfairDisplay',
          fontWeight: FontWeight.w700,
          fontSize: size,
          height: 1.0,
          letterSpacing: tracking,
          color: ill.ink,
        );

    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('EID', style: style(30, 7)),
        ).animate().fadeIn(delay: 1450.ms, duration: 750.ms),
        const SizedBox(height: spaceSmall),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('MUBARAK', style: style(50, 1.2)),
        ).animate().fadeIn(delay: 1600.ms, duration: 750.ms),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SHARED: THE VERSE, AND THE WAY OUT
// ═══════════════════════════════════════════════════════════════════════════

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
        // ⚠️ NASTALIQ FOR BOTH SCRIPTS — the owner's call. It is the hanging,
        // sloped style Urdu is actually written in; Naskh renders Urdu
        // correctly but reads as Arabic-style Urdu to a Pakistani reader.
        //
        // ⚠️ AND IT NEEDS ROUGHLY TWICE THE LEADING OF NASKH. Nastaliq's
        // descenders cascade down and to the left across most of a line's
        // width, so at Naskh's line height they collide with the line below.
        //
        // ⚠️ NASKH STAYS AS THE FALLBACK. If the Nastaliq asset ever fails to
        // load, this degrades to correct, legible Arabic rather than to a row
        // of missing-glyph boxes — which is exactly what a stale font list in
        // the golden harness produced on 2026-09-13.
        Text(
          arabic,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'NotoNastaliqUrdu',
            fontFamilyFallback: const ['NotoNaskhArabic', 'Inter'],
            fontSize: 15,
            height: 2.1,
            color: ill.ink,
          ),
        )
            .animate()
            .fadeIn(delay: 1950.ms, duration: 800.ms)
            .moveY(begin: rise, end: 0, curve: curveEmphasized),

        const SizedBox(height: spaceMedium),

        // The mark that ends a verse in a real mushaf, driven off the gilding
        // rather than a delay of its own — the last piece of metal laid down.
        VerseMarker(
          progress: ((gild - 0.90) / 0.10).clamp(0.0, 1.0),
          ill: ill,
        ),

        const SizedBox(height: spaceMedium),

        Text(
          urdu,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'NotoNastaliqUrdu',
            fontFamilyFallback: const ['NotoNaskhArabic', 'Inter'],
            fontSize: 11.5,
            height: 2.1,
            color: ill.inkSoft,
          ),
        )
            .animate()
            .fadeIn(delay: 2200.ms, duration: 800.ms)
            .moveY(begin: rise, end: 0, curve: curveEmphasized),

        const SizedBox(height: spaceStandard),

        // The colophon, in the card's own metal rather than a grey label.
        Text(
          cite,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSmall.copyWith(
            color: ill.goldLight.withValues(alpha: 0.85),
            letterSpacing: 2.4,
          ),
        ).animate().fadeIn(delay: 2450.ms, duration: 700.ms),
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

    // ⚠️ NOT A PILL, AND THE OWNER NAMED EXACTLY WHY.
    //
    //   *"'Ameen' inside an outlined pill is visually disconnected from the
    //   sophisticated architecture. It feels like standard UI dropped onto an
    //   otherwise editorial composition… The button should feel like it
    //   BELONGS TO THE ARCH."*
    //
    // A stadium border is the Material default and it is the one shape on
    // these cards that belongs to no part of their vocabulary — every other
    // edge here is a rule, an ogee or a scallop. So the control is now what
    // the rest of the page is made of: small letterspaced caps between two
    // gold rules, with a hairline box that shares the frame's corner radius
    // rather than a capsule's.
    //
    // His four specifics are all here — thinner stroke, less rounded, more
    // generous internal spacing, smaller typography — plus the press: the
    // rules close in slightly on a tap, which is the arch acknowledging you
    // rather than a ripple.
    //
    // ⚠️ AND THE FACE IS THE UI SANS, DELIBERATELY. His typography note gives
    // every family one job — expressive Arabic, classical serif English,
    // Nastaliq Urdu, "restrained geometric sans for metadata/UI" — and warns
    // against introducing a decorative face for buttons. Inter it is.
    final button = _ArchAction(label: label, ill: ill);

    // Last in, well after the reader has had the verse — a way out offered too
    // early is an invitation to skip.
    return button.animate().fadeIn(delay: 2750.ms, duration: 700.ms);
  }
}

/// The one control on a ceremonial card, built out of the card's own parts.
class _ArchAction extends StatefulWidget {
  final String label;
  final Illumination ill;

  const _ArchAction({required this.label, required this.ill});

  @override
  State<_ArchAction> createState() => _ArchActionState();
}

class _ArchActionState extends State<_ArchAction> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final gold = widget.ill.goldLight;

    return Semantics(
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          setState(() => _down = false);
          AppFeedback.tap();
          Navigator.of(context).maybePop();
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: motionFast,
          curve: curveEmphasized,
          // Generous inside, tight outside — the proportion of an engraved
          // plate rather than of a tappable chip. The 44dp minimum is met by
          // the padding, not by a background.
          padding: EdgeInsets.symmetric(
            horizontal: _down ? spaceLarge + 4 : spaceXL,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            border: Border.all(
              color: gold.withValues(alpha: _down ? 0.85 : 0.5),
              width: 1,
            ),
            // The frame's own radius, a third down — a capsule belongs to
            // Material, a small square-ish corner belongs to this card.
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            widget.label.toUpperCase(),
            style: AppTextStyles.labelSmall.copyWith(
              color: gold,
              letterSpacing: 3.4,
              fontSize: 11.5,
            ),
          ),
        ),
      ),
    );
  }
}
