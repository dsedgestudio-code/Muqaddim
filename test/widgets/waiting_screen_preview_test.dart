@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/nazim/waiting_screen.dart';
import 'package:muqaddim/models/waiting_member.dart';
import 'package:muqaddim/providers/nazim_provider.dart';

import '../support/preview_fonts.dart';

/// The Waiting screen, rendered so it can be looked at.
///
/// ⚠️ IT WAS BUILT WITH TESTS AND NO GOLDEN, which the owner noticed. The
/// tests assert the two buttons are reachable at 320dp and that no decline
/// exists — both worth having, and neither shows what the screen LOOKS like.
/// A ceremony-free admin list still has to be looked at once.
WaitingMember _p(
  String name, {
  String? askedFor,
  String rank = 'member',
  int days = 3,
}) =>
    WaitingMember(
      profileId: name,
      fullName: name,
      phone: '0300 1234567',
      rank: rank,
      registeredAt: DateTime.now().subtract(Duration(days: days)),
      askedFor: askedFor,
      askedAt: askedFor == null
          ? null
          : DateTime.now().subtract(Duration(days: days)),
      requestId: askedFor == null ? null : 'r-$name',
    );

void main() {
  setUpAll(loadPreviewFonts);

  for (final (name, dark) in [('light', false), ('dark', true)]) {
    testWidgets('waiting screen — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2100);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(
        overrides: [
          waitingMembersProvider.overrideWith((ref) => [
                // Asked for a circle: both actions.
                _p('محمد حسان', askedFor: 'سرکل مکی', days: 12),
                // Already a Rufqa: appointable, nothing to promote.
                _p('Bilal Ahmed',
                    askedFor: 'سرکل جامع', rank: 'roofka', days: 5),
                // Registered but has not picked a circle: no Take them in.
                _p('Muhammad Umer', days: 0),
              ]),
        ],
        child: MaterialApp(
          theme: dark ? buildDarkTheme() : buildAppTheme(),
          debugShowCheckedModeBanner: false,
          home: const WaitingScreen(),
        ),
      ));
      await tester.pumpAndSettle();

      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('../preview/waiting_screen_$name.png'));
    });
  }

  testWidgets('waiting screen — nobody waiting', (tester) async {
    tester.view.physicalSize = const Size(1170, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [waitingMembersProvider.overrideWith((ref) => const [])],
      child: MaterialApp(
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        home: const WaitingScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../preview/waiting_screen_empty.png'));
  });
}
