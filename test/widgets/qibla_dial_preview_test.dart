@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/features/utilities/qibla_screen.dart';
import '../support/preview_fonts.dart';

/// The Qibla dial in every palette it can be read in.
///
/// ⚠️ THE ONE SCREEN THE DEVICE SUITE CANNOT REACH. The compass needs a
/// magnetometer, so no test host and no desktop build ever shows this — which
/// is exactly why it is the screen most likely to be left behind wearing last
/// season's colours. `QiblaDial` is pure (heading in, picture out), so the
/// rose, the ring and the Kaaba marker can be rendered without one.
///
/// Aligned and searching are both here because the ring changes colour between
/// them: `colorSuccess` when you are pointing at the Kaaba, the theme's accent
/// while you are still turning. Green is a FIXED meaning and does not follow
/// the season — "you are aligned" must not become gold in Ramadan and mean
/// something else in Shawwal.
void main() {
  setUpAll(loadPreviewFonts);

  for (final (name, theme) in [
    ('ordinary_light', buildAppTheme()),
    ('ordinary_dark', buildDarkTheme()),
    ('ramadan_day', buildAppTheme(season: IslamicSeason.ramadan)),
    ('ramadan_night', buildDarkTheme(season: IslamicSeason.ramadan)),
  ]) {
    testWidgets('qibla dial — $name', (tester) async {
      // ⚠️ PHYSICAL PIXELS. `physicalSize` is divided by the device pixel
      // ratio to get the logical size the widgets are laid out in — the first
      // draft asked for 900×1000 physical at 3.0, which is 300×333 logical,
      // and two 250pt dials do not fit in 300pt. 1170×840 at 3.0 is a 390×280
      // phone.
      tester.view.physicalSize = const Size(1170, 840);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        home: Theme(
          data: theme,
          child: Builder(
            builder: (context) => Scaffold(
              backgroundColor: context.pageSurface,
              body: const Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    SizedBox(
                      width: 170,
                      height: 170,
                      // Still turning: the ring is the theme's accent.
                      child: QiblaDial(
                        heading: -35,
                        qiblahFromNorth: 255,
                        isAligned: false,
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      height: 170,
                      // Pointing at it: green, in every season.
                      child: QiblaDial(
                        heading: -255,
                        qiblahFromNorth: 255,
                        isAligned: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../preview/qibla_$name.png'),
      );
    });
  }
}
