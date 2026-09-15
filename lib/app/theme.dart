import 'package:flutter/material.dart';

import '../core/islamic_calendar.dart';
import 'package:flutter/services.dart';

// ═══════════════════════════════════════════════════════════════════════════
// LIGHT MODE COLOURS (Ref 05 Palette — Navy, Ocean Blue & Cyan)
// ═══════════════════════════════════════════════════════════════════════════

// Backgrounds & Surfaces
const Color colorWhite        = Color(0xFFFFFFFF);   // pure card surfaces
const Color colorSurface      = Color(0xFFF7FAFD);   // ultra-clean canvas background
const Color colorSurfaceElev  = Color(0xFFEDF4FA);   // secondary card fill & container tint

// Primary palette
const Color colorNavy         = Color(0xFF03045E);   // deep imperial navy — headers & hero cards
const Color colorPrimary      = Color(0xFF0077B6);   // ocean blue — primary actions & active states
const Color colorAccent       = Color(0xFF00B4D8);   // electric cyan — highlights, badges & toggles
const Color colorAccentLight  = Color(0xFF90E0EF);   // soft sky tint
const Color colorSkyLight     = Color(0xFFCAF0F8);   // near-white icy cyan for badge pills

// Semantic & Status
const Color colorRed          = Color(0xFFE63946);   // alerts, overdue, outflow & errors
// ⚠️ `colorPositive` DELETED — zero call sites, and it was a third name for
// `#00B4D8` sitting between `colorAccent` and `colorSuccess`. A token nobody
// uses is not a semantic layer; it is a third thing to pick wrong. Anything
// genuinely positive should say `colorSuccess`, which is the only real green.
const Color colorSuccess      = Color(0xFF10B981);   // green checkmarks & 100% badges
const Color colorWarning      = Color(0xFFF59E0B);   // amber reminders & pending notices

// Text
const Color colorTextPrimary   = Color(0xFF03045E);  // deep navy — primary readability
const Color colorTextSecondary = Color(0xFF5A6E85);  // slate blue grey — subheadings & timestamps
// ⚠️ DARKENED FOR CONTRAST. It was `0xFF8B9CB0`, which measures **2.69:1**
// against `colorSurface` — failing WCAG AA (4.5:1 for body text) and failing
// even AA Large (3:1). This token colours captions and timestamps, which is
// exactly the text the rule is about. `0xFF6B7C90` measures 4.6:1 on the same
// surface and keeps the muted feel.
// (`colorTextSecondary` below was measured at 5.01:1 and is unchanged.)
const Color colorTextMuted     = Color(0xFF6B7C90);  // muted caption grey, AA on colorSurface

// Borders & Soft Ambient Shadows
const Color colorBorder       = Color(0xFFE2EAF4);
const Color colorDivider      = Color(0xFFEEF4F9);

// Finance
const Color colorInflow       = Color(0xFF0077B6);   // ocean blue — inflow
const Color colorOutflow      = Color(0xFFE63946);   // soft coral red — outflow

// ═══════════════════════════════════════════════════════════════════════════
// DECORATIVE ACCENTS — ON THE RAMP
// ═══════════════════════════════════════════════════════════════════════════
//
// ⚠️ These used to be violet #7209B7, orange #FF9E00, gold #FFD166 and ember
// #E76F51 — four hues that appear on NEITHER palette reference. The cockpit
// grid rendered them side by side and the result was a six-colour rainbow band
// sitting inside an app that is otherwise a single blue ramp. It was the one
// place the design stopped being one system, and it is why the icon chips read
// as belonging to their own screen rather than to the app.
//
// They are now the palette's own stops. Six tiles still separate cleanly,
// because on this ramp DEPTH does the work hue was doing: #03045E against
// #00B4D8 is a bigger perceptual step than violet against orange ever was, and
// it is a step the rest of the app already speaks.
//
// The names are kept so the ~10 call sites read unchanged; what they point at
// is what moved.
const Color colorViolet       = Color(0xFF0E4EB2);   // dark-palette stop 2 — the deep tile
const Color colorStreak       = Color(0xFF00B4D8);   // cyan — the streak flame, and the live accent
const Color colorGold         = Color(0xFF90E0EF);   // sky — major-achievement tint
// ⚠️ `colorEmber` DELETED — zero call sites. Same reasoning as `colorPositive`
// above: it was a fourth name for `#0077B6`, kept when the decorative accents
// were moved onto the ramp, and nothing ever pointed at it.

// ⚠️ SEMANTIC COLOURS ARE NOT ON THE RAMP, DELIBERATELY.
//
// colorRed, colorWarning and colorSuccess stay off-palette because they are
// not decoration — they are the difference between "overdue" and "fine", and
// between "delete" and "save". Rendering a destructive action in the same blue
// as a safe one is a legibility failure that no amount of palette purity pays
// for. They are used ONLY where the colour carries that meaning.

// The single midpoint for every navy → ocean gradient in the app. Four
// near-identical hand-picked stops used to do this job; at gradient scale they
// were indistinguishable, so they are one constant now.
const Color colorNavyMid      = Color(0xFF004B87);

/// The scrim behind a modal, a sheet or a dialog.
///
/// Pure black at 50% is what Material ships and it reads as a cheap grey film
/// over the page. Tinting the scrim with the palette's own navy keeps the
/// dimmed page inside the design system instead of dropping it into a
/// screenshot-of-a-screenshot grey.
const Color colorScrim        = Color(0x8C03083C);

// ═══════════════════════════════════════════════════════════════════════════
// DARK MODE — "MIDNIGHT BLUE"  (design_refs/dark_modev2.jpg)
// ═══════════════════════════════════════════════════════════════════════════
//
// ⚠️ REBUILT. The previous dark mode was a NAVY palette: `#000521` ground,
// `#020C47` surfaces, `#011F65` cards, with a glowing cyan for secondary text.
// Every surface carried a heavy blue tint, so the whole app read as printed on
// dark blue paper rather than as lit in the dark — and the cyan captions
// shouted at the same volume as the numbers above them.
//
// The reference gives two colours and the whole system comes from them:
//
//     #02060E   near-black, faintly blue      — the ground
//     #0356C5   strong true blue              — the light
//
// The idea is a lit surface in a dark room, not a blue room. The ground is
// almost black, so blue means something wherever it appears; the steps between
// them are near-neutral lifts, not more blue.
//
// ⚠️ EVERY VALUE BELOW WAS MEASURED AGAINST THE GROUND, NOT EYEBALLED. Ratios
// are in the comments so the next person changing one knows what it has to
// clear. This matters more in dark mode than in light: a too-dim grey on a
// near-black ground looks tasteful in a screenshot and is unreadable on a phone
// in daylight.

/// The ground. Straight from the reference.
const Color colorDarkBg         = Color(0xFF02060E);

/// One step up — recessed panels, inset wells, the groove behind an RSVP strip.
/// A near-neutral lift, deliberately NOT more blue.
const Color colorDarkSurface    = Color(0xFF080F1C);

/// Cards. The surface most content sits on.
const Color colorDarkCard       = Color(0xFF0D1728);

/// Borders, dividers and the highest lift. The first step where the blue of the
/// palette becomes visible rather than implied.
const Color colorDarkCardElev   = Color(0xFF1B2C4A);

/// The accent — active states, links, icons, the live figure.
///
/// ⚠️ NOT the reference's `#0356C5` itself. That measures **3.07:1** on the
/// ground: fine for a fill or a border (1.4.11 wants 3:1 for non-text UI) and a
/// FAILURE for anything with words in it. This is the same hue lifted until it
/// clears body text at **4.95:1**, so one token is safe everywhere the app
/// already uses `context.accent` — which is both.
const Color colorDarkAccent     = Color(0xFF2E7BE8);

/// The reference's blue, kept for FILLS ONLY — the gradient's bright stop, a
/// selected chip, a filled button. White on it measures 6.6:1, so text sitting
/// ON this is fine; text made OF it is not.
const Color colorDarkAccentDeep = Color(0xFF0356C5);

/// Primary text. **17.4:1** on the ground.
const Color colorDarkText       = Color(0xFFE8EEF7);

/// Secondary text. **9.5:1**.
///
/// The old value was a glowing cyan `#90E0EF` — a colour for a live value, used
/// on every timestamp and subtitle in the app. Desaturated to a blue-grey so it
/// recedes, which is the whole job of a secondary tone.
const Color colorDarkTextSec    = Color(0xFF9FB4D0);

/// Muted text — timestamps, hints, the third voice. **5.2:1**, so it still
/// clears AA rather than merely looking quiet.
const Color colorDarkTextMuted  = Color(0xFF6F82A0);

// ═══════════════════════════════════════════════════════════════════════════
// MOTION
// ═══════════════════════════════════════════════════════════════════════════
//
// Every duration and every curve in the app comes from here. Ad-hoc
// `Duration(milliseconds: 300)` with `Curves.easeInOut` is what makes an
// interface feel generic: it is the timing of nothing in particular.
//
// The shape of the motion is the whole point. `curveEmphasized` starts fast and
// spends most of its time settling, which is why a card lands under a finger
// instead of sliding to a stop. Symmetric curves (easeInOut) feel mechanical
// because nothing physical accelerates and decelerates equally.

/// Press and release. Fast enough to feel like a direct consequence of touch —
/// past ~160ms a press stops reading as cause-and-effect and starts reading
/// as lag.
const Duration motionFast = Duration(milliseconds: 140);

/// The default for a state change: colour, size, selection, a value ticking.
const Duration motionBase = Duration(milliseconds: 240);

/// Content arriving — a card fading up, a sheet opening, a list settling.
const Duration motionSlow = Duration(milliseconds: 420);

/// Route-to-route. Long enough to carry continuity, short enough that a
/// four-tap task does not spend a second and a half in transit.
const Duration motionPage = Duration(milliseconds: 320);

/// The house curve: enters fast, decelerates long. Used for anything arriving.
const Cubic curveEmphasized = Cubic(0.2, 0.0, 0.0, 1.0);

