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

  /// ⚠️ THE LADDER COMPRESSES WHEN THE CONTENT IS LONG, AND THIS FIXED A CARD
  /// THAT SHIPPED WITH NO WAY OFF IT.
  ///
  /// Al-Hajj 22:37 — the Eid ul-Adha verse — is roughly twice the length of
  /// the other two. At the same four gaps that suit a short verse, the Adha
  /// card ran past the bottom of the viewport and its AMEEN went below the
  /// fold: a ceremonial screen whose only action you had to know to scroll for.
  ///
  /// The alternative was shrinking the scripture, which this file refused once
  /// already and refuses again. So the RHYTHM yields instead of the text: one
  /// scale, applied to every step at once, so the proportions between them
  /// survive even as the whole ladder tightens.
  final double scale;

  const Rhythm(this.h, {this.scale = 1});

  factory Rhythm.of(BuildContext context, {double scale = 1}) =>
      Rhythm(MediaQuery.sizeOf(context).height, scale: scale);

  /// Inside one idea — a citation under its translation.
  double get tight => h * 0.018 * scale;

  /// Between related things — the verse and its marker.
  double get related => h * 0.032 * scale;

  /// Between sections — the greeting and the scripture.
  double get section => h * 0.058 * scale;

  /// Between movements, and the quiet zone around the verse.
  double get movement => h * 0.105 * scale;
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
            // ⚠️ THE EID MEASURE WAS TOO NARROW, AND THAT WAS THE LAYOUT BUG.
            //
            // At 18.5% a side the text column was 50pt narrower than the
            // Ramadan card's, so the same verse broke into more lines, the
            // block grew taller, and the action was pushed toward the fold —
            // on Adha, past it. The cure looked like a spacing problem and was
            // a MEASURE problem.
            //
            // The arch's jamb stands at 7.5% plus its moulding, so 13.5%
            // clears the architecture with room to spare and gives both cards
            // a column of the same generosity.
            // ⚠️ ONE MEASURE FOR BOTH CARDS. The Eid column was set narrower
            // than Ramadan's, then wider, then narrower again, each time to
            // fix a symptom. The owner's instruction settles it: follow the
            // Ramadan card. Same column, same generosity; the arch's jamb
            // stands well inside it.
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width * 0.16,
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

        // ⚠️ A PLAIN RULE, NOT THE ROSETTE — AND THAT IS DELIBERATE.
        //
        // The proposal was to put the ──── ◉ ──── marker here to bridge the
        // greeting and the scripture. His own note argues against it: "a
        // repeated motif becomes premium when it is rare and consistent". Two
        // rosettes on one card is neither.
        //
        // So this is the same family one rank down — the rule without the
        // mark. It ties the blocks together, and the rosette stays the single
        // thing on the page that closes a verse, which is the job it has in a
        // mushaf.
        SizedBox(height: r.related),
        _ScriptRule(ill: t.ill),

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

    // ⚠️ IT IS WRITTEN, LEFT TO RIGHT, AT THE SPEED A HAND WRITES.
    //
    // The Eid card's calligraphy already strokes on, because somebody drew it
    // with a pen and the order is part of what it is. A formal English script
    // is the same claim — GreatVibes is a copperplate hand, and copperplate
    // that FADES IN is a picture of handwriting rather than handwriting.
    //
    // A clip opening from the LEFT is the whole technique, and the direction
    // is the point: Latin runs left to right, so the word appears the way it
    // would be written. The Eid roundel opens from the right for exactly the
    // same reason in the other script.
    //
    // ⚠️ AND THE TWO LINES DO NOT OVERLAP. "Mubarak" starts only once
    // "Ramadan" has finished, because a hand writes one word and then the
    // next — two words growing at once is a wipe effect, not a pen.
    Widget write(Widget child, int delay, int duration) {
      if (context.reducedMotion) {
        return child.animate().fadeIn(delay: delay.ms, duration: 600.ms);
      }
      return child
          .animate()
          .custom(
            delay: delay.ms,
            duration: duration.ms,
            curve: Curves.easeInOutCubic,
            builder: (context, value, child) => ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: value.clamp(0.001, 1.0),
                child: child,
              ),
            ),
          )
          .fadeIn(delay: delay.ms, duration: 220.ms);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        write(
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Ramadan', style: style(56)),
          ),
          1150,
          850,
        ),

        // Indented, because the reference indents it — the second line starts
        // under the middle of the first, which is what makes two lines of
        // script read as one signature rather than as a stack.
        write(
          Padding(
            padding: const EdgeInsets.only(left: spaceXL),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Mubarak', style: style(56)),
            ),
          ),
          1900,
          850,
        ),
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

    // Adha carries the long verse, so its INTERNAL gaps tighten.
    final r = Rhythm.of(context,
        scale: season == IslamicSeason.eidUlAdha ? 0.62 : 1.0);

    // ⚠️ THE OPENING GAP DOES NOT COMPRESS, AND THAT WAS THE WHOLE BUG.
    //
    // Scaling every step at once pulled the TOP spacer in with the rest, so
    // the Adha card began higher than the Fitr card and left its slack at the
    // bottom — the content read as lifted up the page for no reason anybody
    // could see. The compression is only needed BETWEEN elements; where the
    // block starts is a fixed decision both cards should share.
    final top = Rhythm.of(context);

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
        // ⚠️ THE LADDER IS THE RAMADAN CARD'S, ADJUSTED FOR ONE EXTRA BLOCK.
        //
        // Eid carries a signature AND a title where Ramadan carries only a
        // script, so running the identical gaps overflowed the page. The steps
        // keep their proportions to one another — which is what makes a rhythm
        // a rhythm — and the two that bracket the extra block come down a
        // notch, rather than every gap being renegotiated one at a time.
        // ⚠️ THIS IS THE RAMADAN CARD'S LADDER, NOT A NEW ONE.
        //
        // Owner: *"follow the composition in the Ramadan greeting card, that's
        // all you need to do."* So the steps are that card's, in its order —
        // an opening movement, the greeting, a movement of void, the verse, a
        // movement of void, the action. The only addition is one step between
        // the signature and the title, because Eid carries two blocks of
        // greeting where Ramadan carries one.
        //
        // ⚠️ AND THE GREETING STAYS CENTRED. Asked directly: proportions only,
        // not the left ranging. An arch is symmetrical about its own axis, and
        // ranging type left inside one fights the architecture holding it.
        SizedBox(height: top.movement),

        // The cultural signature.
        _Roundel(ill: t.ill, season: season),

        // ⚠️ A SECTION, WHICH IS THE COMPROMISE BETWEEN TWO OF HIS NOTES.
        //
        // He asked for "significantly more space between the Arabic greeting
        // and the English greeting" — pressed together they read as one
        // four-line heading. He then asked for Ramadan's composition, where
        // the two lines of script are ONE block with a single void beneath.
        //
        // A section is more than the gap inside a block and less than the void
        // that follows it: the signature and the title read as two things, and
        // the pair still reads as one movement against the silence below.
        SizedBox(height: r.section),

        // ⚠️ WHITE SERIF CAPS, NOT GOLD. On the Eid reference the gold is the
        // architecture and the type is white — that contrast is what keeps the
        // greeting legible against a frame made of metal. Gold words would
        // merge into the arch.
        _SerifGreeting(ill: t.ill),

        // The verse's quiet zone: the same step above and below, and nothing
        // put in either of them.
        SizedBox(height: r.movement),

        _Verse(season: season, ill: t.ill, gild: t.gild),

        SizedBox(height: r.movement),

        _Dismiss(season: season, ill: t.ill),

        // Clear of the horizon at the foot — a control overlapping the
        // architecture is the one collision this card cannot have.
        SizedBox(height: r.section * 1.4),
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
  Widget build(BuildContext context) {
    final art = MotifArt(
      motif: Motif.calligraphyFor(season),
      progress: 1,
      ill: ill,
      level: Gold.primary,
      widthFactor: 0.27,
    );

    // ⚠️ IT IS WRITTEN, NOT FADED IN, AND THE DIRECTION MATTERS.
    //
    // A fade is what every other element on this page does, and on a piece of
    // CALLIGRAPHY it throws away the one thing separating calligraphy from a
    // logo: somebody drew it, in an order, with a pen. A right-to-left wipe is
    // that order — the reader watches the words appear the way the
    // calligrapher laid them down.
    //
    // Alignment.centerRight is the whole of it: the clip opens from the RIGHT
    // edge, which is where Arabic starts. Opening from the left would run the
    // hand backwards, and anybody who reads Arabic would see it immediately.
    if (context.reducedMotion) {
      return art.animate().fadeIn(delay: 1150.ms, duration: 600.ms);
    }

    return art
        .animate()
        .custom(
          delay: 1150.ms,
          duration: 1100.ms,
          curve: Curves.easeInOutCubic,
          builder: (context, value, child) => ClipRect(
            child: Align(
              alignment: Alignment.centerRight,
              widthFactor: value.clamp(0.001, 1.0),
              child: child,
            ),
          ),
        )
        .fadeIn(delay: 1150.ms, duration: 300.ms);
  }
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
    // ⚠️ SMALLER, TO RAMADAN'S WEIGHT RATHER THAN TO A POSTER'S.
    //
    // At 30/50 these two words spanned nearly the full column and carried more
    // ink than anything else on the card — which is what made the screen read
    // as a promotional poster rather than as a page. The Ramadan script at
    // 56pt has a small x-height and occupies about a tenth of the card's
    // height; 24/40 puts this block at the same mass.
    //
    // The scale STEP between the two words is kept: short word small and
    // tracked wide, long word large and tight, so the pair still reads as one
    // typographic object rather than as two rows.
    TextStyle style(double size, double tracking) => TextStyle(
          fontFamily: 'PlayfairDisplay',
          fontWeight: FontWeight.w700,
          fontSize: size,
          height: 1.0,
          letterSpacing: tracking,
          color: ill.ink,
        );

    // ⚠️ EACH WORD RISES OUT FROM BEHIND ITS OWN TOP EDGE.
    //
    // Wrapped in a ClipRect and slid up from below, a word appears to come
    // THROUGH the architecture rather than to materialise in front of it —
    // the one thing a card built out of an arch can do that a poster cannot.
    // A plain fade puts the type on a layer above the building; this puts it
    // inside.
    //
    // ⚠️ AND THE CLIP IS WHY A SLIDE ALONE IS NOT ENOUGH. Without it the word
    // travels up out of empty space, which reads as a list item animating in.
    // The mask is the effect; the travel is only how it gets there.
    Widget rise(Widget child, int delay) {
      if (context.reducedMotion) {
        return child.animate().fadeIn(delay: delay.ms, duration: 600.ms);
      }
      return ClipRect(
        child: child
            .animate()
            .slideY(
              delay: delay.ms,
              begin: 1.0,
              end: 0,
              duration: 900.ms,
              curve: curveEmphasized,
            )
            .fadeIn(delay: delay.ms, duration: 420.ms),
      );
    }

    return Column(
      children: [
        rise(
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('EID', style: style(24, 6)),
          ),
          1750,
        ),
        const SizedBox(height: spaceSmall),
        rise(
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('MUBARAK', style: style(40, 1.0)),
          ),
          1900,
        ),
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
            .fadeIn(delay: 2350.ms, duration: 800.ms)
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
            .fadeIn(delay: 2600.ms, duration: 800.ms)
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
        ).animate().fadeIn(delay: 2850.ms, duration: 700.ms),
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
    // ⚠️ ONE WORD, BOTH CARDS, AND IT IS THE PLAIN ONE.
    //
    // This said "Begin" on Ramadan and "Ameen" at Eid — each chosen to sound
    // like the occasion. The owner's correction: it is a CONTINUE button and
    // it should say so. He is right, and the reason is that neither word names
    // the action. "Ameen" is an assent to a prayer, so a control labelled with
    // it asks the reader to affirm the verse in order to leave the screen —
    // which is a thing this app has no business asking. "Begin" implies
    // something starts here; nothing does. What is on the other side of this
    // tap is the app they were already in.
    //
    // A ceremonial screen earns its ceremony from the page, not from dressing
    // up its only control.
    const label = 'Continue';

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
    return button.animate().fadeIn(delay: 2980.ms, duration: 700.ms);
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
            // ⚠️ IT HAS A FIELD NOW, AND THAT IS THE FIX FOR "I CAN'T SEE IT".
            //
            // A hairline box at half alpha over an ornamented ground is
            // camouflage: the frame's own rules, the damask and the watermark
            // are all gold at similar weights, so the one thing on the page a
            // person must FIND looked like more decoration. Restraint is
            // right for ornament and wrong for a control.
            //
            // A faint wash inside the plate separates it from the ground
            // without making it a Material button — it reads as an engraved
            // panel, which is the vocabulary this card is already built in.
            color: gold.withValues(alpha: _down ? 0.16 : 0.09),
            border: Border.all(
              color: gold.withValues(alpha: _down ? 1.0 : 0.8),
              width: 1.2,
            ),
            // The frame's own radius, a third down — a capsule belongs to
            // Material, a small square-ish corner belongs to this card.
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            widget.label.toUpperCase(),
            style: AppTextStyles.labelSmall.copyWith(
              color: gold,
              // ⚠️ LESS TRACKING, MORE SIZE. At 11.5pt on 3.4 of letterspacing
              // the word was a thin scatter of characters rather than a label
              // — wide tracking reads as elegant on a heading and as faint on
              // anything small.
              letterSpacing: 2.2,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// The hairline between the greeting and the scripture on the Ramadan card.
///
/// Ranged left under the script rather than centred, because the script is,
/// and it opens from that end as the last stroke of the signature.
class _ScriptRule extends StatelessWidget {
  final Illumination ill;

  const _ScriptRule({required this.ill});

  @override
  Widget build(BuildContext context) {
    final rule = Container(
      height: 1,
      width: 96,
      color: ill.goldLight.withValues(alpha: 0.55),
    );

    if (context.reducedMotion) {
      return rule.animate().fadeIn(delay: 2800.ms, duration: 400.ms);
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: rule
          .animate()
          .fadeIn(delay: 2800.ms, duration: 220.ms)
          .scaleX(
            begin: 0,
            end: 1,
            alignment: Alignment.centerLeft,
            duration: 480.ms,
            curve: curveEmphasized,
          ),
    );
  }
}
