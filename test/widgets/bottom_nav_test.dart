import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/widgets/app_bottom_nav.dart';

/// The nav capsule overflowed by 52–117px on EVERY tab of EVERY role at EVERY
/// phone width, and had done since it was written. Nothing caught it because
/// nothing ever laid it out at a real width — the design preview renders at
/// 390dp and does not include the nav.
///
/// A `RenderFlex overflowed` is reported by the framework as a test failure, so
/// simply laying the bar out at each width and tab IS the assertion.
Profile _p({
  String role = 'roofka',
  bool circleIc = false,
  bool bazmIc = false,
  bool pocketIc = false,
  String department = '',
}) =>
    Profile(
      id: 'p1',
      fullName: 'Test User',
      role: role,
      isCircleIncharge: circleIc,
      isBazmIncharge: bazmIc,
      isPocketIncharge: pocketIc,
      department: department,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  final roles = <String, Profile>{
    'nazim': _p(role: 'nazim'),
    'circle IC': _p(circleIc: true),
    'bazm IC': _p(bazmIc: true),
    'pocket IC': _p(pocketIc: true),
    'finance': _p(department: 'finance'),
    'library': _p(department: 'library'),
    'member': _p(),
  };

  // 320dp is the narrowest phone still in real use; 360 is the common cheap
  // Android; 412 a large one.
  const widths = [320.0, 360.0, 412.0];

  for (final entry in roles.entries) {
    final tabCount = AppBottomNav.itemsFor(entry.value).length;

    for (final width in widths) {
      for (var tab = 0; tab < tabCount; tab++) {
        testWidgets(
          '${entry.key} nav lays out at ${width.toInt()}dp on tab $tab',
          (tester) async {
            tester.view.physicalSize = Size(width * 3, 800 * 3);
            tester.view.devicePixelRatio = 3.0;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(MaterialApp(
              theme: buildAppTheme(),
              home: Scaffold(
                bottomNavigationBar: AppBottomNav(
                  profile: entry.value,
                  currentIndex: tab,
                  onTap: (_) {},
                  // A badge widens nothing, but it is drawn outside the icon's
                  // box and has its own history of clipping.
                  badges: {tab: 12},
                ),
              ),
            ));
            await tester.pumpAndSettle();
          },
        );
      }
    }
  }

  testWidgets('the label is dropped rather than clipped at large text sizes',
      (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: Scaffold(
          bottomNavigationBar: AppBottomNav(
            profile: _p(role: 'nazim'),
            currentIndex: 0,
            onTap: (_) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // Icons still there, label gone — the honest response to "I need bigger
    // type" in a fixed-height bar.
    expect(find.text('Dashboard'), findsNothing);
    expect(find.byIcon(Icons.dashboard_rounded), findsOneWidget);
  });
}