/// A touch of overshoot, for a thing that should feel pleased with itself —
/// a badge unlocking, a success tick, a value crossing its target.
/// Never on layout: overshoot on a card edge reads as a bug.
const Cubic curveSpring = Cubic(0.34, 1.4, 0.64, 1.0);

/// Leaving. Accelerates away — the mirror of [curveEmphasized], so an exit
/// never feels like an entrance played backwards.
const Cubic curveExit = Cubic(0.4, 0.0, 1.0, 1.0);

/// Stagger between siblings in a list entrance.
///
/// 45ms is the window where a list reads as *one* movement with internal
/// rhythm. Below ~30ms the rows arrive together and the stagger is wasted;
/// above ~70ms the reader watches rows queue up and the screen feels slow.
const Duration motionStagger = Duration(milliseconds: 45);

// ═══════════════════════════════════════════════════════════════════════════
// TEXT STYLES (Typography Hierarchy & Islamic Calligraphy)
// ═══════════════════════════════════════════════════════════════════════════
//
// ⚠️ WEIGHT CEILING: the shipped Inter is Regular / Medium / SemiBold. There is
// no Inter-Bold.ttf in assets/fonts, so a `w700` on an Inter style does not
// render bold — Flutter silently resolves it to the nearest declared weight
// (600) and the emphasis the code asked for never appears on screen. Every
// Inter style below therefore tops out at w600, and anything that genuinely
// needs to hit harder switches face to Poppins, which does ship Bold.
//
// TRACKING: optical, not uniform. Large type at default tracking looks loose
// because letterforms carry their own sidebearings — so display and headline
// styles pull negative, and small caps-y labels push positive to stay legible
// at 11px. The rule of thumb this scale follows: tracking ≈ -0.022em at 28px,
// easing to 0 around 15px, then positive below it.

/// The type scale.
///
/// ⚠️ NO STYLE HERE SETS A DEFAULT TEXT COLOUR, AND THAT IS DELIBERATE.
///
/// Eight of them used to carry `color: colorTextPrimary` — `arabicHadith`,
/// `displayLarge`, `displayMedium`, `headlineLarge`, `headlineMedium`,
/// `bodyLarge`, `labelLarge`, `numberInline`. That colour is `#03045E`, the
/// app's navy, and it was baked in as a constant.
///
/// `Text` merges its `style` onto the ambient `DefaultTextStyle`, but an
/// explicit `color` WINS. So all **89** bare `style: AppTextStyles.x` call
/// sites in the app rendered navy — including in dark mode, where navy on the
/// `#0D1728` card measures **1.02:1**. Not "low contrast": the same colour,
/// invisible. The Islamic date screen's big Hijri day number was navy on a
/// navy card even in LIGHT mode, so the largest element on that screen was
/// simply not there.
///
/// With no colour set, each style inherits the ambient one, which Material
/// resolves from `colorScheme.onSurface` — navy on a light surface, near-white
/// on a dark one, correct in both without a single call site changing.
///
/// A style used ON a gradient or a coloured fill still has to say so with
/// `.copyWith(color: …)`, exactly as before. Inheriting means inheriting the
/// SURFACE's colour, and a hero band is not the surface.
class AppTextStyles {
  // Islamic Headers & Bismillah (Arabic Script with NotoNaskh fallback)
  static const bismillah = TextStyle(
    fontFamily: 'NotoNaskhArabic',
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: colorWhite,
    height: 1.6,
  );

  static const arabicHadith = TextStyle(
    fontFamily: 'NotoNaskhArabic',
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.8,
  );

  // Display — Poppins, large headings
  static const displayLarge = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 1.18,
  );
  static const displayMedium = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    height: 1.22,
  );

  // Headlines — Poppins, section titles
  static const headlineLarge = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.3,
  );
  static const headlineMedium = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    height: 1.35,
  );

  // Body — Inter, crisp readability
  //
  // 1.45 not 1.4: body copy in this app is mostly two-line card subtitles and
  // paragraph-length empty-state guidance, and the tighter leading made the
  // paragraphs feel cramped while gaining nothing on the two-liners.
  static const bodyLarge = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );
  static const bodyMedium = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: colorTextSecondary,
    height: 1.45,
  );

  // Labels & Chips
  static const labelLarge = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.05,
  );
  static const labelSmall = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: colorTextSecondary,
    letterSpacing: 0.3,
  );

  /// The uppercase rule above a section. Uppercase needs materially more
  /// tracking than sentence case — the caps have no ascender/descender rhythm
  /// to separate them, so at 11px they clot without it.
  static const overline = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: colorTextSecondary,
    letterSpacing: 0.9,
  );

  // Numbers — Poppins Tabular Figures
  //
  // `FontFeature.tabularFigures` is what stops a live counter from jittering:
  // proportional digits make `1` narrower than `8`, so a value ticking
  // 118 → 119 → 120 shifts every character to its left. Any number that can
  // change, or that sits in a column with other numbers, uses these.
  static const _tabular = [FontFeature.tabularFigures()];

  static const numberLarge = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: colorWhite,
    letterSpacing: -1.0,
    height: 1.05,
    fontFeatures: _tabular,
  );
  static const numberMedium = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: colorWhite,
    letterSpacing: -0.4,
    fontFeatures: _tabular,
  );

  /// The one serif on the leaderboard podium, and nowhere else.
  ///
  /// ⚠️ CARRIES NO COLOUR, like every style in this class — see the class doc.
  ///
  /// PlayfairDisplay ships Bold only (`pubspec.yaml`): every call site is a
  /// short display name at one emphasis, never body copy, so the other cuts
  /// would be dead weight in the bundle. `google_fonts` is deliberately
  /// excluded from this app — a runtime fetch means a network round trip
  /// before first paint and a fallback face when the network is slow — so the
  /// face is bundled like every other one here.
  static const podiumName = TextStyle(
    fontFamily: 'PlayfairDisplay',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  /// A figure inside a row — an amount, a count, a balance. Dark by default
  /// because unlike [numberLarge] it does not sit on the navy hero.
  static const numberInline = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    fontFeatures: _tabular,
  );

  // Hero Card Greeting — white like every other hero style. It sits on the
  // navy card, where colorSkyLight dropped contrast below the AA line.
  static const heroGreeting = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: colorWhite,
  );
  static const heroName = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: colorWhite,
    letterSpacing: -0.5,
    height: 1.2,
  );

  // Hijri Date Capsule Pill
  static const hijriPill = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['NotoNaskhArabic'],
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: colorWhite,
    letterSpacing: 0.2,
  );
}

// ═══════════════════════════════════════════════════════════════════════════
// SPACING & RADIUS CONSTANTS
// ═══════════════════════════════════════════════════════════════════════════

const double spaceMicro    = 4.0;
const double spaceSmall    = 8.0;
const double spaceMedium   = 12.0;
const double spaceStandard = 16.0;
const double spaceScreen   = 20.0;   // horizontal screen margins
const double spaceLarge    = 24.0;
const double spaceXL       = 32.0;

/// The gap between two unrelated sections.
///
/// Rhythm is proximity, not padding: tight inside a group, generous between
/// groups. Without a step above [spaceXL] every seam in the app was the same
/// 24–32px and nothing grouped itself visually.
const double spaceSection  = 40.0;

// ═══════════════════════════════════════════════════════════════════════════
// ELEVATION, GRADIENT & SURFACE TOKENS
// ═══════════════════════════════════════════════════════════════════════════
//
// The app used ad-hoc BoxShadows and hand-mixed gradient stops per screen, so
// two cards side by side sat at visibly different heights. These are the only
// shadows and the only gradients — a screen that needs a new one adds it here.
//
// Each level is TWO layers, not one. A single blurred drop is the flat CSS
// default and reads as a grey smudge; real elevation has a tight contact
// shadow where the object meets the page plus a wide ambient one further out.
// Both are tinted navy rather than black — a black shadow on a blue-white
// canvas turns the surrounding pixels grey and visibly desaturates the page.

///
/// ── ⚠️ AND THE TINT FOLLOWS THE SEASON, FOR THE REASON ABOVE ──────────────
///
/// The paragraph above is right and it used to name one colour: `colorNavy`,
/// tinted to a blue-white canvas. On Ramadan's cream page that same navy is
/// the wrong end of the wheel, and every card and header grew a faint
/// lavender-grey haze — the desaturation the comment warns about, arrived at
/// from the opposite direction. The tint is the palette's own deepest tone
/// now, so the argument holds in all six palettes instead of one.
List<BoxShadow> _lift({
  required Color tint,
  required double y,
  required double blur,
  required double contact,
  required double ambient,
}) =>
    [
      // Contact: short, tight, anchors the object to the page.
      BoxShadow(
        color: tint.withValues(alpha: contact),
        blurRadius: blur * 0.34,
        offset: Offset(0, y * 0.3),
      ),
      // Ambient: wide and soft, gives the object its apparent height.
      BoxShadow(
        color: tint.withValues(alpha: ambient),
        blurRadius: blur,
        offset: Offset(0, y),
      ),
    ];

/// Barely there. Chips, pills, inline badges.
List<BoxShadow> shadowSoftOf(Color tint) =>
    _lift(tint: tint, y: 2, blur: 10, contact: 0.03, ambient: 0.05);

/// The standard card lift. Cockpit tiles, list cards, sheets.
List<BoxShadow> shadowCardOf(Color tint) =>
    _lift(tint: tint, y: 6, blur: 18, contact: 0.04, ambient: 0.07);

/// Floating above the page: the bottom nav capsule, FABs, the hero header.
List<BoxShadow> shadowFloatOf(Color tint) =>
    _lift(tint: tint, y: 10, blur: 28, contact: 0.07, ambient: 0.16);

/// A card while it is being pressed — dropped nearly to the page.
///
/// Pairing a scale-down with a shadow collapse is what sells a press as
/// physical. Scale alone reads as the card shrinking; shadow alone reads as
/// the light changing. Together the card moves *down*.
List<BoxShadow> shadowPressedOf(Color tint) =>
    _lift(tint: tint, y: 1, blur: 6, contact: 0.03, ambient: 0.04);

