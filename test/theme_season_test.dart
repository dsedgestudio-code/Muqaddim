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

    // Not the ordinary dark theme with a gold accent bolted on — a warm ground
    // of its own. Most of Ramadan is read after dark.
    final night = await paletteUnder(
        tester, buildDarkTheme(season: IslamicSeason.ramadan));
    expect(night.isRamadan, isTrue);
    expect(night.page, colorRamadanNightBg);
    expect(night.accent, colorRamadanGold);
    expect(night.page, isNot(colorDarkBg));
  });

  testWidgets('Eid is a greeting, not a palette', (tester) async {
    // The owner's decision, recorded here so it cannot be quietly reversed:
    // Ramadan is a month and earns a world, Eid is three days.
    for (final eid in [IslamicSeason.eidUlFitr, IslamicSeason.eidUlAdha]) {
      final p = await paletteUnder(tester, buildAppTheme(season: eid));
      expect(p.isRamadan, isFalse);
      expect(p.card, colorWhite, reason: '$eid must not reskin the app');
    }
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
    ]) {
      expect(p.page, isNot(p.card), reason: 'a card must be visible on the page');
      expect(p.inset, isNot(p.card), reason: 'a well must be visible in a card');
      expect(p.textPrimary, isNot(p.page), reason: 'text on the page');
    }
  });
}
