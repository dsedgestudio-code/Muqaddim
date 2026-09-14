@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/widgets/more_tile.dart';
import '../support/preview_fonts.dart';

/// The appearance picker, open.
///
/// ⚠️ A SHEET IS THE SHAPE THIS SURFACE BREAKS IN. `showModalBottomSheet` caps
/// itself at 9/16 of the screen unless told otherwise, and five two-line tiles
/// under a heading and a caveat come to about 500dp — over the cap on an
/// ordinary phone. The overflow is a yellow stripe nobody sees in review,
/// because nobody opens the sheet in review. So it is opened here.
///
/// Both goldens are of the SAME sheet under two palettes: the picker is the
/// one screen where somebody is looking at the colours on purpose, so it has
/// to hold up in a season as well as out of one.
void main() {
  setUpAll(loadPreviewFonts);

  Future<void> open(WidgetTester tester, ThemeData theme) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        home: Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Builder(
              builder: (inner) => Center(
                child: TextButton(
                  onPressed: () => pickSeasonTheme(inner, ref),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the picker, ordinary palette', (tester) async {
    await open(tester, buildAppTheme());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../preview/theme_picker_ordinary.png'),
    );
  });

  testWidgets('the picker, in Ramadan', (tester) async {
    await open(tester, buildAppTheme(season: IslamicSeason.ramadan));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../preview/theme_picker_ramadan.png'),
    );
  });
}