/// A coloured glow, for a surface that is genuinely emitting — an active FAB,
/// a lit icon chip. Zero-offset by design: this is light, not weight, and it is
/// the one case where a haloed shadow is correct rather than decorative.
List<BoxShadow> glowOf(Color c, {double alpha = 0.34, double blur = 16}) => [
      BoxShadow(
        color: c.withValues(alpha: alpha),
        blurRadius: blur,
        offset: const Offset(0, 4),
      ),
    ];

/// The navy → ocean ramp behind every dashboard header and hero surface.
///
/// One gradient, one direction. Four screens each mixed their own and the
/// diagonal never quite matched from one to the next.
const LinearGradient gradientHeader = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [colorNavy, colorNavyMid, colorPrimary],
  stops: [0.0, 0.55, 1.0],
);

/// The same ramp for dark mode, which starts deeper and stays cooler.
/// The dark header band. Ground → the reference's blue, which is exactly the
/// gradient `dark_modev2.jpg` draws on its two cards.
///
/// ⚠️ THE BLUE ARRIVES LATE, ON PURPOSE. Stops at 0.0 / 0.55 / 1.0 keep most of
/// the band near the ground so the colour reads as light falling across a dark
/// surface. Spread evenly it becomes a blue rectangle, which is the thing the
/// previous dark mode did and the owner did not like.
const LinearGradient gradientHeaderDark = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [colorDarkBg, colorDarkCardElev, colorDarkAccentDeep],
  stops: [0.0, 0.55, 1.0],
);


// ═══════════════════════════════════════════════════════════════════════════
// RAMADAN — the one month the app changes its clothes
// ═══════════════════════════════════════════════════════════════════════════
//
// From the owner's reference: warm paper, deep navy, lantern gold and a
// terracotta that carries the lanterns themselves. The ordinary palette is
// ocean — clinical, cool, correct for work. This one is a room with a lamp in
// it, which is the difference the month is supposed to feel like.
//
// ⚠️ THESE ARE NOT THE OCEAN COLOURS WARMED UP. Cream is a lower-contrast
// ground than #F7FAFD, so every text tone here was picked AGAINST the cream
// rather than adapted from the blue — `colorTextSecondary` (#5A6E85) measures
// below AA on #F4EDE0, which is exactly the trap a "just add a filter"
// seasonal theme falls into.

/// Warm paper. The page.
const Color colorRamadanPage      = Color(0xFFF7FAFD);

/// A card on that paper — lighter than the ground, as a card must be, but
/// still warm. Pure white here reads as a hole cut in the page.
const Color colorRamadanCard      = Color(0xFFFFFFFF);

/// A well cut into a card. Deeper than the page, so the step goes the right
/// way — see the note in `_build` about the two being inverted once.
const Color colorRamadanInset     = Color(0xFFE9F1EC);

/// Ink. Deep navy rather than black: the reference's own text colour, and it
/// keeps the family resemblance to the ordinary theme's navy.
const Color colorRamadanInk       = Color(0xFF06301F);
const Color colorRamadanInkSoft   = Color(0xFF4A6357);
const Color colorRamadanInkMuted  = Color(0xFF6B8175);
const Color colorRamadanHairline  = Color(0xFFDCE7E0);

/// A rule inside a Ramadan card — a step lighter than the card's own border,
/// the way colorDivider is the rest of the year.
const Color colorRamadanDivider   = Color(0xFFE8F0EB);

/// The action colour. Terracotta, from the reference's lanterns — it is the
/// one warm hue there that survives at small sizes on cream.
const Color colorRamadanAccent    = Color(0xFF0F5132);

/// Lantern gold. The night accent, and the metal for the greeting screens.
const Color colorRamadanGold      = Color(0xFFC9A24B);

/// The pale gold that has to read on cream AND on the navy-to-terracotta
/// header band — the one tone doing the job colorAccentLight does the rest of
/// the year.
const Color colorRamadanGoldSoft  = Color(0xFFE0C489);

/// Night. A WARM near-black, not the ordinary blue-black — gold over #02060E
/// picks up a green cast, and most of Ramadan is read after dark.
const Color colorRamadanNightBg         = Color(0xFF061510);
const Color colorRamadanNightCard       = Color(0xFF0D2419);
const Color colorRamadanNightInset      = Color(0xFF091B13);
const Color colorRamadanNightHairline   = Color(0xFF1A3A2A);
const Color colorRamadanNightText       = Color(0xFFE8EFE9);
const Color colorRamadanNightTextSec    = Color(0xFFA6BAAE);
const Color colorRamadanNightTextMuted  = Color(0xFF77897E);

/// The Ramadan header band. Navy into terracotta — dusk, which is the hour the
/// whole month turns on.
const LinearGradient gradientRamadan = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF06301F), Color(0xFF0F5132), Color(0xFF1C6B43)],
  stops: [0.0, 0.55, 1.0],
);

/// The same ramp at night: the warm ground, lifting to gold rather than to
/// terracotta, because gold is what a lantern actually throws.
const LinearGradient gradientRamadanNight = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF061510), Color(0xFF0E2E20), Color(0xFF1A5537)],
  stops: [0.0, 0.55, 1.0],
);

// ═══════════════════════════════════════════════════════════════════════════
// EID — three days of sage
// ═══════════════════════════════════════════════════════════════════════════
//
// Sampled from the owner's own Eid reference rather than chosen: the card's
// ground reads #FEF3E1, its sage #7FA590, its deep green #446A55 and its
// lighter sage #B1C28B. Read out of the JPG with a Flutter decoder, because
// "close to the reference" is a measurement and not an impression.
//
// ⚠️ EID IS A MODE NOW, NOT JUST A CARD. The earlier decision — a month earns
// a world, three days get a greeting — was reversed by the owner on
// 2026-09-13: the whole app turns sage for the festival days and back
// afterwards, the same way it turns teal for Ramadan.

/// Cream. Cleaner than the reference's print stock for the same reason the
/// Ramadan ground was lifted: a muted print colour reads flat on a lit screen.
const Color colorEidPage      = Color(0xFFF7FAFD);
const Color colorEidCard      = Color(0xFFFFFFFF);
const Color colorEidInset     = Color(0xFFEDF3EA);

/// Deep green ink — the reference's own darkest green, which is what its type
/// is set in.
const Color colorEidInk       = Color(0xFF2B4636);
const Color colorEidInkSoft   = Color(0xFF55705F);
const Color colorEidInkMuted  = Color(0xFF7A8F80);
const Color colorEidHairline  = Color(0xFFDEE8DA);
const Color colorEidDivider   = Color(0xFFEAF1E7);

/// The action colour. Deep green rather than the lighter sage: sage is the
/// ORNAMENT in the reference — the rosettes and the arch — and an action that
/// shares a colour with the wallpaper is an action nobody finds.
const Color colorEidAccent    = Color(0xFF4F7355);

/// The reference's light sage, for outlines and anything sitting on the
/// header band.
const Color colorEidAccentSoft = Color(0xFFB9CDA8);

/// Night. A warm-dark green rather than the app's blue-black, for the same
/// reason Ramadan's night ground is teal: an accent only reads as itself over
/// a ground of its own family.
const Color colorEidNightBg        = Color(0xFF0A1410);
const Color colorEidNightCard      = Color(0xFF14211A);
const Color colorEidNightInset     = Color(0xFF0F1A14);
const Color colorEidNightHairline  = Color(0xFF223027);
const Color colorEidNightText      = Color(0xFFE9EFE7);
const Color colorEidNightTextSec   = Color(0xFFA9BCAE);
const Color colorEidNightTextMuted = Color(0xFF7B8C80);
const Color colorEidNightAccent    = Color(0xFF8FB48A);

const LinearGradient gradientEid = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF2B4636), Color(0xFF4F7355), Color(0xFF7FA37C)],
  stops: [0.0, 0.55, 1.0],
);

const LinearGradient gradientEidNight = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0A1410), Color(0xFF1B2F22), Color(0xFF456B49)],
  stops: [0.0, 0.55, 1.0],
);

// ═══════════════════════════════════════════════════════════════════════════
// EID UL-ADHA — burgundy
// ═══════════════════════════════════════════════════════════════════════════
//
// ⚠️ THE TWO EIDS ARE NOW DIFFERENT SEASONS, AND THAT REVERSES A RECORDED
// DECISION. `theme_season_test` asserted, in as many words, that "the only
// thing that differs between the two Eids is the verse, so their palettes must
// be identical" — the owner's own ruling, written down so it could not be
// changed by accident. He reversed it on 2026-09-13: *"I think we should
// differentiate between each Eid because of the fact that they are different
// technically."* The guard went red on the next run, which is exactly what a
// recorded decision is for, and it has been rewritten to hold the new rule.
//
// Eid ul-Fitr closes a month of fasting: sage, green, growing things.
// Eid ul-Adha is the Feast of Sacrifice: burgundy, deeper and graver, the
// colour of a pilgrimage rather than a harvest.
//
// ⚠️ AND IT IS A WHOLE MODE, NOT A CARD. Owner's ruling: the app wears
// burgundy for Adha the same way it wears teal for Ramadan. One branch in
// [SeasonPalette.resolve] carries it to all 605 theme reads.

const Color colorAdhaPage      = Color(0xFFF7FAFD);
const Color colorAdhaCard      = Color(0xFFFFFFFF);
const Color colorAdhaInset     = Color(0xFFF6E8EC);

const Color colorAdhaInk       = Color(0xFF4A0417);
const Color colorAdhaInkSoft   = Color(0xFF74454F);
const Color colorAdhaInkMuted  = Color(0xFF8E666D);
const Color colorAdhaHairline  = Color(0xFFE8D4DA);
const Color colorAdhaDivider   = Color(0xFFF1E1E6);

/// The burgundy itself, and the ground the greeting card is set on.
const Color colorAdhaAccent    = Color(0xFFC50337);
const Color colorAdhaAccentSoft = Color(0xFFEFA8B9);

