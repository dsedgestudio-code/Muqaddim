---
name: Muqaddim
description: A navy-and-cyan Android-first operating app for Islami Jamiat Talaba, with one ceremonial night-sky surface.
colors:
  navy: "#03045E"
  ocean: "#0077B6"
  cyan: "#00B4D8"
  sky: "#90E0EF"
  ice: "#CAF0F8"
  navy-mid: "#004B87"
  white: "#FFFFFF"
  surface: "#F7FAFD"
  surface-elev: "#EDF4FA"
  border: "#E2EAF4"
  divider: "#EEF4F9"
  text-primary: "#03045E"
  text-secondary: "#5A6E85"
  text-muted: "#6B7C90"
  red: "#E63946"
  success: "#10B981"
  warning: "#F59E0B"
  scrim: "#03083C8C"
  dark-bg: "#02060E"
  dark-surface: "#080F1C"
  dark-card: "#0D1728"
  dark-card-elev: "#1B2C4A"
  dark-accent: "#2E7BE8"
  dark-accent-deep: "#0356C5"
  dark-text: "#E8EEF7"
  dark-text-secondary: "#9FB4D0"
  dark-text-muted: "#6F82A0"
  night: "#01021F"
  star-gold: "#FFF3C4"
  star-silver: "#D9E4F0"
  star-bronze: "#E0A878"
  night-dim: "#8FA3C4"
  night-note: "#DCE6F5"
typography:
  display:
    fontFamily: "Poppins, NotoNaskhArabic, sans-serif"
    fontSize: "28px"
    fontWeight: 700
    lineHeight: 1.18
    letterSpacing: "-0.6px"
  display-medium:
    fontFamily: "Poppins, NotoNaskhArabic, sans-serif"
    fontSize: "22px"
    fontWeight: 600
    lineHeight: 1.22
    letterSpacing: "-0.4px"
  headline:
    fontFamily: "Poppins, NotoNaskhArabic, sans-serif"
    fontSize: "18px"
    fontWeight: 600
    lineHeight: 1.3
    letterSpacing: "-0.2px"
  title:
    fontFamily: "Poppins, NotoNaskhArabic, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: 1.35
    letterSpacing: "-0.1px"
  body:
    fontFamily: "Inter, NotoNaskhArabic, sans-serif"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.45
  body-small:
    fontFamily: "Inter, NotoNaskhArabic, sans-serif"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 1.45
  label:
    fontFamily: "Inter, NotoNaskhArabic, sans-serif"
    fontSize: "13px"
    fontWeight: 600
    letterSpacing: "-0.05px"
  label-small:
    fontFamily: "Inter, NotoNaskhArabic, sans-serif"
    fontSize: "11px"
    fontWeight: 600
    letterSpacing: "0.3px"
  overline:
    fontFamily: "Inter, NotoNaskhArabic, sans-serif"
    fontSize: "11px"
    fontWeight: 600
    letterSpacing: "0.9px"
  number-large:
    fontFamily: "Poppins, NotoNaskhArabic, sans-serif"
    fontSize: "32px"
    fontWeight: 700
    lineHeight: 1.05
    letterSpacing: "-1px"
    fontFeature: "tnum"
  number-inline:
    fontFamily: "Poppins, NotoNaskhArabic, sans-serif"
    fontSize: "14px"
    fontWeight: 600
    letterSpacing: "-0.2px"
    fontFeature: "tnum"
  podium:
    fontFamily: "PlayfairDisplay, NotoNaskhArabic, serif"
    fontSize: "17px"
    fontWeight: 700
    letterSpacing: "-0.2px"
  arabic:
    fontFamily: "NotoNaskhArabic, serif"
    fontSize: "18px"
    fontWeight: 600
    lineHeight: 1.8
  ceremonial-year:
    fontFamily: "PlayfairDisplay, serif"
    fontSize: "38px"
    fontWeight: 700
    lineHeight: 1
    letterSpacing: "-0.8px"
  ceremonial-figure-name:
    fontFamily: "PlayfairDisplay, serif"
    fontSize: "30px"
    fontWeight: 700
    lineHeight: 1.15
    letterSpacing: "-0.4px"
  ceremonial-sentence:
    fontFamily: "Poppins, sans-serif"
    fontSize: "19px"
    fontWeight: 400
    lineHeight: 1.5
  ceremonial-figure:
    fontFamily: "Inter, sans-serif"
    fontSize: "30px"
    fontWeight: 600
    lineHeight: 1.5
  ceremonial-annotation:
    fontFamily: "Inter, sans-serif"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0.4px"
