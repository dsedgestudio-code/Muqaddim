@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/features/shared/season_greeting.dart';
import '../support/preview_fonts.dart';

/// The greeting, caught at several moments of its arrival.
///
/// ⚠️ A GOLDEN OF A MOVING SCREEN IS A FRAME, NOT A VERDICT. These prove the
/// composition — the moon in its corner, three lanterns at three depths, the
/// skyline meeting the foot, the type stacked and legible over all of it — and
/// they prove the sequence, because a frame at 600ms must NOT contain what a
/// frame at 3s does. What they cannot show is whether it feels good, which
/// needs a device.
void main() {
  setUpAll(loadPreviewFonts);

  Future<void> open(
    WidgetTester tester,
    IslamicSeason season, {
    bool reducedMotion = false,
  }) async {
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(season: season),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reducedMotion),
          child: SeasonGreetingScreen(season: season),
        ),
      ),
    ));
  }

  /// Advance the scene by [ms], in real frames.
  ///
  /// ⚠️ NOT ONE `pump(Duration(milliseconds: ms))`. That advances the test
  /// clock in a single jump, which drives an `AnimationController` this widget
  /// owns but NOT the ones `flutter_animate` creates per effect — the first
  /// version of this file did exactly that and every golden came out as a
  /// beautiful empty sky with no words on it, because all five fades were
  /// still sitting at zero. Sixty-hertz frames drive everything.
  ///
  /// `pumpAndSettle` is not an option either: the ambient loop repeats for
  /// ever, so settling never returns.
  Future<void> advance(WidgetTester tester, int ms) async {
    for (var elapsed = 0; elapsed < ms; elapsed += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Ramadan, through its arrival.
  for (final (label, ms) in [
    ('600ms', 600),
    ('1600ms', 1600),
    ('3000ms', 3000),
  ]) {
    testWidgets('ramadan greeting at $label', (tester) async {
      await open(tester, IslamicSeason.ramadan);
      await tester.pump();
      await advance(tester, ms);

      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('../preview/greeting_ramadan_$label.png'));
    });
  }

  testWidgets('eid greeting, fully arrived', (tester) async {
    await open(tester, IslamicSeason.eidUlFitr);
    await tester.pump();
    await advance(tester, 3000);

    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/greeting_eid.png'));
  });

  testWidgets('reduced motion still gets the whole scene', (tester) async {
    // ⚠️ NOTHING IS TAKEN AWAY, ONLY THE TRAVEL. The moon, the lanterns, the
    // skyline and the glow are all here; they simply did not move to get here.
    // A reduced-motion greeting that is a blank screen with one line of text
    // would be punishing somebody for an accessibility setting.
    await open(tester, IslamicSeason.ramadan, reducedMotion: true);
    await tester.pump();
    await advance(tester, 3000);

    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/greeting_reduced_motion.png'));
  });
}
