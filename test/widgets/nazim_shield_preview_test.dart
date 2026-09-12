import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/providers/nazim_id_provider.dart';
import 'package:muqaddim/widgets/nazim_insignia.dart';

/// How big the Nazim's shield actually renders beside his name.
///
/// ⚠️ REPORTED FROM PRODUCTION: "the size is too small on my special shield
/// that I get only for my nazim role account — its like a dot rn". A size
/// complaint is measured, not reasoned about.
///
/// ⚠️ AND IT IS MEASURED, NOT PHOTOGRAPHED. `Image.asset` decodes off a future
/// that `pumpAndSettle` does not reliably cover, so a golden of this renders
/// the name and an empty gap — which would have looked like the shield being
/// absent rather than small. The BOX is laid out regardless, so its size is the
/// honest question and the one that can be asked here.
void main() {
  testWidgets('the shield is sized against the name it sits beside',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [nazimIdProvider.overrideWith((ref) async => 'me')],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Flexible(
                    child: Text('Umer Khan', style: AppTextStyles.heroName)),
                const SizedBox(width: spaceSmall),
                NazimNameMark(
                    profileId: 'me',
                    fontSize: AppTextStyles.heroName.fontSize!),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final mark = tester.getSize(find.byType(NazimNameMark));
    final name = tester.getSize(find.text('Umer Khan'));

    // ignore: avoid_print
    print('shield ${mark.width.toStringAsFixed(1)}px against a '
        '${name.height.toStringAsFixed(1)}px name '
        '(heroName is ${AppTextStyles.heroName.fontSize}px)');

    // ⚠️ THE ASSERTION IS THE FIX'S CONTRACT. The mark must scale with the
    // hero name it accompanies. Sized from the ambient DefaultTextStyle
    // instead — which is what it did — it comes out at roughly half, and next
    // to 24px bold on a gradient that is the "dot" the owner reported.
    expect(mark.width, greaterThanOrEqualTo(AppTextStyles.heroName.fontSize!),
        reason: 'the shield is smaller than the name it marks');
  });
}