rounded:
  sm: "10px"
  field: "14px"
  card: "18px"
  tile: "22px"
  sheet: "28px"
  pill: "30px"
spacing:
  micro: "4px"
  sm: "8px"
  md: "12px"
  standard: "16px"
  screen: "20px"
  lg: "24px"
  xl: "32px"
  section: "40px"
components:
  card:
    backgroundColor: "{colors.white}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.card}"
    padding: "15px 16px"
  card-dark:
    backgroundColor: "{colors.dark-card}"
    textColor: "{colors.dark-text}"
    rounded: "{rounded.card}"
    padding: "15px 16px"
  button-primary:
    backgroundColor: "{colors.ocean}"
    textColor: "{colors.white}"
    typography: "{typography.label}"
    rounded: "{rounded.field}"
    height: "52px"
  button-outlined:
    backgroundColor: "transparent"
    textColor: "{colors.ocean}"
    typography: "{typography.label}"
    rounded: "{rounded.field}"
    height: "48px"
    padding: "0 24px"
  button-text:
    backgroundColor: "transparent"
    textColor: "{colors.ocean}"
    typography: "{typography.label}"
    rounded: "{rounded.sm}"
    height: "44px"
    padding: "0 12px"
  input:
    backgroundColor: "{colors.surface-elev}"
    textColor: "{colors.text-primary}"
    typography: "{typography.body-small}"
    rounded: "{rounded.field}"
    padding: "14px 16px"
  chip:
    backgroundColor: "{colors.surface-elev}"
    textColor: "{colors.text-secondary}"
    typography: "{typography.label-small}"
    rounded: "{rounded.pill}"
    padding: "6px 12px"
  chip-selected:
    backgroundColor: "{colors.ice}"
    textColor: "{colors.ocean}"
    typography: "{typography.label-small}"
    rounded: "{rounded.pill}"
    padding: "6px 12px"
  fab:
    backgroundColor: "{colors.ocean}"
    textColor: "{colors.white}"
    typography: "{typography.label}"
    rounded: "{rounded.card}"
    padding: "0 20px"
  snackbar:
    backgroundColor: "{colors.navy}"
    textColor: "{colors.white}"
    rounded: "{rounded.field}"
    padding: "14px 16px"
  medallion:
    backgroundColor: "{colors.ocean}"
    textColor: "{colors.white}"
    rounded: "{rounded.field}"
    size: "44px"
  section-header:
    backgroundColor: "transparent"
    textColor: "{colors.text-secondary}"
    typography: "{typography.overline}"
    padding: "32px 20px 8px 20px"
---

> ⚠️ **STALE IN ONE PLACE — read this first.**
>
> Every section describing the Year in Review as a *drenched night world* —
> the `#01021F` ground, the constellation plate, the point-light tokens —
> documents a direction the owner REJECTED, and the screen it described has
> been deleted. That surface was rebuilt on the product's own light palette
> (`colorSurface` ground, `colorNavy` ink, `colorBorder` hairline) as a
> numbered sequence on an arc.
>
> The rejection reason is recorded in TASTE/Color: a reference supplies
> structure, never colour, and inventing a considered neutral the product does
> not own is explicitly wrong here. The night ground was exactly that.
>
> The app-system sections below are unaffected and remain accurate.


# Design System: Muqaddim

## Overview

**Creative North Star: "The Lit Instrument"**