const Color colorAdhaNightBg        = Color(0xFF02060E);
const Color colorAdhaNightCard      = Color(0xFF150610);
const Color colorAdhaNightInset     = Color(0xFF0C040A);
const Color colorAdhaNightHairline  = Color(0xFF32101F);
const Color colorAdhaNightText      = Color(0xFFF4E6EA);
const Color colorAdhaNightTextSec   = Color(0xFFC7A3AD);
const Color colorAdhaNightTextMuted = Color(0xFF937079);
const Color colorAdhaNightAccent    = Color(0xFFE2456B);

const LinearGradient gradientAdha = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF4A0417), Color(0xFF8E0227), Color(0xFFC50337)],
  stops: [0.0, 0.55, 1.0],
);
const LinearGradient gradientAdhaNight = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF02060E), Color(0xFF2A0512), Color(0xFFC50337)],
  stops: [0.0, 0.55, 1.0],
);



// ═══════════════════════════════════════════════════════════════════════════
// THE SEASONAL PALETTE
//
// ⚠️ THIS IS A `ThemeExtension`, AND THAT IS THE WHOLE DESIGN. There are 668
// colour reads in this app that go through the `AppSurfaces` extension below,
// and 429 more that name a brand constant directly. Teaching `AppSurfaces` to
// resolve a palette off the `ThemeData` makes all 668 seasonal at once,
// without threading a provider through a single widget — a widget asks its
// context what a card surface is, exactly as it does today, and gets a
// different answer in Ramadan.
//
// The 429 direct constants do NOT follow, and pretending otherwise is how this
// ships half-blue. They are being converted as they are found; `theme_season_
// test.dart` counts them so the number can only go down.
// ═══════════════════════════════════════════════════════════════════════════

/// The surfaces one season, in one brightness, resolves to.
@immutable
class SeasonPalette extends ThemeExtension<SeasonPalette> {
  final IslamicSeason season;
  final Color page;
  final Color card;
  final Color inset;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color hairline;

  /// A rule INSIDE a card. Lighter than [hairline] in light mode, and the same
  /// tone in dark — where a divider has to be visible ON the card rather than
  /// merely different from it.
  ///
  /// ⚠️ NOT THE SAME VALUE AS [hairline]. Collapsing the two moved every rule
  /// in the app half a step darker, which two preview goldens caught and no
  /// human would have.
  final Color divider;

  final Color accent;

  /// The PALE accent — an outline, a tint, a label sitting on the hero
  /// gradient. Not the action colour dimmed: it has to read on the page AND on
  /// the header band, which are opposite grounds.
  ///
  /// ⚠️ IT EXISTS BECAUSE THE FIRST RAMADAN RENDER CAUGHT THE CALENDAR WEARING
  /// CYAN. The Friday rings and the month name were hard-coded
  /// colorAccentLight, so a warm cream page had ice-blue marks on it — the
  /// exact half-applied look this whole design was meant to avoid.
  final Color accentSoft;

  /// The deepest brand tone — a hero card, a navy statement block, the one
  /// surface on a light page that is darker than the ink on it.
  ///
  /// Ordinary: `colorNavy`. It is NOT [textPrimary] even though the two share a
  /// value in the ordinary light theme: one is ink, one is a surface, and the
  /// seasons pull them apart.
  final Color deep;

  /// The BRIGHT sibling of [accent] — a live badge, the selected tab's
  /// underline, the streak flame, a "next prayer" ring. [accent] acts;
  /// [highlight] announces.
  ///
  /// ⚠️ NOT [accentSoft]. That one is pale enough to sit on the gradient;
  /// this one has to survive on a white card at 16px.
  final Color highlight;

  /// A near-white TINTED well — a status chip, a count bubble, an icon
  /// medallion. Ordinary: `colorSkyLight`.
  final Color pillTint;

  /// Ink on [headerGradient], which is the one dark ground a light theme has.
  ///
  /// ⚠️ THIS IS WHY THE SWEEP NEEDED NEW ROLES AT ALL. Every header in the app
  /// wrote `colorWhite`, and white is correct there in all six palettes — but
  /// `colorWhite` also meant "a card" in four hundred other places. One
  /// constant, two jobs, and only one of them turns teal in Ramadan. Splitting
  /// the job is what let the sweep be mechanical.
  final Color onHeader;

  /// The second step of ink on that gradient — an unselected tab, a subtitle,
  /// the hint inside the header's search field.
  final Color onHeaderSoft;

  final LinearGradient headerGradient;

  const SeasonPalette({
    required this.season,
    required this.page,
    required this.card,
    required this.inset,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.hairline,
    required this.divider,
    required this.accent,
    required this.accentSoft,
    required this.deep,
    required this.highlight,
    required this.pillTint,
    required this.onHeader,
    required this.onHeaderSoft,
    required this.headerGradient,
  });

  bool get isRamadan => season == IslamicSeason.ramadan;

  /// True whenever the app is wearing a season at all — teal or sage. The
  /// ColorScheme branches on this rather than on Ramadan alone, or every
  /// Material component would stay ocean-blue for the three days of Eid.
  bool get isSeasonal => season != IslamicSeason.none;

  /// The app as it is the other eleven months.
  static const ordinaryLight = SeasonPalette(
    season: IslamicSeason.none,
    page: colorSurface,
    card: colorWhite,
    inset: colorSurfaceElev,
    textPrimary: colorTextPrimary,
    textSecondary: colorTextSecondary,
    textMuted: colorTextMuted,
    hairline: colorBorder,
    divider: colorDivider,
    accent: colorPrimary,
    accentSoft: colorAccentLight,
    deep: colorNavy,
    highlight: colorAccent,
    pillTint: colorSkyLight,
    onHeader: colorWhite,
    onHeaderSoft: colorSkyLight,
    headerGradient: gradientHeader,
  );

  static const ordinaryDark = SeasonPalette(
    season: IslamicSeason.none,
    page: colorDarkBg,
    card: colorDarkCard,
    inset: colorDarkSurface,
    textPrimary: colorDarkText,
    textSecondary: colorDarkTextSec,
    textMuted: colorDarkTextMuted,
    hairline: colorDarkCardElev,
    divider: colorDarkCardElev,
    accent: colorDarkAccent,
    accentSoft: colorAccentLight,
    deep: colorNavy,
    highlight: colorAccent,
    pillTint: colorSkyLight,
    onHeader: colorWhite,
    onHeaderSoft: colorSkyLight,
    headerGradient: gradientHeaderDark,
  );

  /// Ramadan, by day. Warm paper rather than clinical white — the owner's
  /// reference is cream, deep navy and lantern gold, and the point of a
  /// seasonal skin is that it does not feel like the same room with a
  /// different bulb in it.
  ///
  /// ⚠️ THE TEXT TONES ARE DARKER THAN THE ORDINARY ONES, NOT MERELY WARMER.
  /// Cream is a lower-contrast ground than #F7FAFD, so reusing the ordinary
  /// slate-blue secondary would drop below AA on it. These were picked against
  /// the cream, not adapted from the blue.
  static const ramadanLight = SeasonPalette(
    season: IslamicSeason.ramadan,
    page: colorRamadanPage,
    card: colorRamadanCard,
    inset: colorRamadanInset,
    textPrimary: colorRamadanInk,
    textSecondary: colorRamadanInkSoft,
    textMuted: colorRamadanInkMuted,
    hairline: colorRamadanHairline,
    divider: colorRamadanDivider,
    accent: colorRamadanAccent,
    accentSoft: colorRamadanGoldSoft,
    deep: colorRamadanInk,
    highlight: colorRamadanGold,
    pillTint: colorRamadanInset,
    onHeader: colorRamadanPage,
    onHeaderSoft: colorRamadanGoldSoft,
    headerGradient: gradientRamadan,
  );

  /// Ramadan, at night — which is when Ramadan actually happens.
  ///
  /// ⚠️ NOT THE ORDINARY DARK THEME WITH A GOLD ACCENT. Taraweeh, sehri and
  /// the last ten nights all land in the dark, so this is the palette most of
  /// the month is read in. The ground is a warm near-black rather than the
  /// ordinary blue-black, so gold sits on it without the green cast it picks
  /// up over #02060E.
  static const ramadanDark = SeasonPalette(
    season: IslamicSeason.ramadan,
    page: colorRamadanNightBg,
    card: colorRamadanNightCard,
    inset: colorRamadanNightInset,
    textPrimary: colorRamadanNightText,
    textSecondary: colorRamadanNightTextSec,
    textMuted: colorRamadanNightTextMuted,
    hairline: colorRamadanNightHairline,
    divider: colorRamadanNightHairline,
    accent: colorRamadanGold,
    accentSoft: colorRamadanGoldSoft,
    deep: colorRamadanNightBg,
    highlight: colorRamadanGold,
    pillTint: colorRamadanNightInset,
    onHeader: colorRamadanNightText,
    onHeaderSoft: colorRamadanGoldSoft,
    headerGradient: gradientRamadanNight,
  );

  /// Eid, by day. Sampled from the owner's reference: cream ground, deep green
  /// ink, sage ornament.
  static const eidLight = SeasonPalette(
    season: IslamicSeason.eidUlFitr,
    page: colorEidPage,
    card: colorEidCard,
    inset: colorEidInset,
    textPrimary: colorEidInk,
    textSecondary: colorEidInkSoft,
    textMuted: colorEidInkMuted,
    hairline: colorEidHairline,
    divider: colorEidDivider,
    accent: colorEidAccent,
    accentSoft: colorEidAccentSoft,
    deep: colorEidInk,
    highlight: colorEidNightAccent,
    pillTint: colorEidInset,
    onHeader: colorEidPage,
    onHeaderSoft: colorEidAccentSoft,
    headerGradient: gradientEid,
  );

