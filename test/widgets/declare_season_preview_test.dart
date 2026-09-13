@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/core/season_window.dart';
import 'package:muqaddim/features/nazim/declare_season_screen.dart';
import 'package:muqaddim/providers/settings_provider.dart';
import '../support/preview_fonts.dart';

/// The Nazim's moon screen, in both states that matter.
///
/// Nothing declared is the state it lives in eleven months a year — every row
/// reads "Predicted", and the screen's whole job is to say that is fine. The
/// declared state is the one moment it is used.
void main() {
  setUpAll(loadPreviewFonts);

  Future<void> pump(
    WidgetTester tester, {
    required SeasonDeclarations decl,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = const Size(1170, 2200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        seasonDeclarationsProvider.overrideWithValue(decl),
        currentSeasonProvider.overrideWithValue(
          decl.ramadanStart == null
              ? IslamicSeason.none
              : IslamicSeason.ramadan,
        ),
      ],
      child: MaterialApp(
        theme: theme,
        darkTheme: theme,
        home: const DeclareSeasonScreen(),
      ),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  testWidgets('nothing declared — the ordinary state', (tester) async {
    await pump(tester, decl: noDeclarations, theme: buildAppTheme());
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/declare_season_predicted.png'));
  });

  testWidgets('Ramadan declared — the app is wearing it', (tester) async {
    await pump(
      tester,
      decl: (
        ramadanStart: DateTime.now().add(const Duration(days: 2)),
        eidUlFitr: null,
        eidUlAdha: null,
      ),
      theme: buildAppTheme(season: IslamicSeason.ramadan),
    );
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/declare_season_declared.png'));
  });
}
