import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/providers/nazim_provider.dart';
import 'package:muqaddim/widgets/assign_incharge_sheet.dart';

Profile _profile({
  required String id,
  required String name,
  String role = 'roofka',
  String? phone,
}) =>
    Profile(
      id: id,
      fullName: name,
      role: role,
      phone: phone,
      isActive: true,
      isCircleIncharge: false,
      isBazmIncharge: false,
      isPocketIncharge: false,
      department: '',
      createdAt: DateTime.now(),
    );

void main() {
  testWidgets('AssignInchargeSheet opens and lists candidates', (tester) async {
    final testProfiles = [
      _profile(id: 'p1', name: 'Zaid Ali', phone: '03001112233'),
      _profile(id: 'p2', name: 'Bilal Khan', phone: '03004445566'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allProfilesProvider.overrideWith((ref) => testProfiles),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showAssignInchargeSheet(
                  context,
                  scope: AssignableScope.circle,
                  circleId: 'c1',
                  scopeName: 'Circle Iqbal',
                ),
                child: const Text('Open Sheet'),
              ),
            ),
          ),
        ),
      ),
    );

    // Tap button to open sheet
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    // Verify title and scope name
    expect(find.text('Assign Circle In-Charge'), findsOneWidget);
    expect(find.text('Circle Iqbal'), findsOneWidget);

    // Verify candidates are listed
    expect(find.text('Zaid Ali'), findsOneWidget);
    expect(find.text('Bilal Khan'), findsOneWidget);

    // Test search filter
    await tester.enterText(find.byType(TextField), 'Bilal');
    await tester.pumpAndSettle();

    expect(find.text('Bilal Khan'), findsOneWidget);
    expect(find.text('Zaid Ali'), findsNothing);
  });
}