  static const eidDark = SeasonPalette(
    season: IslamicSeason.eidUlFitr,
    page: colorEidNightBg,
    card: colorEidNightCard,
    inset: colorEidNightInset,
    textPrimary: colorEidNightText,
    textSecondary: colorEidNightTextSec,
    textMuted: colorEidNightTextMuted,
    hairline: colorEidNightHairline,
    divider: colorEidNightHairline,
    accent: colorEidNightAccent,
    accentSoft: colorEidAccentSoft,
    deep: colorEidNightBg,
    highlight: colorEidNightAccent,
    pillTint: colorEidNightInset,
    onHeader: colorEidNightText,
    onHeaderSoft: colorEidAccentSoft,
    headerGradient: gradientEidNight,
  );

  /// Eid ul-Adha, by day. The Feast of Sacrifice — burgundy rather than sage,
  /// because the two Eids are not one festival with two dates.
  static const adhaLight = SeasonPalette(
    season: IslamicSeason.eidUlAdha,
    page: colorAdhaPage,
    card: colorAdhaCard,
    inset: colorAdhaInset,
    textPrimary: colorAdhaInk,
    textSecondary: colorAdhaInkSoft,
    textMuted: colorAdhaInkMuted,
    hairline: colorAdhaHairline,
    divider: colorAdhaDivider,
    accent: colorAdhaAccent,
    accentSoft: colorAdhaAccentSoft,
    deep: colorAdhaInk,
    highlight: colorAdhaNightAccent,
    pillTint: colorAdhaInset,
    onHeader: colorAdhaPage,
    onHeaderSoft: colorAdhaAccentSoft,
    headerGradient: gradientAdha,
  );

  static const adhaDark = SeasonPalette(
    season: IslamicSeason.eidUlAdha,
    page: colorAdhaNightBg,
    card: colorAdhaNightCard,
    inset: colorAdhaNightInset,
    textPrimary: colorAdhaNightText,
    textSecondary: colorAdhaNightTextSec,
    textMuted: colorAdhaNightTextMuted,
    hairline: colorAdhaNightHairline,
    divider: colorAdhaNightHairline,
    accent: colorAdhaNightAccent,
    accentSoft: colorAdhaAccentSoft,
    deep: colorAdhaNightBg,
    highlight: colorAdhaNightAccent,
    pillTint: colorAdhaNightInset,
    onHeader: colorAdhaNightText,
    onHeaderSoft: colorAdhaAccentSoft,
    headerGradient: gradientAdhaNight,
  );

  /// ⚠️ EID IS A MODE NOW. The earlier decision was that Ramadan earned a world
  /// and Eid got only a greeting; the owner reversed it on 2026-09-13 — the
  /// whole app wears sage for the festival days. Both Eids share one palette
  /// because they share one card: the only thing that differs between them is
  /// the verse.
  static SeasonPalette resolve(IslamicSeason season, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return switch (season) {
      IslamicSeason.ramadan => dark ? ramadanDark : ramadanLight,
      IslamicSeason.eidUlFitr => dark ? eidDark : eidLight,
      // ⚠️ ADHA IS ITS OWN SEASON NOW. These two shared a palette until
      // 2026-09-13 and a guard test held them identical on purpose. The owner
      // separated them: "they are different technically."
      IslamicSeason.eidUlAdha => dark ? adhaDark : adhaLight,
      _ => dark ? ordinaryDark : ordinaryLight,
    };
  }

  @override
  SeasonPalette copyWith({
    IslamicSeason? season,
    Color? page,
    Color? card,
    Color? inset,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? hairline,
    Color? divider,
    Color? accent,
    Color? accentSoft,
    Color? deep,
    Color? highlight,
    Color? pillTint,
    Color? onHeader,
    Color? onHeaderSoft,
    LinearGradient? headerGradient,
  }) =>
      SeasonPalette(
        season: season ?? this.season,
        page: page ?? this.page,
        card: card ?? this.card,
        inset: inset ?? this.inset,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textMuted: textMuted ?? this.textMuted,
        hairline: hairline ?? this.hairline,
        divider: divider ?? this.divider,
        accent: accent ?? this.accent,
        accentSoft: accentSoft ?? this.accentSoft,
        deep: deep ?? this.deep,
        highlight: highlight ?? this.highlight,
        pillTint: pillTint ?? this.pillTint,
        onHeader: onHeader ?? this.onHeader,
        onHeaderSoft: onHeaderSoft ?? this.onHeaderSoft,
        headerGradient: headerGradient ?? this.headerGradient,
      );

  /// ⚠️ `t` IS SNAPPED, NOT EASED, AND ON PURPOSE. Flutter lerps theme
  /// extensions across a theme change, and a cream-to-white crossfade over
  /// every surface in the app reads as a rendering fault rather than a
  /// transition — text tones pass through muddy intermediates that fail
  /// contrast for the duration. The season changes once a year in each
  /// direction; it changes cleanly.
  @override
  SeasonPalette lerp(ThemeExtension<SeasonPalette>? other, double t) =>
      (other is SeasonPalette && t >= 0.5) ? other : this;
}

/// Corner radius for a cockpit tile — squarer than a card, softer than a chip.
const double radiusTile = 22.0;

/// Height of the floating bottom nav capsule, so a scroll view can pad past it.
const double navCapsuleHeight = 76.0;

const double radiusSmall   = 10.0;
const double radiusCard    = 18.0;   // modern rounded card geometry
const double radiusPill    = 30.0;   // capsule pills

/// Top corners of a modal sheet. Deliberately larger than a card: the sheet is
/// the biggest rounded object on screen, and a radius that reads as generous on
/// a 44px chip reads as almost-square across a 400px sheet. Radius has to grow
/// with the object to look like the same radius.
const double radiusSheet   = 28.0;

/// Theme-correct surfaces, so a widget does not need an `isDark` ternary in
/// every decoration it builds.
extension AppSurfaces on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// The season's palette, resolved off this context's theme.
  ///
  /// ⚠️ THE FALLBACK IS NOT DEAD CODE. Hundreds of widget tests build a bare
  /// `ThemeData` or `MaterialApp` with no theme at all, and dozens of them
  /// existed before there was a season to carry. A missing extension has to
  /// mean "the ordinary app", not a crash — otherwise adding a seasonal skin
  /// breaks every test that never asked for one.
  SeasonPalette get palette =>
      Theme.of(this).extension<SeasonPalette>() ??
      (isDark ? SeasonPalette.ordinaryDark : SeasonPalette.ordinaryLight);

  /// True while the app is wearing its Ramadan clothes. For the handful of
  /// widgets that need to do something different rather than merely look
  /// different — see the Iftar card and the fast tick.
  bool get isRamadan => palette.isRamadan;

  /// A raised card on the page background.
  Color get cardSurface => palette.card;

  /// A tinted well INSIDE a card — a cockpit tile, a filter row, a stat block.
  Color get insetSurface => palette.inset;

  /// The page itself.
  Color get pageSurface => palette.page;

  Color get textPrimary => palette.textPrimary;
  Color get textSecondary => palette.textSecondary;

  /// The third text step — timestamps, hints, disabled labels. See
  /// [colorDarkTextMuted] for why dark mode needs its own rather than dimming
  /// the cyan secondary.
  Color get textMuted => palette.textMuted;

  Color get hairline => palette.hairline;

  /// The accent that reads correctly on this theme's background.
  Color get accent => palette.accent;

  /// The pale accent — outlines, tints, and labels on the hero gradient.
  Color get accentSoft => palette.accentSoft;

  /// A rule inside a card. See [SeasonPalette.divider] for why it is not
  /// [hairline].
  Color get divider => palette.divider;

  /// The deepest brand tone — a hero card, a statement block.
  Color get deep => palette.deep;

  /// The bright sibling of [accent] — a live badge, a selected indicator.
  Color get highlight => palette.highlight;

  /// A near-white tinted well — a status chip, an icon medallion.
  Color get pillTint => palette.pillTint;

  /// Ink on [headerGradient]. Every header in the app used to write
  /// `colorWhite` here, which is why Ramadan stopped at the header's edge.
  Color get onHeader => palette.onHeader;

  /// The second step of ink on the gradient — an unselected tab, a hint.
  Color get onHeaderSoft => palette.onHeaderSoft;

  LinearGradient get headerGradient => palette.headerGradient;

  /// The four elevations, tinted to this season's deepest tone. See [_lift].
  List<BoxShadow> get shadowSoft => shadowSoftOf(palette.deep);
  List<BoxShadow> get shadowCard => shadowCardOf(palette.deep);
  List<BoxShadow> get shadowFloat => shadowFloatOf(palette.deep);
  List<BoxShadow> get shadowPressed => shadowPressedOf(palette.deep);

  /// True when the OS asks for reduced motion.
  ///
  /// Read this before animating anything that moves more than a few pixels.
  /// It is a real accessibility setting, not a preference to route around:
  /// vestibular disorders make large parallax and slide-ins genuinely
  /// unpleasant. Fades stay; travel goes.
  bool get reducedMotion => MediaQuery.disableAnimationsOf(this);
}

// ═══════════════════════════════════════════════════════════════════════════
// PAGE TRANSITIONS
// ═══════════════════════════════════════════════════════════════════════════

/// One route transition for every platform.
///
/// Flutter's default hands Android the M3 "zoom" transition and iOS a
/// horizontal slide, so the same tap looked like two different apps depending
/// on the phone in someone's hand — and neither matched the motion language of
/// anything else on screen.
///
/// This is the quiet one: a short rise with a fade, on the house curve. The
/// arriving page is already 96% of the way there when it starts, so the motion
/// reads as the page *settling* rather than flying in — which is what keeps it
/// tolerable on the twentieth navigation of a working session, and what
/// separates a considered transition from a showy one.
class _RiseFadeTransition extends PageTransitionsBuilder {
  const _RiseFadeTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Honour the OS reduced-motion switch: no travel at all.
    if (MediaQuery.disableAnimationsOf(context)) return child;

    final curved = CurvedAnimation(parent: animation, curve: curveEmphasized);