Muqaddim is one ramp of blue, lit rather than painted. Every colour on screen is a stop between deep imperial navy (`#03045E`) and electric cyan (`#00B4D8`), and depth — not hue — is what separates one element from the next. The app is dense in the way a working tool is dense: a dashboard carries a full-bleed gradient hero, a progress band, a cockpit tile grid and an activity list, and none of those bands share a seam. Light and dark are both shipped and both maintained; dark is not a tinted inversion but its own "Midnight Blue" ground (`#02060E`) with near-neutral lifts, so blue means something wherever it lands.

The system's discipline is that Material 3's defaults are never allowed to surface. Every colour role in the scheme is set, `surfaceTint` is transparent, the elevation overlay is off, and every common chrome component — snackbar, sheet, dialog, chip, tab, tooltip, nav — carries a house theme, so a screen that reaches for a bare `AlertDialog` inherits the system rather than reintroducing drift. Shadows are always two layers, always navy-tinted, never black.

One surface departs deliberately and completely: **the Year in Review** (`lib/features/shared/year_in_review_screen.dart`), a ceremonial star-chart world with its own ground, its own type roles and no cards, chips or panels at all. It governs exactly one screen and is recorded here as a scoped world, not as the app's identity.

**Key Characteristics:**
- One blue ramp; hue never separates decorative peers, depth does.
- Semantic red/amber/green sit deliberately off the ramp, and only where the colour carries meaning.
- Two-layer navy shadows in light; no drop shadows at all in dark.
- Bundled fonts only — no runtime font fetch, ever.
- Every layout survives 320dp at 1.6 text scale; there is a golden that proves it.

## Colors

A single navy→cyan ramp for everything decorative, a small off-ramp set for everything that means something, and two grounds (light `#F7FAFD`, dark `#02060E`) that never mix.

### Primary
- **Deep Imperial Navy** (`{colors.navy}`): headers, hero cards, the shadow tint, the light-mode snackbar body, and the light-mode primary text colour.
- **Ocean Blue** (`{colors.ocean}`): the light-mode action colour — filled buttons, FAB, active tabs, selected list tiles, inflow figures, and the ink ripple at 4–8% alpha.
- **Midnight Accent** (`{colors.dark-accent}`): dark mode's action colour. Neither `{colors.ocean}` nor the reference blue `{colors.dark-accent-deep}` clears body text on the dark ground; this is the same hue lifted until one token is safe as a fill *and* as a label.

### Secondary
- **Electric Cyan** (`{colors.cyan}`): highlights, badges, the focus ring on every field, the caret and selection wash, snackbar action text, the "live" accent. Never a large fill.
- **Soft Sky** (`{colors.sky}`) and **Icy Ice** (`{colors.ice}`): tints — selected chips, badge pills, achievement medallions, and the ceremonial world's own star colour.
- **Ocean Midpoint** (`{colors.navy-mid}`): the single stop in the middle of every navy→ocean gradient in the app, and Material's `tertiary` role, so a component reaching for a third hue lands on the ramp instead of inventing one.

### Neutral
- **Clean Canvas** (`{colors.surface}`) / **Inset Tint** (`{colors.surface-elev}`): the page, and the well cut into a card. A field, a filter row and a stat block sit *into* the surface, never on it.
- **Card White** (`{colors.white}`) / **Dark Card** (`{colors.dark-card}`): the surface content sits on.
- **Hairline** (`{colors.border}`) / **Divider** (`{colors.divider}`): 1px card outlines and 0.6px separations.
- **Slate Blue-Grey** (`{colors.text-secondary}`) / **Muted Grey** (`{colors.text-muted}`): the second and third text voices; in dark, `{colors.dark-text-secondary}` and `{colors.dark-text-muted}`.
- **Navy Scrim** (`{colors.scrim}`): behind every sheet, dialog and drawer. Never black at 50%, which reads as a cheap grey film over the page.

### Ceremonial (Year in Review only)
- **Night** (`{colors.night}`): the ground of the star chart, deeper than the app's own navy. The file states the reason and the code confirms it — a star painted at 5% alpha and a hairline at 14% both vanish on `#03045E`.
- **Star Gold** (`{colors.star-gold}`): first-place medals, the only warm light in the sky. **Silver** (`{colors.star-silver}`) and **Bronze** (`{colors.star-bronze}`) follow it.
- **Atlas Dim** (`{colors.night-dim}`) and **Note** (`{colors.night-note}`): annotation and note text on the night ground.

