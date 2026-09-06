@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/widgets/app_header.dart';
import 'package:muqaddim/widgets/section_header.dart';

import '../support/preview_fonts.dart';

/// The page transition, frozen mid-flight so it can be LOOKED at.
///
/// ── ⚠️ WHY A GOLDEN OF A HALF-FINISHED ANIMATION ──────────────────────────
/// `_RiseFadeTransition` is the one piece of motion every navigation in this
/// app goes through, and it is the only part of the design system that cannot
/// be reviewed from a finished frame — at rest it is invisible, and at 100% it
/// is just the destination screen. The interesting state is the middle.
///
/// The owner asked whether the "curtain" feeling on back-navigation was real
/// and whether it could be made more deliberate. This is how that question
/// gets answered with a picture instead of an adjective.
///
/// Pumped to 60ms of the 300ms `MaterialPageRoute` duration. NOT half: at
/// 150ms `curveEmphasized` is already ~90% resolved and there is nothing left
/// to see, which is itself the finding — the motion is over almost before it
/// starts. 60ms is where the overlap is legible.
void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('page transition — mid-flight', (tester) async {
    tester.view.physicalSize = const Size(1170, 1600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final nav = GlobalKey<NavigatorState>();

    await tester.pumpWidget(MaterialApp(
      navigatorKey: nav,
      theme: buildAppTheme(),
      debugShowCheckedModeBanner: false,
      home: const _Page(title: 'More', tone: _Tone.leaving),
    ));
    await tester.pumpAndSettle();

    // Push the destination, then stop halfway.
    nav.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => const _Page(title: 'Dashboard', tone: _Tone.arriving),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview/page_transition_mid.png'),
    );
  });
}

enum _Tone { leaving, arriving }

/// Two obviously different screens, so the overlap is legible in one frame.
class _Page extends StatelessWidget {
  final String title;
  final _Tone tone;

  const _Page({required this.title, required this.tone});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(title: title),
      body: ListView(
        children: [
          SectionHeader(title: tone == _Tone.leaving ? 'Leaving' : 'Arriving'),
          for (var i = 0; i < 6; i++)
            Container(
              height: 64,
              margin: const EdgeInsets.fromLTRB(
                  spaceScreen, 0, spaceScreen, spaceMedium),
              decoration: BoxDecoration(
                color: context.cardSurface,
                borderRadius: BorderRadius.circular(radiusCard),
                border: Border.all(color: context.hairline),
              ),
              child: Center(
                child: Text('$title row $i',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: context.textSecondary)),
              ),
            ),
        ],
      ),
    );
  }
}
