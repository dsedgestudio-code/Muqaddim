import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/widgets/entity_avatar_picker.dart';

/// The one thing this widget must never get wrong.
///
/// `set_circle_avatar()` refuses anyone who is not that circle's own In-Charge
/// with 42501 — the Nazim included, by the owner's decision. So a camera badge
/// shown to anyone else is a control the server will refuse: the dead-affordance
/// defect this project has now fixed five times on other screens, with an error
/// dialog on the end of it.
///
/// These tests are the client half of that guarantee. The server half is patch
/// 126 §4, which calls the function as a non-In-Charge and asserts it raises.
Future<void> _pump(
  WidgetTester tester, {
  required bool canEdit,
  String? avatarUrl,
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(
      body: Center(
        child: EntityAvatarPicker(
          avatarUrl: avatarUrl,
          name: 'CIRCLE JAMA',
          canEdit: canEdit,
          onChanged: (_) async {},
        ),
      ),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('a viewer who cannot edit gets no control at all',
      (tester) async {
    await _pump(tester, canEdit: false);
    expect(find.byIcon(Icons.photo_camera_rounded), findsNothing);
    expect(find.byType(GestureDetector), findsNothing);
  });

  testWidgets('the In-Charge gets a visible camera badge', (tester) async {
    // Not merely a tap target: a control only one person in the circle may use
    // is invisible unless it is marked, which is the dead-affordance defect
    // running the other way.
    await _pump(tester, canEdit: true);
    expect(find.byIcon(Icons.photo_camera_rounded), findsOneWidget);
  });

  testWidgets('the monogram is the fallback, never a person', (tester) async {
    // ⚠️ The whole point of patch 126. A circle with no picture shows its OWN
    // first letter — never the In-Charge's face, which is what the leaderboard
    // did until now and what a coalesce in the SQL would silently restore.
    await _pump(tester, canEdit: false, avatarUrl: null);
    expect(find.text('C'), findsOneWidget);
  });

  testWidgets('remove is offered only when there is something to remove',
      (tester) async {
    await _pump(tester, canEdit: true, avatarUrl: null);
    await tester.tap(find.byIcon(Icons.photo_camera_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Choose a picture'), findsOneWidget);
    // An always-present "Remove" on an entity with no picture is a control
    // that does nothing — the same defect the camera badge avoids.
    expect(find.text('Remove the picture'), findsNothing);
  });

  testWidgets('remove appears once a picture is set', (tester) async {
    await _pump(tester, canEdit: true, avatarUrl: 'https://example.invalid/x');
    await tester.tap(find.byIcon(Icons.photo_camera_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Choose a different picture'), findsOneWidget);
    expect(find.text('Remove the picture'), findsOneWidget);
  });
}