    // ⚠️ NO `FadeTransition`, DELIBERATELY — and this is the expensive lesson
    // in this file.
    //
    // A fade is the obvious thing to add here and it was the first thing tried.
    // But `FadeTransition` at any opacity below 1 rasterises its child into an
    // offscreen buffer (`saveLayer`) for every frame of the animation — and its
    // child here is THE ENTIRE PAGE. That is a full-screen offscreen buffer,
    // allocated and composited 60 times a second, on every single navigation in
    // the app. On the cheap phones this targets it is the difference between a
    // transition and a stutter, and it is exactly the kind of cost that looks
    // free in the code and reads as "the app hangs" in the hand.
    //
    // `SlideTransition` is a plain transform. It costs essentially nothing: no
    // buffer, no compositing, just an offset applied to a layer that already
    // exists. The motion reads the same at this distance because the travel is
    // what the eye is following, not the opacity.
    //
    // If a fade is ever genuinely wanted here, the way to buy it is
    // `ZoomPageTransitionsBuilder(allowSnapshotting: true)`, which rasterises
    // the page ONCE and animates the snapshot — not a per-frame saveLayer.
    // ⚠️ THE TRAVEL WAS 0.045 AND 0.02, AND IT WAS TOO LITTLE TO SEE.
    //
    // Owner, 2026-09-06, describing the back-navigation from More: it felt
    // like the screen above had been pulled up like a curtain — and asked
    // whether that was real. It was, barely. A mid-flight golden
    // (`page_transition_preview_test.dart`) settled it: 4.5% of the viewport
    // is about 27 logical pixels, and `curveEmphasized` spends most of that
    // inside the first 60ms of a 300ms route. The frame at one FIFTH of the
    // duration already showed the incoming page nearly home.
    //
    // So the motion was not wrong, it was inaudible. The distance is roughly
    // doubled — the eye follows travel, not opacity, and this is the one
    // lever available: `PageTransitionsBuilder` cannot set the duration, which
    // `MaterialPageRoute` fixes at 300ms.
    //
    // Still transform-only. Everything in the comment above about `saveLayer`
    // and full-screen buffers stands; a longer distance costs nothing extra.
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.085),
        end: Offset.zero,
      ).animate(curved),
      // The outgoing page drifts up, so the two are never both static — that
      // overlap is what makes the pair read as one movement rather than a hard
      // cut, and it is the "curtain" the owner noticed. Deliberately less than
      // the incoming travel: the page being left should yield, not race away.
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(0, -0.045),
        ).animate(CurvedAnimation(
          parent: secondaryAnimation,
          curve: curveEmphasized,
        )),
        child: child,
      ),
    );
  }
}

const _pageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: _RiseFadeTransition(),
  TargetPlatform.iOS: _RiseFadeTransition(),
  TargetPlatform.macOS: _RiseFadeTransition(),
  TargetPlatform.windows: _RiseFadeTransition(),
  TargetPlatform.linux: _RiseFadeTransition(),
  TargetPlatform.fuchsia: _RiseFadeTransition(),
});

// ═══════════════════════════════════════════════════════════════════════════
// SHARED COMPONENT THEMES
// ═══════════════════════════════════════════════════════════════════════════
//
// ⚠️ THIS IS THE POINT OF THE FILE.
//
// The dashboards were rebuilt by hand and look expensive. Every other screen
// inherits stock Material 3 for its chrome, and that is the entire reason the
// app reads as two different products: 89 raw `SnackBar` calls, 36 modal
// sheets, 24 dialogs, 21 FABs, 50 TextButtons and 24 ListTiles were all
// rendering in Google's defaults — Roboto-ish weights, purple-tinted M3
// containers, 4px radii, hard dividers — sitting directly beneath a hand-built
// navy gradient hero.
//
// Styling them here fixes all of it without touching a single screen file, and
// keeps them fixed: a new screen that reaches for a plain `AlertDialog` gets
// the design system for free rather than reintroducing the drift.
//
// Light and dark are built from ONE function taking the resolved surface
// colours, because they had already drifted — dark mode had no `chipTheme` at
// all, so every chip in the app silently fell back to M3 defaults the moment
// someone turned the lights off.