### Named Rules
**The One Ramp Rule.** Decorative peers separate by depth on the navy→cyan ramp, never by hue. The cockpit tiles were once violet, orange, gold and ember; they are now ramp stops and they separate better, because `#03045E` against `#00B4D8` is a bigger perceptual step than violet against orange — and it is a step the rest of the app already speaks.

**The Meaning-Only Rule.** `{colors.red}`, `{colors.warning}` and `{colors.success}` are the only off-ramp colours, and they appear *only* where the colour is the difference between overdue and fine, or delete and save. Rendering a destructive action in the same blue as a safe one is a legibility failure no palette purity pays for.

**The Never-Only-Colour Rule.** Colour never carries meaning alone. The constellation plate is decorative precisely because the notes below it are complete sentences; a medal's rank is a word, not a hue.

**The No-Lavender Rule.** Every Material 3 colour role is specified, including the ones nothing appears to use. Any unset role falls back to M3's baseline purple and leaks into components no screen file ever styled.

## Typography

**Display Font:** Poppins (bundled; Regular/Medium/SemiBold/Bold)
**Body & Data Font:** Inter (bundled; Regular/Medium/SemiBold — **no Bold**)
**Ceremonial Serif:** Playfair Display Bold (leaderboard podium names; the Year in Review's year and figure name)
**Script Fallback:** Noto Naskh Arabic, declared as `fontFamilyFallback` on every style in the scale

**Character:** A humanist sans doing two jobs — Poppins for anything that announces (headings, the big figures), Inter for anything that is read or counted. Playfair is the one ceremonial voice and appears on exactly two surfaces. Urdu and Arabic terms are set as-is in the same runs, which is why the Naskh fallback is on every role rather than on a special "Arabic" style.

### Hierarchy
- **Display** (Poppins 700, 28px, 1.18): the largest thing on a screen. **Display Medium** (600, 22px) for a sub-hero.
- **Headline** (Poppins 600, 18px, 1.3) / **Title** (Poppins 600, 16px, 1.35): section and card titles; also wired to `titleLarge`/`titleMedium`.
- **Body** (Inter 400, 15px, 1.45) and **Body Small** (Inter 400, 13px, 1.45): card subtitles and paragraph-length empty-state guidance. 1.45 leading, not 1.4 — this app's body copy is mostly two-line subtitles and short paragraphs, and tighter leading cramped the paragraphs while gaining nothing on the two-liners.
- **Label** (Inter 600, 13px) / **Label Small** (Inter 600, 11px, +0.3): chips, buttons, metadata.
- **Overline** (Inter 600, 11px, +0.9, uppercase): the rule above every section. Caps have no ascender/descender rhythm, so at 11px they clot without the extra tracking.
- **Numbers** (Poppins, 14px inline / 20px medium / 32px large, tabular figures): any number that can change or sits in a column.
- **Ceremonial** (Playfair 700 at 38px for the year and 30px for the figure's name; Poppins 19px for the sentences; Inter 600/30px for a figure; Inter 12px +0.4 for annotation).

### Named Rules
**The w600 Ceiling Rule.** No Inter style exceeds weight 600. There is no `Inter-Bold.ttf` in the bundle, so a `w700` on an Inter style silently resolves to 600 and the emphasis the code asked for never appears. Anything that must hit harder switches face to Poppins, which ships Bold.

**The Optical Tracking Rule.** Tracking is a function of size, not a constant: roughly −0.022em at 28px, easing to 0 around 15px, then positive below it. Large type at default tracking looks loose; 11px caps at default tracking clot.

**The Tabular Figures Rule.** Every number that can tick, or that sits in a column with other numbers, uses `FontFeature.tabularFigures()`. Proportional digits shift every character to the left of a value going 118 → 119 → 120.

**The Bundled Face Rule.** Fonts are bundled `.ttf` assets. `google_fonts` is deliberately not a dependency: a network fetch before first paint is not acceptable on the cheap Android phone this app targets.

## Layout

A single-column, full-bleed scroll on a 20px screen margin (`{spacing.screen}`), with the bottom nav as a floating 76px capsule the page runs underneath.

**Dashboards follow one fixed four-band shape: header → progress → cockpit → activity.** The header is a full-bleed navy→ocean gradient carrying the Bismillah, the Hijri date and the prayer strip; the progress band reports where the reader stands; the cockpit is a tile grid of destinations; activity is the list of what happened. Secondary screens wear `AppHeader`, the hero's quiet relative: same gradient, same khatam pattern, same corner treatment at a fraction of the height, with search fields and tab bars pinned *inside* the band rather than orphaned between a flat bar and the first row. The khatam overlay sits at 8% on a hero and 6% on the shorter band, so the two read at the same apparent texture.

Spacing is a rhythm of proximity, not padding: `{spacing.micro}` through `{spacing.xl}` inside a group, `{spacing.section}` between unrelated ones. Section headers are deliberately lopsided — 32px above, 8px below — because even padding is the most common spacing mistake in an app like this: it makes a heading belong to nothing.

### Named Rules
**The 320-at-1.6 Rule.** Every layout must survive a 320dp viewport at 1.6 text scale. This is enforced, not aspirational: `test/design_preview_test.dart` carries a golden for it.

**The Capsule Clearance Rule.** Anything floating at the bottom of the screen clears the 76px nav capsule plus `{spacing.md}`. A default floating snackbar sits 16px off the bottom edge — directly behind the capsule, with its text hidden.

**The 44px Target Rule.** No interactive control is shorter than 44px. Material's default `TextButton` is 36, and the app has fifty of them.

## Elevation & Depth

Light mode is lifted; dark mode is tonal. Depth in light comes from two-layer navy-tinted shadows — a tight contact shadow where the object meets the page, plus a wide ambient one that gives it apparent height. A single blurred drop is the flat CSS default and reads as a grey smudge. Both layers are navy, never black: a black shadow on a blue-white canvas turns the surrounding pixels grey and visibly desaturates the page.

In dark mode cards carry **no drop shadow at all**. A navy shadow on a near-black ground is invisible; separation there comes from the four-step near-neutral tonal ladder — ground `#02060E`, inset `#080F1C`, card `#0D1728`, border/elevated `#1B2C4A`.

### Shadow Vocabulary
- **Soft** (contact 3% / ambient 5%, y 2, blur 10): chips, pills, inline badges.
- **Card** (4% / 7%, y 6, blur 18): the standard lift — cockpit tiles, list cards, sheets.
- **Float** (7% / 16%, y 10, blur 28): the bottom nav capsule, FABs, the hero header.
- **Pressed** (3% / 4%, y 1, blur 6): a card under the finger, dropped nearly to the page.
- **Glow** (a single zero-offset coloured halo, 34% alpha, 16px blur): only for a surface that is genuinely emitting.

### Named Rules
**The Emitting-Only Glow Rule.** A haloed coloured shadow is legitimate only when the object is meant to read as a light source — the active FAB, the primary button, a lit medallion. Everywhere else a glow is decoration pretending to be elevation.

**The Press Is Physical Rule.** A press is scale (0.985) *and* a shadow collapse together, on `motionFast` (140ms). Scale alone reads as the card shrinking; shadow alone as the light changing. Together the card moves down.

## Shapes

Rounded, and the radius grows with the object: 10px on a small control, 14px on a field or button, 18px on a card, 22px on a cockpit tile, 28px on a sheet, 30px for a capsule pill. A radius that reads as generous on a 44px chip reads as almost-square across a 400px sheet, so the sheet gets more.

Cards are outlined *and* lifted: a 1px hairline in the border tone plus the card shadow. Dividers are 0.6px hairlines in the divider tone, never Material's 1px full-opacity rule, which cuts a soft page. Medallions are rounded squares at three fixed sizes (34 / 44 / 68px) sharing one glyph-to-box ratio, so a roster of faces and a roster of icons line up on the same edge. The FAB is a squircle at the card radius — not a circle, not M3's 16px rectangle.

The ceremonial world has no rectangles at all: a circle, twelve rim ticks, stroked hairlines, and a gradient horizon rule.

## Components

### Buttons
- **Shape:** softly rounded (14px), full-bleed by default for the primary.
- **Primary:** ocean fill, white label at Inter 600/14px, 52px tall, zero Material elevation but a coloured glow; it compresses under the finger.
- **Disabled:** the same ocean at 35% alpha, not Material's dead grey slab — it stays legible as *this* button rather than losing the affordance.
- **Focus:** a 2px cyan ring. Required for the keyboard path on the web build and the single most commonly omitted state in Flutter UI.
- **Outlined:** the outline thickens (1.4 → 1.8px) and saturates on hover/focus rather than the fill changing — quieter, and it keeps reading as secondary at every state.
- **Text:** ocean label, 44px minimum height, 8% ocean overlay.

### Chips
- **Style:** inset fill, hairline border, pill radius, Label Small in the secondary tone. No checkmark, no elevation.
- **Selected:** ice fill in light, dark accent at 30% in dark.

### Cards / Containers
- **Corner:** 16px (the card radius less 2, because the outline sits inside).
- **Background:** white in light, `{colors.dark-card}` in dark; a 1px hairline border in both.
- **Shadow:** the Card lift in light, none in dark.
- **Padding:** 16px horizontal, 15px vertical.
- **Optional accent stripe** on the leading edge, tinted red when the card is an alert.

### Inputs / Fields
- **Style:** a well, not a card — filled with the inset tone so the field sits *into* the surface, 1.2px hairline, 14px radius. Filling it with the same white as the card behind it left forms reading as wireframes.
- **Focus:** the border goes 2px cyan on both themes, so the focused field is findable from across the form.
- **Error:** 1.4px red, 2px when focused. Hint and helper text take the secondary tone, never the muted one.

### Navigation
- Bottom nav is a floating capsule (76px) over the page; the selected item takes the theme's action colour and labels are always shown.
- Tabs use a short rounded 3px underline inset by 16px, never Material's full-width rule that butts into its neighbours, and no splash.
- The app bar is opaque and flat at rest, and fades in a navy-tinted shadow only while content passes beneath it (`scrolledUnderElevation: 3`). The bar earns its edge only while it is overlapping something.

### Icon Medallion
The recurring identity object: a rounded square at 34 / 44 / 68px with a fixed glyph-to-box ratio and the size's own radius. Filled for an active or owned thing, tinted for a category, muted for inactive. Avatars clip a photo to the same size and radius and fall back to an initial in the same box.

### Motion
One clock for the whole app: 140ms press, 240ms state change, 420ms content arriving, 320ms routes, 45ms stagger between siblings in a list entrance. The house curve is `cubic-bezier(0.2, 0, 0, 1)` — enters fast, decelerates long. A spring curve `(0.34, 1.4, 0.64, 1)` adds overshoot for something pleased with itself (a badge unlocking, a value crossing its target) and never on layout, where overshoot on a card edge reads as a bug.

**The Transform-Only Transition Rule.** The route transition is a rise on the house curve with **no fade**. `FadeTransition` rasterises its child — here, the entire page — into an offscreen `saveLayer` every frame; on the cheap Android phones this app targets that is the difference between a transition and a stutter. A slide is a plain transform and costs nothing. If a fade is ever genuinely wanted, buy it with snapshotting.

**The Reduced-Motion Cut Rule.** `MediaQuery.disableAnimationsOf` is honoured by removing travel, not by shortening it. The route transition returns its child unanimated; the Year in Review jumps its controller to the finished plate on the first frame.

### Signature Surface: The Constellation (Year in Review only)
One screen, one world, deliberately unlike the rest of the furniture, with its own private tokens at the foot of its own file.

- **Ground:** `{colors.night}`, drenched. The surface *is* the night — nothing sits on a lighter plane, and there are no cards, chips or panels anywhere on it.
- **Form:** the year small at the top, then a full-width circular plate owning the screen — twelve month ticks on the rim, a seeded field of faint stars, and every dated moment of the reader's year placed by its own date and joined in order into one figure. The seed is the year itself, so the same person's sky is the same sky every time they open it.
- **Light is painted, not shadowed:** every star is a blurred halo plus a hard core; joins are 1.1px strokes at 45% sky; the graticule is 1px at 14%; the horizon is a gradient rule fading sky at 40% to transparent.
- **Type:** Playfair for the year (38px) and the figure's name (30px — larger than the year, because on a star chart the figure is the subject and the year is only when it was observed); Poppins for the sentences; Inter for figures and atlas annotation.
- **One controller** (2600ms) drives all three phases — the field settles, the reader's own stars arrive in the order the year happened, then the joins trace — so they can never drift apart.
- **Only action:** Close, top right, in cyan. Nothing is shareable and nothing is written back.

This world does not generalise. It is recorded so it can be maintained and so a future ceremonial surface has a precedent — not so its ground, its serif or its point-light are copied onto a working screen.

## Do's and Don'ts

### Do:
- **Do** separate decorative peers by depth on the navy→cyan ramp; six tiles from `#03045E` to `#90E0EF` read cleaner than six hues.
- **Do** use `{colors.red}`, `{colors.warning}` and `{colors.success}` only where the colour *is* the meaning.
- **Do** pair every colour signal with a word or a shape; the app must be readable in greyscale.
- **Do** pair scale and shadow on a press (0.985 + the pressed lift) on the 140ms step.
- **Do** give text on a gradient or coloured fill an explicit `.copyWith(color:)`. Inheriting means inheriting the *surface's* colour, and a hero band is not the surface.
- **Do** theme any new Material component in `lib/app/theme.dart` rather than styling it at the call site — that is what keeps 89 raw snackbars inside the system.
- **Do** hold every new layout to 320dp at 1.6 text scale and add its golden.
- **Do** use tabular figures for anything that ticks or sits in a column.

### Don't:
- **Don't** introduce a hue that is not on the ramp for decoration. The palette has no third hue by design, and `tertiary` points back at the ramp on purpose.
- **Don't** put `w700` on an Inter style; the bundle has no Inter Bold and the weight silently collapses to 600.
- **Don't** fetch a font at runtime.
- **Don't** use a black shadow, a single-layer shadow, or any drop shadow at all in dark mode.
- **Don't** put a coloured glow on anything that is not meant to read as emitting light.
- **Don't** set text that is read in `{colors.text-muted}` or `{colors.dark-text-muted}` — hints, placeholders and captions take the secondary tone. Muted is for disabled controls and icon tints, where the contrast minimum does not apply.
- **Don't** wrap a page in a `FadeTransition`.
- **Don't** float anything within 76px of the bottom edge without clearing the nav capsule.
- **Don't** carry the ceremonial world's ground, serif or point-light onto a working screen, and don't put a card, a chip or a panel onto the ceremonial one.

## Unverified

The finish reviewer's verdict was **ship**, scoped to deterministic preview goldens at one phone class (`.impeccable/review/phone-plate.png`, `phone-notes.png`, `phone-sparse.png`, `phone-320dp-1.6.png`). This machine has no emulator, and nothing below has been seen on hardware; each still owes a device pass:

- `AnnotatedRegion` status-bar and navigation-bar styling on the Year in Review.
- The Reduce Motion instant cut (the controller jumped to 1.0 on the first frame).
- Landscape orientation, on any screen.
- Tablet and any width above one phone class.

One code-vs-comment divergence is recorded rather than smoothed over: the `AppTextStyles` class doc states that **no** style sets a default text colour, but `bodyMedium`, `labelSmall` and `overline` hard-code the light-mode `{colors.text-secondary}`, and the hero and number styles hard-code white. The code wins. The rule as shipped is "no style sets the *primary* text colour"; the three secondary styles are safe only because `textTheme` overrides their colour per brightness, so a bare `AppTextStyles.overline` used outside the text theme renders a light-mode grey in dark mode. Treat that as a defect to fix, not as a pattern to copy.

The three decorative accent constants (`colorViolet`, `colorStreak`, `colorGold`) no longer describe their values; they were repointed at ramp stops and the names kept so the existing call sites read unchanged. Read the value, not the name.
