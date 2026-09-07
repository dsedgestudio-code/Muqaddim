import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The in-app mark loads, and is the shield rather than a fallback glyph.
///
/// ⚠️ EVERY PLACE THIS IS SHOWN HIDES ITS OWN FAILURE. The splash, login and
/// welcome screens all wrap the logo in an `errorBuilder` that falls back to
/// `Icons.account_balance` — so a missing, renamed or corrupt asset does not
/// crash and does not log. It quietly shows a generic bank icon on the first
/// screen anybody sees, and `flutter analyze` cannot tell.
///
/// This resolves the asset for real. If `logov2.png` stops being loadable the
/// test fails here instead of shipping.
void main() {
  testWidgets('assets/images/logov2.png resolves and draws', (tester) async {
    const asset = AssetImage('assets/images/logov2.png');

    // ⚠️ `runAsync` AND `precacheImage`. Image loading is genuinely async, and
    // a widget test's fake clock never lets it finish — which is why the
    // design preview goldens show the login screen with an empty space where
    // this mark belongs, and always have.
    late final ImageInfo info;
    await tester.runAsync(() async {
      await precacheImage(asset, tester.binding.rootElement!);
      final stream = asset.resolve(ImageConfiguration.empty);
      final done = Completer<ImageInfo>();
      stream.addListener(ImageStreamListener((i, _) => done.complete(i)));
      info = await done.future;
    });

    // Square, and big enough for the largest placement (132pt at 3x = 396px).
    expect(info.image.width, info.image.height,
        reason: 'the mark is drawn into square boxes on all three screens');
    expect(info.image.width, greaterThanOrEqualTo(396),
        reason: 'the splash draws this at 132pt, so a phone at 3x needs 396px '
            'before it starts looking soft');
  });
}
