import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/widgets/app_mark.dart';

/// Renders the launcher icons, and then guards them.
///
/// ── WHY A TEST AND NOT A PACKAGE ──────────────────────────────────────────
///
/// `flutter_launcher_icons` is the usual route and it would work. It also means
/// a dependency, a config block, and a generation step somebody has to remember
/// to re-run. This project already renders real PNGs through the golden harness
/// — that is how every design change gets looked at — so the icons come out of
/// the same machinery, at exact pixel sizes, with no new package.
///
/// ⚠️ AND IT KEEPS WORKING AFTERWARDS. Because these are goldens, they are
/// COMPARED on an ordinary run. Change `AppMarkPainter` and this goes red until
/// the shipped icons are regenerated, so the mark on the home screen can never
/// silently drift from the mark in the source.
///
///     flutter test --update-goldens test/icon/app_icon_test.dart
///
/// ── THE SIZES ARE ANDROID'S, NOT ROUND NUMBERS ────────────────────────────
///
/// Legacy launcher icons are 48dp at each density. Adaptive icons are **108dp**
/// at each density, of which a launcher may mask away everything outside the
/// centre 66dp — so the foreground is drawn on the larger canvas and the mark
/// sized against the smaller one. See `AppMarkPainter.safeZone`.
late ui.Image _shield;
late ui.Image _ground;
late ui.Image _mono;

void main() {
  // ⚠️ DECODED ONCE, AND `ensureInitialized` FIRST. Decoding needs the binding,
  // and `setUpAll` runs before the first `testWidgets` would have created it.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _shield = await AppMarkImages.decode(
        File('assets/icon/app_icon_shield.png').readAsBytesSync());
    _ground = await AppMarkImages.decode(
        File('assets/icon/app_icon_ground.png').readAsBytesSync());
    _mono = await AppMarkImages.silhouette(_shield);
  });

  /// Density buckets, and the multiplier Android applies to a dp figure.
  const densities = <String, double>{
    'mdpi': 1,
    'hdpi': 1.5,
    'xhdpi': 2,
    'xxhdpi': 3,
    'xxxhdpi': 4,
  };

  Future<void> render(
    WidgetTester tester, {
    required double pixels,
    required CustomPainter painter,
    required String path,
  }) async {
    // devicePixelRatio 1 so a logical pixel IS a device pixel, and the file
    // comes out at exactly the size Android asks for rather than a multiple.
    tester.view.physicalSize = Size(pixels, pixels);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        child: SizedBox(
          width: pixels,
          height: pixels,
          child: CustomPaint(painter: painter, size: Size(pixels, pixels)),
        ),
      ),
    );

    await expectLater(
      find.byType(CustomPaint).first,
      matchesGoldenFile(path),
    );
  }

  /// A proof, not a shipped file.
  ///
  /// The monochrome layer is white on transparent, so opening it in anything
  /// with a white background shows an empty square and tells you nothing. This
  /// composites it over grey, which is the only way to confirm by eye that the
  /// crescent and the star are HOLES in the shield rather than solid with it —
  /// a themed icon that fills them in is a blue triangle and nothing more.
  testWidgets('proof — monochrome silhouette on grey', (tester) async {
    tester.view.physicalSize = const Size(432, 432);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        child: Container(
          width: 432,
          height: 432,
          color: const Color(0xFF9AA3AE),
          child: CustomPaint(
            painter: AppMarkPainter(shield: _mono, monochrome: true),
            size: const Size(432, 432),
          ),
        ),
      ),
    );

    await expectLater(
      find.byType(CustomPaint).first,
      matchesGoldenFile('out/proof_monochrome_on_grey.png'),
    );
  });

  testWidgets('master — 1024, for the store listing', (tester) async {
    await render(
      tester,
      pixels: 1024,
      painter: AppMarkPainter(shield: _shield, ground: _ground),
      path: 'out/app_icon_1024.png',
    );
  });

  /// ⚠️ iOS TAKES THE MARK FULL-BLEED AND SQUARE, with no transparency and no
  /// safe-zone inset — the system rounds the corners itself, and an icon that
  /// pre-rounds them or ships an alpha channel is rejected at submission.
  ///
  /// The filenames are the asset catalogue's, not ours: `Contents.json` names
  /// each one and Xcode will not go looking. The pixel figure is size × scale,
  /// which is why 40 appears twice and 120 twice — different idioms landing on
  /// the same raster.
  const ios = <String, double>{
    'Icon-App-20x20@1x': 20,
    'Icon-App-20x20@2x': 40,
    'Icon-App-20x20@3x': 60,
    'Icon-App-29x29@1x': 29,
    'Icon-App-29x29@2x': 58,
    'Icon-App-29x29@3x': 87,
    'Icon-App-40x40@1x': 40,
    'Icon-App-40x40@2x': 80,
    'Icon-App-40x40@3x': 120,
    'Icon-App-60x60@2x': 120,
    'Icon-App-60x60@3x': 180,
    'Icon-App-76x76@1x': 76,
    'Icon-App-76x76@2x': 152,
    'Icon-App-83.5x83.5@2x': 167,
    'Icon-App-1024x1024@1x': 1024,
  };

  for (final entry in ios.entries) {
    testWidgets('iOS — ${entry.key}', (tester) async {
      await render(
        tester,
        pixels: entry.value,
        painter: AppMarkPainter(shield: _shield, ground: _ground),
        path: '../../ios/Runner/Assets.xcassets/AppIcon.appiconset/'
            '${entry.key}.png',
      );
    });
  }

  for (final entry in densities.entries) {
    final bucket = entry.key;
    final scale = entry.value;

    testWidgets('legacy launcher icon — $bucket', (tester) async {
      await render(
        tester,
        pixels: 48 * scale,
        painter: AppMarkPainter(shield: _shield, ground: _ground),
        path: '../../android/app/src/main/res/mipmap-$bucket/ic_launcher.png',
      );
    });

    testWidgets('adaptive foreground — $bucket', (tester) async {
      await render(
        tester,
        pixels: 108 * scale,
        // Transparent around the mark: the launcher composites this over the
        // background layer and may parallax the two apart.
        painter: AppMarkPainter(shield: _shield),
        path: '../../android/app/src/main/res/mipmap-$bucket/'
            'ic_launcher_foreground.png',
      );
    });

    // Android 13 themed icons: the launcher tints one flat silhouette to the
    // wallpaper. Omitting it is legal — the system falls back to the full
    // icon — but then Muqaddim is the one app on the home screen that does not
    // follow the theme.
    testWidgets('adaptive monochrome — $bucket', (tester) async {
      await render(
        tester,
        pixels: 108 * scale,
        painter: AppMarkPainter(shield: _mono, monochrome: true),
        path: '../../android/app/src/main/res/mipmap-$bucket/'
            'ic_launcher_monochrome.png',
      );
    });

    testWidgets('adaptive background — $bucket', (tester) async {
      await render(
        tester,
        pixels: 108 * scale,
        painter: AppMarkBackgroundPainter(ground: _ground),
        path: '../../android/app/src/main/res/mipmap-$bucket/'
            'ic_launcher_background.png',
      );
    });
  }
}
