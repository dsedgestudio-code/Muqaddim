import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's real fonts into a widget test.
///
/// ⚠️ CALL THIS FROM `setUpAll` IN EVERY FILE THAT WRITES A GOLDEN. Without it
/// every string renders as a row of solid boxes and the screenshot tells you
/// nothing about the typography — which is the entire point of a preview
/// golden. It has already caught two live regressions this way: a missing
/// 'PlayfairDisplay' entry turned every podium name into a navy bar, and a
/// MaterialIcons path that resolved under `dart test` but not `flutter test`
/// left hollow squares in every icon slot for months.
///
/// Extracted here when the summary sheet's golden became the second call site.
/// A copy-pasted font loader is how one file silently gains a font the other
/// never gets — the podium-name failure above was exactly that shape.
Future<void> loadPreviewFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ⚠️ READ OFF THE DIRECTORY, NEVER A LIST WRITTEN OUT HERE.
  //
  // This loop used to name its four families literally, and the comment above
  // records what that cost twice. It cost a third time on 2026-09-13: Noto
  // Nastaliq Urdu was bundled for the greeting cards, registered in
  // `pubspec.yaml`, and rendered as tofu in every golden — because the font
  // was real, the pubspec was right, and this list simply had not been
  // updated. Two renders and a font-width probe went into finding a missing
  // string.
  //
  // `assets/fonts` is named `Family-Weight.ttf` throughout, which is also the
  // family name every `pubspec.yaml` entry uses, so the directory already
  // knows the answer. A font added to the app is now loaded here by existing
  // rather than by being remembered.
  final families = Directory('assets/fonts')
      .listSync()
      .whereType<File>()
      .map((f) => f.uri.pathSegments.last.split('-').first)
      .toSet();

  for (final family in families) {
    final loader = FontLoader(family);
    for (final file in Directory('assets/fonts')
        .listSync()
        .whereType<File>()
        .where((f) => f.uri.pathSegments.last.startsWith('$family-'))) {
      loader.addFont(file.readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
  }

  // Icons ship with the SDK, not the app, so they need finding rather than
  // loading from `assets/`.
  final icons = _findMaterialIcons();
  if (icons == null) {
    // Not a test failure — the preview still renders everything else, and
    // failing the run would block a design change over a missing font.
    // ignore: avoid_print
    print('⚠️  MaterialIcons font not found — icons in this preview will '
        'render as empty squares. Do not judge iconography from it.');
    return;
  }
  await (FontLoader('MaterialIcons')
        ..addFont(icons.readAsBytes().then((b) => ByteData.view(b.buffer))))
      .load();
}

/// ⚠️ WALKS UP TO THE SDK'S `cache` DIRECTORY, NOT `Platform.resolvedExecutable`'s
/// OWN `bin`. Under `flutter test` the resolved executable is the engine's
/// `flutter_tester`, not the Dart SDK's `bin`, so a path built relative to it
/// finds nothing — and the loader above then falls through silently, which in
/// a tool whose only job is to be looked at is worse than no tool at all.
File? _findMaterialIcons() {
  const relative = [
    'dart-sdk/bin/resources/devtools/assets/fonts/MaterialIcons-Regular.otf',
    'artifacts/material_fonts/MaterialIcons-Regular.otf',
  ];

  for (Directory? dir = File(Platform.resolvedExecutable).parent;
      dir != null && dir.path != dir.parent.path;
      dir = dir.parent) {
    if (dir.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull != 'cache') {
      continue;
    }
    for (final rel in relative) {
      final candidate = File('${dir.path}/$rel');
      if (candidate.existsSync()) return candidate;
    }
  }
  return null;
}
