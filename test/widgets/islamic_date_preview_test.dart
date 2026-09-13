@Tags(['preview'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/utilities/islamic_date_screen.dart';
import '../support/preview_fonts.dart';

/// The Islamic date screen, after the rebuild.
///
/// Reported as "different from the rest of the screens and is dogshit". The
/// cause was one value — the page drew the geometric pattern at 0.22 behind a
/// grid of numbers, where every other screen uses 0.06–0.08 on a hero surface
/// — plus a calendar floating on no surface at all and a third of a screen of
/// nothing under it. This golden is how that stays fixed.
void main() {
  setUpAll(loadPreviewFonts);
  setUp(() async {
    Hive.init(Directory.systemTemp.createTempSync('muq_hijri_preview').path);
    await Hive.openBox('settings');
  });
  tearDown(() async => Hive.deleteFromDisk());

  for (final (name, theme) in [
    ('light', buildAppTheme()),
    ('dark', buildDarkTheme()),
    ('ramadan', buildAppTheme()),
  ]) {
    testWidgets('islamic date — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: const IslamicDateScreen(),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Step to Ramadan on the light pass, so the ten-night band is actually
      // looked at rather than assumed. It is the densest state the grid has:
      // ten washed cells, a named observance on the 1st, and Fridays crossing
      // through it.
      if (name == "ramadan") {
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.byTooltip("Next month"));
          await tester.pumpAndSettle();
        }
      }

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../preview/islamic_date_$name.png'),
      );
    });
  }
}
