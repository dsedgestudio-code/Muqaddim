@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/widgets/app_bottom_nav.dart';

import '../support/preview_fonts.dart';

/// The More tab's ring, rendered so it can be LOOKED at.
///
/// The owner asked for "a small circle around it so it feels bespoke rather
/// than just a shitty design". A judgement like that is settled by looking,
/// not by reading the border width — so this draws the real nav for a Nazim,
/// with More unselected and then selected, in both themes.
Profile _nazim() => Profile(
      id: 'n1',
      fullName: 'Umer Khan',
      halqaId: 'h1',
      role: 'nazim',
      isCircleIncharge: false,
      isBazmIncharge: false,
      isPocketIncharge: false,
      department: 'general',
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  setUpAll(loadPreviewFonts);

  for (final (name, dark) in [('light', false), ('dark', true)]) {
    testWidgets('nav more ring — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 560);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: dark ? buildDarkTheme() : buildAppTheme(),
        home: Scaffold(
          backgroundColor: dark ? colorDarkBg : colorSurface,
          body: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // More NOT selected — the everyday state.
              AppBottomNav(
                  profile: _nazim(), currentIndex: 0, onTap: (_) {}),
              // More selected — the ring inside the tinted pill, which is
              // where a fixed grey would have gone muddy.
              AppBottomNav(
                  profile: _nazim(), currentIndex: 4, onTap: (_) {}),
            ],
          ),
        ),
      ));
      await tester.pumpAndSettle();

      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('../preview/nav_more_ring_$name.png'));
    });
  }
}