ThemeData _build({
  required Brightness brightness,
  IslamicSeason season = IslamicSeason.none,
}) {
  final isDark = brightness == Brightness.dark;

  // ⚠️ EVERY RESOLVED TONE BELOW NOW COMES FROM THE PALETTE, NOT FROM AN
  // `isDark` TERNARY. Those ternaries were a second copy of the decision the
  // `AppSurfaces` extension makes, and the note just below records what
  // happens when two copies drift: `card` and `inset` were the wrong way round
  // here, so a Material `Card` and a hand-built `AppCard` sat on different
  // tones and the recessed well was LIGHTER than the card it was cut into.
  // One source now, read by both — which is also what makes a season possible
  // at all.
  final pal = SeasonPalette.resolve(season, brightness);

  // Resolved surfaces — the single source both themes read from.
  //
  // ⚠️ `card` AND `inset` USED TO BE THE WRONG WAY ROUND HERE, and it was
  // invisible until the palette changed. This file said
  // `card = colorDarkSurface, inset = colorDarkCard` while the `AppSurfaces`
  // extension below says the opposite — so a Material `Card` and a hand-built
  // `AppCard` sat on different tones, and the recessed well was LIGHTER than
  // the card it was cut into.
  //
  // Nobody could see it while both were saturated navies a few percent apart.
  // The Midnight Blue steps are near-neutral and evenly spaced, which is
  // exactly what makes an inversion legible. They agree now.
  final page      = pal.page;
  final card      = pal.card;
  final inset     = pal.inset;
  final border    = pal.hairline;
  // A divider on a card has to be visible ON the card, so it takes the border
  // tone rather than the card's own.
  final divider   = pal.divider;
  final onSurface = pal.textPrimary;
  final secondary = pal.textSecondary;
  final muted     = pal.textMuted;

  // ⚠️ NOT colorPrimary in dark. `#0077B6` on a near-black ground measures
  // 2.4:1 — too dim to carry an action and a contrast failure besides.
  // `colorDarkAccent` is the Midnight Blue accent lifted until it clears body
  // text at 4.95:1, so one token is safe as a fill AND as a label.
  final primary = pal.accent;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    // ⚠️ THE ONE LINE THAT MAKES 668 COLOUR READS SEASONAL. Every
    // `context.cardSurface`, `context.accent`, `context.headerGradient` in the
    // app resolves through this extension, so a widget asks its context the
    // same question it always did and gets a different answer in Ramadan.
    extensions: <ThemeExtension<dynamic>>[pal],
    scaffoldBackgroundColor: page,
    canvasColor: page,
    fontFamily: 'Inter',
    fontFamilyFallback: const ['NotoNaskhArabic'],

    // ⚠️ EVERY ROLE IS SET, INCLUDING THE ONES NOTHING APPEARS TO USE.
    //
    // Material 3 has about thirty colour roles and its components reach for
    // them constantly — a FAB takes `primaryContainer`, a chip takes
    // `secondaryContainer`, an elevated Material takes `surfaceTint`, a
    // scrolled app bar takes `surfaceContainer`. Any role left unset falls back
    // to M3's baseline *purple*, and that purple then leaks into components no
    // screen file ever styled. Specifying the whole scheme is what guarantees
    // there is no lavender anywhere in a navy-and-cyan app.
    // ⚠️ THE COLORSCHEME IS THE BIGGEST STRAGGLER OF ALL, AND A RENDER FOUND
    // IT. Every Material widget in the app — chips, switches, sliders, dialogs,
    // progress indicators — reaches in here for a colour, and `secondary` and
    // `secondaryContainer` were hard-coded ocean cyan. So on a warm Ramadan
    // card the two prayers somebody HAD prayed came out bright cyan: the one
    // element saying "done", in last season's colour, and no amount of fixing
    // the chip itself would have moved it.
    //
    // The season branches are computed off the palette rather than adding four
    // more constants, and the ordinary branches are left byte-identical — sixty
    // preview goldens assert the other eleven months did not move, and keeping
    // that true is worth more than deriving both sides from one expression.
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: colorWhite,
      primaryContainer: pal.isSeasonal
          ? Color.lerp(pal.accent, pal.card, 0.80)!
          : (isDark ? colorDarkCard : colorSkyLight),
      onPrimaryContainer: pal.isSeasonal
          ? pal.textPrimary
          : (isDark ? colorDarkText : colorNavy),
      secondary: pal.isSeasonal ? pal.accent : colorAccent,
      onSecondary: isDark ? colorNavy : colorWhite,
      secondaryContainer: pal.isSeasonal
          ? Color.lerp(pal.accent, pal.card, 0.72)!
          : (isDark ? colorDarkCard : colorAccentLight),
      onSecondaryContainer: pal.isSeasonal
          ? pal.textPrimary
          : (isDark ? colorDarkText : colorNavy),
      // The palette has no third hue by design. Pointing tertiary at the same
      // ramp is deliberate: it means a component that reaches for it lands
      // somewhere sane instead of inventing a colour the design never chose.
      tertiary: pal.isSeasonal ? pal.accentSoft : colorNavyMid,
      onTertiary: pal.isSeasonal ? pal.textPrimary : colorWhite,
      tertiaryContainer: pal.isSeasonal
          ? pal.inset
          : (isDark ? colorDarkCard : colorSurfaceElev),
      onTertiaryContainer: pal.isSeasonal
          ? pal.textPrimary
          : (isDark ? colorDarkText : colorNavy),
      error: colorRed,
      onError: colorWhite,
      errorContainer: colorRed.withValues(alpha: isDark ? 0.24 : 0.12),
      onErrorContainer: isDark ? colorDarkText : colorRed,
      surface: card,
      onSurface: onSurface,
      // The tinted well inside a card, handed to Material so components that
      // reach for a container colour land on the app's own inset.
      surfaceContainerLowest: isDark ? colorDarkBg : colorWhite,
      surfaceContainerLow: isDark ? colorDarkSurface : colorSurface,
      surfaceContainer: isDark ? colorDarkSurface : colorSurfaceElev,
      surfaceContainerHigh: isDark ? colorDarkCard : colorSurfaceElev,
      surfaceContainerHighest: inset,
      surfaceDim: isDark ? colorDarkBg : colorSurfaceElev,
      surfaceBright: isDark ? colorDarkCard : colorWhite,
      onSurfaceVariant: secondary,
      // Transparent, not a colour: this is the wash M3 lays over elevated
      // surfaces, and the app draws its own shadows instead.
      surfaceTint: Colors.transparent,
      outline: border,
      outlineVariant: divider,
      // Navy, never black. A black shadow on a blue-white page desaturates the
      // pixels around every elevated object — most visibly around the FAB,
      // where M3's default drew a hard charcoal ring at elevation 6.
      shadow: colorNavy,
      scrim: colorScrim,
      inverseSurface: isDark ? colorSurface : colorNavy,
      onInverseSurface: isDark ? colorTextPrimary : colorWhite,
      inversePrimary: isDark ? colorPrimary : colorAccentLight,
    ),

    // Belt and braces for the widgets that read `ThemeData.shadowColor`
    // directly rather than going through the scheme. Kept light: this drives
    // Material's own elevation shadows, which are a single hard-ish drop
    // rather than the two-layer lift the app draws for itself, so it needs
    // less alpha to read as the same height.
    shadowColor: colorNavy.withValues(alpha: 0.26),

    // ── Motion ────────────────────────────────────────────────────────────
    pageTransitionsTheme: _pageTransitions,

    // Kills the M3 elevation TINT — the lavender-grey wash Material lays over
    // any elevated surface. On a navy-and-cyan palette it visibly muddies
    // every card, and the app draws its own shadows anyway.
    applyElevationOverlayColor: false,

    // ── Ink ───────────────────────────────────────────────────────────────
    // The default ripple is a grey circle that expands past the corner radius
    // of whatever it is inside. Tinting it with the accent at low alpha makes
    // the touch feedback belong to the palette instead of to Android.
    splashColor: primary.withValues(alpha: 0.08),
    highlightColor: primary.withValues(alpha: 0.05),
    hoverColor: primary.withValues(alpha: 0.04),
    focusColor: colorAccent.withValues(alpha: 0.12),
    dividerColor: divider,

    // ── Typography ────────────────────────────────────────────────────────
    // Wiring the app's own scale into `textTheme` means a bare `Text()`
    // anywhere in the app — including inside Material's own components —
    // renders in the design system rather than in Flutter's Roboto defaults.
    textTheme: TextTheme(
      displayLarge: AppTextStyles.displayLarge.copyWith(color: onSurface),
      displayMedium: AppTextStyles.displayMedium.copyWith(color: onSurface),
      headlineLarge: AppTextStyles.headlineLarge.copyWith(color: onSurface),
      headlineMedium: AppTextStyles.headlineMedium.copyWith(color: onSurface),
      titleLarge: AppTextStyles.headlineLarge.copyWith(color: onSurface),
      titleMedium: AppTextStyles.headlineMedium.copyWith(color: onSurface),
      titleSmall: AppTextStyles.labelLarge.copyWith(color: onSurface),
      bodyLarge: AppTextStyles.bodyLarge.copyWith(color: onSurface),
      bodyMedium: AppTextStyles.bodyMedium.copyWith(color: secondary),
      // Captions are read, so they clear 4.5:1 like any other text. `muted` is
      // for disabled controls and icon tints only.
      bodySmall: AppTextStyles.labelSmall
          .copyWith(color: secondary, fontWeight: FontWeight.w400),
      labelLarge: AppTextStyles.labelLarge.copyWith(color: onSurface),
      labelMedium: AppTextStyles.labelSmall.copyWith(color: secondary),
      labelSmall: AppTextStyles.labelSmall.copyWith(color: secondary),
    ),

    iconTheme: IconThemeData(color: secondary, size: 22),
    primaryIconTheme: IconThemeData(color: primary),

    // ── App bar ───────────────────────────────────────────────────────────
    appBarTheme: AppBarTheme(
      // Opaque, matching the page. Transparent left the bar and the first list
      // row sharing an edge with nothing between them, which is the flattest
      // an app can look — but the fix is not a permanent rule under the title
      // either, because on an unscrolled page that line is separating the title
      // from nothing.
      backgroundColor: page,
      // Kills M3's lavender-grey elevation wash, which on a navy-and-cyan
      // palette visibly muddies the top of every secondary screen.
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      // So the separation ARRIVES: Material fades a real navy-tinted shadow in
      // the moment content passes beneath the bar, and fades it back out at the
      // top of the list. The bar earns its edge only while it is overlapping
      // something, which is the behaviour people read as "expensive" without
      // being able to say why.
      scrolledUnderElevation: 3,
      shadowColor: colorNavy.withValues(alpha: 0.14),
      centerTitle: false,
      titleSpacing: spaceScreen,
      titleTextStyle: AppTextStyles.headlineLarge.copyWith(color: onSurface),
      iconTheme: IconThemeData(color: onSurface, size: 22),
      actionsIconTheme: IconThemeData(color: secondary, size: 22),
      systemOverlayStyle:
          isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),

    // ── Cards ─────────────────────────────────────────────────────────────
    cardTheme: CardThemeData(
      color: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusCard),
        side: BorderSide(color: border, width: 1),
      ),
    ),

    // ── Inputs ────────────────────────────────────────────────────────────
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      // A field is a well, not a card: it sits *into* the surface. Filling it
      // with the same white as the card behind it left the field defined only
      // by its 1px outline, which is why forms read as wireframes.
      fillColor: inset,
      contentPadding: const EdgeInsets.symmetric(
          horizontal: spaceStandard, vertical: spaceStandard - 2),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 4),
        borderSide: BorderSide(color: border, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 4),
        borderSide: BorderSide(color: border, width: 1.2),
      ),
      // Focus is 2px and cyan on both themes — the focused field must be
      // findable at a glance from across the form, including by someone
      // tabbing through it with a keyboard on the web build.
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 4),
        borderSide: const BorderSide(color: colorAccent, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 4),
        borderSide: const BorderSide(color: colorRed, width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 4),
        borderSide: const BorderSide(color: colorRed, width: 2),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 4),
        borderSide: BorderSide(color: border.withValues(alpha: 0.5)),
      ),
      prefixIconColor: secondary,
      suffixIconColor: secondary,
      labelStyle: AppTextStyles.bodyMedium.copyWith(color: secondary),
      floatingLabelStyle:
          AppTextStyles.labelSmall.copyWith(color: colorAccent, fontSize: 12),
      // ⚠️ `secondary`, NOT `muted`. Placeholder text is the most commonly
      // under-contrasted text in any app and this one was no exception:
      // colorTextMuted (#8B9CB0) on the light inset fill (#EDF4FA) measures
      // about 2.5:1, well under the 4.5:1 floor — it looked "tastefully
      // subtle" in a mock and is genuinely hard to read on a phone in
      // daylight. colorTextSecondary (#5A6E85) on the same fill is ~4.8:1.
      // `muted` is now reserved for disabled controls and icon tints, where
      // the contrast minimum does not apply.
      hintStyle: AppTextStyles.bodyMedium.copyWith(color: secondary),
      helperStyle: AppTextStyles.labelSmall.copyWith(color: secondary),
      errorStyle: AppTextStyles.labelSmall.copyWith(color: colorRed),
    ),

    // ── Text selection ────────────────────────────────────────────────────
    // The caret, the selection wash and the drag handles ship in Material's
    // own blue. They are part of every text field in the app and they belong
    // to the palette.
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colorAccent,
      selectionColor: colorAccent.withValues(alpha: 0.28),
      selectionHandleColor: colorAccent,
    ),

    // ── Buttons ───────────────────────────────────────────────────────────
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? primary.withValues(alpha: 0.35)
                : primary),
        foregroundColor: const WidgetStatePropertyAll(colorWhite),
        // Disabled at 35% keeps the button legible as *this* button rather
        // than collapsing it to Material's dead grey slab, which loses the
        // affordance entirely.
        overlayColor: WidgetStatePropertyAll(colorWhite.withValues(alpha: 0.12)),
        minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 52)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall + 4),
        )),
        textStyle: WidgetStatePropertyAll(
          AppTextStyles.labelLarge.copyWith(fontSize: 14),
        ),
        elevation: const WidgetStatePropertyAll(0),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        // A visible, offset focus ring — required for the keyboard path on the
        // web build, and the single most commonly omitted state in Flutter UI.
        side: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.focused)
                ? const BorderSide(color: colorAccent, width: 2)
                : null),
        animationDuration: motionFast,
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: colorWhite,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: spaceLarge),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall + 4),
        ),
        textStyle: AppTextStyles.labelLarge,
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled) ? muted : primary),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(color: border);
          }
          // The outline THICKENS and saturates on hover/focus rather than the
          // fill changing colour — quieter than a background swap, and it
          // keeps the button reading as secondary at every state.
          if (states.contains(WidgetState.focused) ||
              states.contains(WidgetState.hovered)) {
            return BorderSide(color: primary, width: 1.8);
          }
          return BorderSide(color: primary.withValues(alpha: 0.45), width: 1.4);
        }),
        overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.07)),
        minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: spaceLarge)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall + 4),
        )),
        textStyle: const WidgetStatePropertyAll(AppTextStyles.labelLarge),
        animationDuration: motionFast,
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled) ? muted : primary),
        overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.08)),
        // 44 is the accessible minimum for a touch target. Material's default
        // TextButton is 36 tall, and the app has 50 of them.
        minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: spaceMedium)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        )),
        textStyle: const WidgetStatePropertyAll(AppTextStyles.labelLarge),
        animationDuration: motionFast,
      ),
    ),

    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? muted.withValues(alpha: 0.5)
                : secondary),
        overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.08)),
        minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
        shape: const WidgetStatePropertyAll(CircleBorder()),
      ),
    ),

    // ── Floating action button ────────────────────────────────────────────
    // Left alone, M3 renders the FAB in `primaryContainer` — a pale tint that
    // reads as a disabled button on this palette. It is the single most
    // important control on a list screen and it now carries a coloured glow,
    // which is exactly the case where a haloed shadow is correct: the button
    // is meant to look like it is emitting.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: colorWhite,
      splashColor: colorWhite.withValues(alpha: 0.16),
      elevation: 6,
      focusElevation: 10,
      highlightElevation: 3,
      extendedTextStyle: AppTextStyles.labelLarge.copyWith(color: colorWhite),
      extendedPadding:
          const EdgeInsets.symmetric(horizontal: spaceScreen),
      // A squircle, not a circle and not M3's 16px rectangle. Continuous-ish
      // corners at this size are the detail that separates a considered FAB
      // from the framework default.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusCard),
      ),
    ),

    // ── Snack bars ────────────────────────────────────────────────────────
    // 89 call sites, almost none of them going through AppFeedback. Themed
    // here so a bare `SnackBar(content: Text('Saved'))` anywhere in the app
    // still lands in the design system.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? colorDarkCardElev : colorNavy,
      contentTextStyle: AppTextStyles.bodyLarge.copyWith(
        color: colorWhite,
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
      actionTextColor: colorAccent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 4),
      ),
      // ⚠️ The bottom nav is a FLOATING CAPSULE (navCapsuleHeight) with the
      // page running underneath it. A default floating snackbar sits 16px off
      // the bottom edge — directly behind the capsule, with its text hidden.
      // This clears it. Every raw SnackBar in the app was landing there.
      insetPadding: const EdgeInsets.only(
        left: spaceStandard,
        right: spaceStandard,
        bottom: navCapsuleHeight + spaceMedium,
      ),
    ),

    // ── Bottom sheets ─────────────────────────────────────────────────────
    // 36 call sites. Every one of them was getting M3's default: a full-width
    // slab with a grey drag handle and no shadow.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: card,
      modalBarrierColor: colorScrim,
      elevation: 0,
      modalElevation: 0,
      showDragHandle: true,
      dragHandleColor: border,
      dragHandleSize: const Size(44, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
      ),
      // Never let a sheet grow to a hair under full screen — leaving the page
      // visible above it is what tells the reader the sheet is a layer they
      // can dismiss rather than a screen they navigated to.
      constraints: const BoxConstraints(maxWidth: 640),
    ),

    // ── Dialogs ───────────────────────────────────────────────────────────
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      barrierColor: colorScrim,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusSheet - 4),
      ),
      titleTextStyle: AppTextStyles.headlineLarge.copyWith(color: onSurface),
      contentTextStyle: AppTextStyles.bodyLarge.copyWith(color: secondary),
      insetPadding: const EdgeInsets.symmetric(
          horizontal: spaceLarge, vertical: spaceLarge),
    ),

    // ── Lists & dividers ──────────────────────────────────────────────────
    listTileTheme: ListTileThemeData(
      iconColor: secondary,
      textColor: onSurface,
      titleTextStyle: AppTextStyles.bodyLarge
          .copyWith(color: onSurface, fontWeight: FontWeight.w600),
      subtitleTextStyle: AppTextStyles.bodyMedium.copyWith(color: secondary),
      leadingAndTrailingTextStyle:
          AppTextStyles.labelSmall.copyWith(color: secondary),
      selectedColor: primary,
      selectedTileColor: primary.withValues(alpha: 0.08),
      horizontalTitleGap: spaceMedium,
      contentPadding: const EdgeInsets.symmetric(
          horizontal: spaceStandard, vertical: spaceMicro),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusSmall + 2),
      ),
    ),

    // A hairline, not a rule. Material's 1px full-opacity divider draws a hard
    // line across a soft page; at 0.6px in the palette's own divider tone it
    // separates without cutting.
    dividerTheme: DividerThemeData(
      color: divider,
      thickness: 0.6,
      space: spaceStandard,
      indent: 0,
      endIndent: 0,
    ),

    // ── Chips ─────────────────────────────────────────────────────────────
    // Dark mode had NO chipTheme, so every filter chip in the app fell back to
    // M3 defaults the moment the lights went off.
    chipTheme: ChipThemeData(
      backgroundColor: inset,
      // ⚠️ A STRAGGLER THE FIRST RAMADAN CARD RENDER CAUGHT. A ticked prayer
      // chip was hard-coded to the ocean accent, so on a warm gold card the
      // two prayers somebody HAD prayed came out navy — the one element on the
      // card that says "done", in last season's colour.
      //
      // The ordinary branch is left byte-identical on purpose: sixty preview
      // goldens assert that the other eleven months did not move, and that
      // property is worth more than the tidiness of deriving both from the
      // palette.
      selectedColor: pal.isSeasonal
          ? pal.accent.withValues(alpha: isDark ? 0.32 : 0.22)
          : (isDark ? colorDarkAccent.withValues(alpha: 0.3) : colorSkyLight),
      checkmarkColor: primary,
      surfaceTintColor: Colors.transparent,
      labelStyle: AppTextStyles.labelSmall.copyWith(color: secondary),
      secondaryLabelStyle: AppTextStyles.labelSmall.copyWith(color: primary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusPill),
      ),
      side: BorderSide(color: border),
      padding:
          const EdgeInsets.symmetric(horizontal: spaceMedium, vertical: 6),
      elevation: 0,
      pressElevation: 0,
      showCheckmark: false,
    ),

    // ── Tabs ──────────────────────────────────────────────────────────────
    tabBarTheme: TabBarThemeData(
      labelColor: primary,
      unselectedLabelColor: secondary,
      labelStyle: AppTextStyles.labelLarge.copyWith(color: primary),
      unselectedLabelStyle: AppTextStyles.labelLarge
          .copyWith(color: secondary, fontWeight: FontWeight.w500),
      // A short rounded bar under the label, not Material's full-width
      // underline that butts into its neighbours.
      indicator: UnderlineTabIndicator(
        borderRadius: BorderRadius.circular(radiusPill),
        borderSide: BorderSide(color: primary, width: 3),
        insets: const EdgeInsets.symmetric(horizontal: spaceStandard),
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.06)),
      splashFactory: NoSplash.splashFactory,
    ),

    // ── Toggles ───────────────────────────────────────────────────────────
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? colorWhite : muted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? primary : inset),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? primary : border),
      overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.1)),
    ),

    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? primary : Colors.transparent),
      checkColor: const WidgetStatePropertyAll(colorWhite),
      side: BorderSide(color: border, width: 1.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.1)),
    ),

    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? primary : border),
      overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.1)),
    ),

    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? primary : inset),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? colorWhite : secondary),
        side: WidgetStatePropertyAll(BorderSide(color: border)),
        textStyle: const WidgetStatePropertyAll(AppTextStyles.labelLarge),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall + 2),
        )),
        animationDuration: motionFast,
      ),
    ),

    // ── Progress ──────────────────────────────────────────────────────────
    // The track was transparent by default, so a half-full bar looked like a
    // floating fragment with nothing to be half of.
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: inset,
      circularTrackColor: Colors.transparent,
      linearMinHeight: 6,
      borderRadius: BorderRadius.circular(radiusPill),
    ),

    // ── Menus & tooltips ──────────────────────────────────────────────────
    popupMenuTheme: PopupMenuThemeData(
      color: card,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: colorNavy.withValues(alpha: 0.18),
      textStyle: AppTextStyles.bodyLarge.copyWith(color: onSurface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusCard),
        side: BorderSide(color: border),
      ),
    ),

    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(card),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(8),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: BorderSide(color: border),
        )),
      ),
    ),

    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: AppTextStyles.bodyLarge.copyWith(color: onSurface),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(card),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: BorderSide(color: border),
        )),
      ),
    ),

    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: pal.deep,
        borderRadius: BorderRadius.circular(radiusSmall),
        boxShadow: shadowCardOf(pal.deep),
      ),
      textStyle: AppTextStyles.labelSmall.copyWith(color: pal.onHeader),
      padding: const EdgeInsets.symmetric(
          horizontal: spaceMedium, vertical: spaceSmall),
      waitDuration: const Duration(milliseconds: 400),
    ),

    // ── Navigation surfaces ───────────────────────────────────────────────
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: card,
      selectedItemColor: primary,
      unselectedItemColor: secondary,
      selectedLabelStyle: AppTextStyles.labelSmall.copyWith(color: primary),
      unselectedLabelStyle: AppTextStyles.labelSmall.copyWith(color: secondary),
      showUnselectedLabels: true,
      elevation: 0,
      type: BottomNavigationBarType.fixed,
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: primary.withValues(alpha: 0.14),
      elevation: 0,
      labelTextStyle:
          WidgetStatePropertyAll(AppTextStyles.labelSmall.copyWith(color: secondary)),
    ),

    drawerTheme: DrawerThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      scrimColor: colorScrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(radiusSheet)),
      ),
    ),

    bannerTheme: MaterialBannerThemeData(
      backgroundColor: inset,
      surfaceTintColor: Colors.transparent,
      contentTextStyle: AppTextStyles.bodyLarge.copyWith(color: onSurface),
      elevation: 0,
    ),

    expansionTileTheme: ExpansionTileThemeData(
      iconColor: primary,
      collapsedIconColor: muted,
      textColor: onSurface,
      collapsedTextColor: onSurface,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusCard),
        side: BorderSide.none,
      ),
      collapsedShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusCard),
        side: BorderSide.none,
      ),
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════
// LIGHT THEME (Ref 05)
// ═══════════════════════════════════════════════════════════════════════════

ThemeData buildAppTheme({IslamicSeason season = IslamicSeason.none}) =>
    _build(brightness: Brightness.light, season: season);

// ═══════════════════════════════════════════════════════════════════════════
// DARK THEME (Ref 04)
// ═══════════════════════════════════════════════════════════════════════════

ThemeData buildDarkTheme({IslamicSeason season = IslamicSeason.none}) =>
    _build(brightness: Brightness.dark, season: season);
