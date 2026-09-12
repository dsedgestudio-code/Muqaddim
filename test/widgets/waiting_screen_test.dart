import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/nazim/waiting_screen.dart';
import 'package:muqaddim/models/waiting_member.dart';
import 'package:muqaddim/providers/nazim_provider.dart';

/// The Waiting screen, at the size that breaks things.
///
/// ⚠️ 320dp AT 1.6 TEXT SCALE IS THIS PROJECT'S BINDING CONSTRAINT, and this
/// card is the reason it needed testing: "Make Rufqa" and "Take them in"
/// cannot share a line there, and a `Row` of two `Expanded` buttons clips its
/// labels rather than wrapping them. The card drops to a stacked layout below
/// that width, and this is what proves it — a `findsOneWidget` on the button
/// would pass either way.
WaitingMember _person({
  String name = 'Muhammad Umer',
  String? askedFor = 'سرکل مکی',
  String rank = 'member',
}) =>
    WaitingMember(
      profileId: 'p1',
      fullName: name,
      phone: '0300 1234567',
      rank: rank,
      registeredAt: DateTime.now().subtract(const Duration(days: 12)),
      askedFor: askedFor,
      askedAt: askedFor == null
          ? null
          : DateTime.now().subtract(const Duration(days: 9)),
      requestId: askedFor == null ? null : 'r1',
    );

Future<void> _pump(
  WidgetTester tester,
  List<WaitingMember> people, {
  Size size = const Size(390, 844),
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(size.width * 3, size.height * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      waitingMembersProvider.overrideWith((ref) => people),
    ],
    child: MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: const WaitingScreen(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('both actions are readable at 320dp and 1.6 text scale',
      (tester) async {
    // A RenderFlex overflow throws during layout and pumpAndSettle surfaces
    // it, so reaching the assertions at all is half the test.
    await _pump(tester, [_person()],
        size: const Size(320, 568), scale: 1.6);

    expect(find.text('Make Rufqa'), findsOneWidget);
    expect(find.text('Take them in'), findsOneWidget);

    // ⚠️ STACKED, NOT SIDE BY SIDE. If these ever share a vertical band again
    // at this size, the labels are being clipped and the layout has regressed
    // to the Row it is written to avoid.
    final promote = tester.getRect(find.text('Make Rufqa'));
    final accept = tester.getRect(find.text('Take them in'));
    expect(accept.top, greaterThanOrEqualTo(promote.bottom),
        reason: 'the two buttons are on one line at 320dp/1.6, where they do '
            'not fit');
  });

  testWidgets('side by side on a normal phone', (tester) async {
    await _pump(tester, [_person()]);
    final promote = tester.getRect(find.text('Make Rufqa'));
    final accept = tester.getRect(find.text('Take them in'));
    expect(accept.left, greaterThan(promote.left));
    expect((accept.center.dy - promote.center.dy).abs(), lessThan(2),
        reason: 'on a 390dp phone the two actions should share a line');
  });

  testWidgets('somebody who has picked no circle gets no Take them in',
      (tester) async {
    // ⚠️ THE ABSENT BUTTON IS THE FEATURE. There is nothing to take them into,
    // and a disabled button would invite a tap that can never work.
    await _pump(tester, [_person(askedFor: null)]);

    expect(find.text('Has not picked a circle yet'), findsOneWidget);
    expect(find.text('Take them in'), findsNothing);
    expect(find.text('Make Rufqa'), findsOneWidget);
  });

  testWidgets('an unplaced Rufqa is badged and is not offered promotion',
      (tester) async {
    await _pump(tester, [_person(rank: 'roofka')]);

    expect(find.text('Rufqa'), findsOneWidget);
    expect(find.text('Make Rufqa'), findsNothing);
    expect(find.text('Take them in'), findsOneWidget);
  });

  testWidgets('the empty state says what the screen is for', (tester) async {
    await _pump(tester, const []);
    expect(find.text('Nobody is waiting'), findsOneWidget);
  });

  testWidgets('there is no way to decline anybody from here', (tester) async {
    // ⚠️ THE OWNER'S RULING, ASSERTED. Accepting somebody is the one door he
    // opened; turning them away stays the In-Charge's. A decline button added
    // here later would undo a decision rather than extend one, and this is
    // what will catch it.
    await _pump(tester, [_person()]);
    for (final word in ['Decline', 'Reject', 'Refuse', 'Remove']) {
      expect(find.text(word), findsNothing,
          reason: '"$word" appeared on the Waiting screen');
    }
  });
}
