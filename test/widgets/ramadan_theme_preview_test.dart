@Tags(['preview'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/features/utilities/islamic_date_screen.dart';
import '../support/preview_fonts.dart';

/// The Ramadan palette, on a real screen, in both brightnesses.
///
/// The Islamic date screen is the honest test surface: it has a hero card, a
/// page ground, a bordered card, body and secondary text, an accent used as a
/// fill and again as a hairline, and a list of AppCards — which is most of the
/// vocabulary the rest of the app is built from. If Ramadan reads here it
/// reads on a dashboard.
void main() {
  setUpAll(loadPreviewFonts);
  setUp(() async {
    Hive.init(Directory.systemTemp.createTempSync('muq_ramadan').path);
    await Hive.openBox('settings');
  });
  tearDown(() async => Hive.deleteFromDisk());

  // ⚠️ ALL FOUR AT THE SAME SIZE, WHICH IS THE POINT. These exist to be
  // compared, and frames of different heights make the eye read a difference
  // in crop as a difference in design.
  for (final (name, theme) in [
    ('ordinary_day', buildAppTheme()),
    ('ordinary_night', buildDarkTheme()),
    ('day', buildAppTheme(season: IslamicSeason.ramadan)),
    ('night', buildDarkTheme(season: IslamicSeason.ramadan)),
  ]) {
    testWidgets('ramadan — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2100);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: theme,
        darkTheme: theme,
        home: const IslamicDateScreen(),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../preview/ramadan_$name.png'),
      );
    });
  }
}
