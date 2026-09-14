import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The launcher mark, drawn from the supplied artwork.
///
/// ── ⚠️ THIS IS A COMPOSITOR, NOT A DRAWING ────────────────────────────────
///
/// The mark was once a star built from two crossed squares, drawn entirely in
/// paths — which is why this file used to describe its own geometry down to
/// `1 / (√2 · cos(π/8))`. The owner supplied a finished shield instead: a blue
/// shield with a red inner border, a white crescent and star, and `الله أكبر`
/// in red calligraphy.
///
/// That artwork cannot be reconstructed in a `CustomPainter`, and it must not
/// be approximated — the owner's instruction was that the logo must not be
/// disturbed "even a dot". So the PNG IS the definition and this only places
/// it. Two files, and neither is edited here:
///
///   `assets/icon/app_icon_shield.png`  the shield, on transparency
///   `assets/icon/app_icon_ground.png`  the royal-blue ground behind it
///
/// ── ⚠️ THE GROUND IS AN IMAGE BECAUSE IT IS NOT A FLAT COLOUR ─────────────
///
/// It used to be: one navy, keyed out of a flat artwork, and the keying code
/// that did it is gone with it. The approved ground is a radial gradient —
/// brightest a little above centre, falling to a deeper blue at the corners —
/// and reproducing a gradient somebody has already signed off from a handful
/// of sampled pixels is how you ship an icon that is nearly right. The
/// rendered ground is the source instead.
///
/// The consequence worth knowing: a launcher may parallax the two adaptive
/// layers against each other, and a gradient sliding behind the shield shows
/// in a way a flat colour does not. This one is smooth, low in contrast and
/// has no edges in it, so what parallax reveals is a slightly different blue
/// rather than a seam.
///
/// ── WHAT EACH LAYER IS FOR ────────────────────────────────────────────────
///
/// Android's adaptive icon composites a foreground over a separate background
/// and may mask both to a circle, a squircle or a rounded square. iOS takes
/// one opaque square and rounds it itself.
class AppMarkPainter extends CustomPainter {
  /// The shield, on transparency. Never scaled non-uniformly, never cropped.
  final ui.Image shield;

  /// The ground behind it. Null for Android's adaptive foreground layer, which
  /// the launcher composites over [AppMarkBackgroundPainter] itself.
  final ui.Image? ground;

  /// One flat silhouette for Android 13's themed icons, tinted by the system.
  final bool monochrome;

  const AppMarkPainter({
    required this.shield,
    this.ground,
    this.monochrome = false,
  });

  /// ⚠️ THE SAFE ZONE SIZES THE ADAPTIVE FOREGROUND. An adaptive icon is 108dp
  /// and every launcher masks it, so only the centre **66dp** is guaranteed to
  /// survive. The artwork is drawn at exactly 66/108 of the canvas — frame and
  /// all, so its own transparent margins become the breathing room.
  static const double safeZone = 66 / 108;

  /// The same artwork on the full square, where nothing is masked away.
  ///
  /// ⚠️ MEASURED FROM THE APPROVED ICON, NOT CHOSEN. In the 1024px icon the
  /// owner signed off, the shield spans 652 pixels vertically, and the shield
  /// is 83.97% of its own artwork frame — which puts the frame at 0.758.
  /// Changing this number moves a mark people have already seen.
  static const double fullFrameScale = 0.758;

  @override
  void paint(Canvas canvas, Size size) {
    final g = ground;
    if (g != null) {
      // ⚠️ EDGE TO EDGE, AND NO TRANSPARENCY ANYWHERE. iOS rejects an icon
      // that ships an alpha channel, so a letterboxed ground is not an option.
      _draw(canvas, g, size, 1.0);
    }

    final paint = Paint()..filterQuality = FilterQuality.high;
    if (monochrome) {
      // The system tints this to one flat colour, so only the SILHOUETTE
      // carries information. The shield's own colours would become a blob.
      paint.colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcIn);
    }
    _draw(canvas, shield, size, g == null ? safeZone : fullFrameScale, paint);
  }

  /// Draws [img] centred, scaled so its longer side is [fraction] of the
  /// square. Aspect preserved: the artwork is somebody's logo.
  void _draw(Canvas canvas, ui.Image img, Size size, double fraction,
      [Paint? paint]) {
    final w = img.width.toDouble(), h = img.height.toDouble();
    final scale = (size.width * fraction) / (w > h ? w : h);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, w, h),
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: w * scale,
        height: h * scale,
      ),
      paint ?? (Paint()..filterQuality = FilterQuality.high),
    );
  }

  @override
  bool shouldRepaint(covariant AppMarkPainter old) =>
      old.shield != shield ||
      old.ground != ground ||
      old.monochrome != monochrome;
}

/// Decodes a source file. Nothing is keyed, cropped or recoloured on the way.
abstract final class AppMarkImages {
  static Future<ui.Image> decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    return (await codec.getNextFrame()).image;
  }

  /// The shield with everything but its blue punched out.
  ///
  /// ⚠️ THE THEMED ICON NEEDS HOLES OR IT IS A TRIANGLE. Android 13 tints the
  /// monochrome layer to one flat colour, so only the SILHOUETTE survives —
  /// and this artwork is opaque from edge to edge, crescent and calligraphy
  /// included. Handed over as-is it recolours to a featureless blue shield,
  /// which is not the mark and is not recognisable on a home screen. Rendering
  /// it and looking is the only way to catch that; see the proof golden.
  ///
  /// The cut is by HUE, not brightness: the shield's field and rim are blue,
  /// and everything meant to read as a hole — the white crescent, the white
  /// star, the red border, the red `الله أكبر` — is not. So a pixel survives
  /// in proportion to how far its blue runs ahead of its red, which keeps the
  /// antialiased edges soft instead of stair-stepping them at 108px.
  static Future<ui.Image> silhouette(ui.Image shield) async {
    final raw = await shield.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (raw == null) return shield;

    final px = raw.buffer.asUint8List();
    // Below `flat` the pixel is white or red and goes; above `blue` it is
    // field and stays. The band between is the artwork's own antialiasing.
    const flat = 6.0, blue = 30.0;
    for (var o = 0; o < px.length; o += 4) {
      final lead = (px[o + 2] - px[o]).toDouble();
      final keep = lead <= flat
          ? 0.0
          : lead >= blue
              ? 1.0
              : (lead - flat) / (blue - flat);
      px[o + 3] = (px[o + 3] * keep).round();
    }

    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      px,
      shield.width,
      shield.height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }
}

/// The adaptive icon's background layer: the ground, alone.
class AppMarkBackgroundPainter extends CustomPainter {
  const AppMarkBackgroundPainter({required this.ground});

  final ui.Image ground;

  @override
  void paint(Canvas canvas, Size size) {
    final w = ground.width.toDouble(), h = ground.height.toDouble();
    canvas.drawImageRect(
      ground,
      Rect.fromLTWH(0, 0, w, h),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(covariant AppMarkBackgroundPainter old) =>
      old.ground != ground;
}
