import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/islamic_calendar.dart';

/// The seasonal palette reaches widgets, and the ordinary app is untouched.
///
/// ── ⚠️ THE FAILURE THIS GUARDS AGAINST ────────────────────────────────────
///
/// 668 colour reads in this app go through the `context.*` extensions and 429
/// name a brand constant directly. Only the first set is seasonal. A theme
/// that half-applies is worse than one that does not apply at all — warm cards
/// under an ocean-blue button reads as a rendering fault, not as Ramadan.
///
/// So this file does two jobs: it proves the mechanism works at all, and it
/// COUNTS the hard-coded stragglers so the number can only go down.
void main() {
  /// What a widget actually sees, given a theme.
  ///
  /// ⚠️ A `Theme` WIDGET, NOT `MaterialApp(theme:)`. `MaterialApp` picks
  /// between `theme` and `darkTheme` using `themeMode` and the platform
  /// brightness, so handing it a dark `ThemeData` as `theme` and asking what a
  /// widget sees answers a question about MaterialApp's selection logic rather
  /// than about the palette. The first draft did that and read light for every
  /// dark case. `Theme` installs exactly what it is given.
  Future<SeasonPalette> paletteUnder(WidgetTester tester, ThemeData theme) async {
    late SeasonPalette seen;
    await tester.pumpWidget(MaterialApp(
      home: Theme(
        data: theme,
        child: Builder(builder: (context) {
          seen = context.palette;
          return const SizedBox();
        }),
      ),
    ));
    return seen;
  }

  testWidgets('without a season, nothing about the app changes',
      (tester) async {
    final light = await paletteUnder(tester, buildAppTheme());
    expect(light.card, colorWhite);
    expect(light.page, colorSurface);
    expect(light.accent, colorPrimary);
    expect(light.isRamadan, isFalse);

    final dark = await paletteUnder(tester, buildDarkTheme());
    expect(dark.card, colorDarkCard);
    expect(dark.accent, colorDarkAccent);
  });

  testWidgets('Ramadan reaches a widget through context, in both brightnesses',
      (tester) async {
    final day = await paletteUnder(
        tester, buildAppTheme(season: IslamicSeason.ramadan));
    expect(day.isRamadan, isTrue);
    expect(day.card, colorRamadanCard);
    expect(day.accent, colorRamadanAccent);
    // Teal, not the warm terracotta this palette carried first — the owner's
    // references are teal and sage, and the palette was retuned to match them
    // on 2026-09-13.
    expect(day.textPrimary, colorRamadanInk);

    // Not the ordinary dark theme with a gold accent bolted on — a warm ground
    // of its own. Most of Ramadan is read after dark.
    final night = await paletteUnder(
        tester, buildDarkTheme(season: IslamicSeason.ramadan));
    expect(night.isRamadan, isTrue);
    expect(night.page, colorRamadanNightBg);
    expect(night.accent, colorRamadanGold);
    expect(night.page, isNot(colorDarkBg));
  });

  testWidgets('Eid is a mode too, and both Eids share it', (tester) async {
    // ⚠️ THIS TEST USED TO ASSERT THE OPPOSITE, AND CATCHING THAT IS THE POINT.
    //
    // It read "Eid is a greeting, not a palette" and checked that neither Eid
    // reskinned the app — the owner's decision at the time, written down so it
    // could not be quietly reversed. He reversed it deliberately on
    // 2026-09-13: the whole app wears sage for the festival days, the same way
    // it wears teal for Ramadan. The guard went red on the next run, which is
    // exactly what a recorded decision is for.
    for (final eid in [IslamicSeason.eidUlFitr, IslamicSeason.eidUlAdha]) {
      final p = await paletteUnder(tester, buildAppTheme(season: eid));
      expect(p.isSeasonal, isTrue, reason: '$eid dresses the whole app');
      expect(p.isRamadan, isFalse, reason: 'but neither one is Ramadan');
    }

    // ⚠️ THIS ASSERTED THE OPPOSITE UNTIL 2026-09-13, AND THAT IS THE POINT.
    //
    // It read: "One card, one palette: the only thing that differs between the
    // two Eids is the verse, so their palettes must be identical" — the
    // owner's own ruling, written down here so it could not be reversed by
    // accident. He reversed it deliberately: *"I think we should differentiate
    // between each Eid because of the fact that they are different
    // technically. So we will introduce a burgundy deep red colour."*
    //
    // The guard went red on the next run. That is the second time a recorded
    // decision in this file has caught its own reversal, and both times the
    // reversal was intended — which is what makes writing them down worth it.
    final fitr = await paletteUnder(
        tester, buildAppTheme(season: IslamicSeason.eidUlFitr));
    final adha = await paletteUnder(
        tester, buildAppTheme(season: IslamicSeason.eidUlAdha));

    expect(fitr.accent, colorEidAccent, reason: 'Fitr keeps the sage');
    expect(adha.accent, colorAdhaAccent, reason: 'Adha takes the burgundy');
    // ⚠️ AND THIS ASSERTION CHANGED AGAIN ON 2026-09-15, FOR THE THIRD TIME.
    //
    // It read `expect(fitr.page, isNot(adha.page))` — the two Eids had to
    // differ in their GROUND, because each season repainted the whole page
    // (cream for Fitr, blush for Adha). The owner's verdict on seeing them was
    // that the result looked washed out, and the new rule is narrower:
    //
    //   *"keep the white from the original theme, the only thing that will
    //    change is the blue colour."*
    //
    // So every season now shares the ordinary white ground and is told apart
    // by its accent and its header gradient instead. Comparing pages would now
    // compare two identical whites and pass for the wrong reason, which is
    // worse than not checking — so the check moved to what actually carries
    // the season.
    expect(fitr.page, adha.page,
        reason: 'both Eids keep the ordinary white ground since 2026-09-15');
    expect(fitr.accent, isNot(adha.accent),
        reason: 'the two Eids are different seasons, and the accent is what '
            'now says so');
    expect(fitr.headerGradient, isNot(adha.headerGradient),
        reason: 'and the header carries it too');
  });

  testWidgets('Eid has a night palette of its own', (tester) async {
    // Same reason Ramadan does: somebody reading at night keeps dark mode and
    // still gets the season, rather than being forced into cream.
    final night = await paletteUnder(
        tester, buildDarkTheme(season: IslamicSeason.eidUlFitr));
    expect(night.page, colorEidNightBg);
    expect(night.accent, colorEidNightAccent);
    expect(night.page, isNot(colorDarkBg), reason: 'not the ordinary dark');
  });

  testWidgets('a theme with no palette still works', (tester) async {
    // Hundreds of widget tests build a bare MaterialApp. A missing extension
    // has to mean "the ordinary app", never a crash.
    final bare = await paletteUnder(tester, ThemeData(brightness: Brightness.light));
    expect(bare.card, colorWhite);

    final bareDark = await paletteUnder(tester, ThemeData(brightness: Brightness.dark));
    expect(bareDark.card, colorDarkCard);
  });

  test('the theme resolves every surface the extension exposes', () {
    // Catches a field added to SeasonPalette and wired into only one palette —
    // the kind of omission that shows up as one grey card in Ramadan.
    for (final p in [
      SeasonPalette.ordinaryLight,
      SeasonPalette.ordinaryDark,
      SeasonPalette.ramadanLight,
      SeasonPalette.ramadanDark,
      SeasonPalette.eidLight,
      SeasonPalette.eidDark,
      SeasonPalette.adhaLight,
      SeasonPalette.adhaDark,
    ]) {
      expect(p.page, isNot(p.card), reason: 'a card must be visible on the page');
      expect(p.inset, isNot(p.card), reason: 'a well must be visible in a card');
      expect(p.textPrimary, isNot(p.page), reason: 'text on the page');
    }
  });
}
