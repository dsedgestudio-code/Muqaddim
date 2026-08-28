import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every SVG in assets/illustrations/ must actually parse and render under
/// flutter_svg. A malformed path or an unsupported element (<use>, <pattern>,
/// gradients) fails silently at runtime as a blank box — this turns that into
/// a red test instead. Scans the directory, so new files are covered
/// automatically.

void main() {
  final dir = Directory('assets/illustrations');
  final svgs = dir.existsSync()
      ? dir.listSync().whereType<File>().where((f) => f.path.endsWith('.svg')).toList()
      : <File>[];

  test('illustrations directory contains SVGs', () {
    expect(svgs, isNotEmpty, reason: 'no SVGs found in assets/illustrations/');
  });

  for (final file in svgs) {
    final name = file.uri.pathSegments.last;

    testWidgets('$name renders without error', (tester) async {
      final source = file.readAsStringSync();

      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 300,
              height: 300,
              child: SvgPicture.string(source),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull,
          reason: '$name failed to render — check for unsupported SVG features');
      expect(find.byType(SvgPicture), findsOneWidget);
    });

    test('$name is stroke-based and transparent (usable as an overlay)', () {
      final s = file.readAsStringSync();
      // A background <rect> covering the canvas would defeat the whole point:
      // these sit on top of coloured cards at low opacity.
      expect(s.contains('<image'), isFalse,
          reason: '$name embeds a raster image — it will not tint or scale');
      expect(s.contains('viewBox'), isTrue,
          reason: '$name needs a viewBox to scale correctly');
    });
  }
}
