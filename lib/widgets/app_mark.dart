import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The launcher mark, drawn from the supplied artwork.
///
/// ── ⚠️ THIS USED TO BE A GEOMETRIC CONSTRUCTION AND IS NOW A RASTER ───────
///
/// The previous mark was a star built from two crossed squares, drawn entirely
/// in paths — which is why the file could describe its own geometry down to
/// `1 / (√2 · cos(π/8))`. Owner supplied a finished shield instead: a blue
/// shield with a red inner border, a white crescent and star, and `الله أكبر`
/// in red calligraphy.
///
/// That artwork cannot be reconstructed in `CustomPainter`. The calligraphy is
/// the reason — hand-drawn Arabic lettering is not a path anybody should be
/// re-deriving, and an approximation of somebody's chosen mark is worse than
/// no mark at all. So the source PNG IS the definition, and this paints it.
///
/// ── WHAT EACH LAYER IS FOR ────────────────────────────────────────────────
///
/// Android's adaptive icon composites a foreground over a separate background
/// and may parallax them apart, so the shield and its navy ground have to be
/// renderable independently. The source is one flat image with the shield on
/// navy, so [AppMarkImages.prepare] keys the navy out once and hands back the
/// shield alone; the background is then a plain fill of that same navy.
class AppMarkPainter extends CustomPainter {
  /// The artwork. Full frame for iOS and the legacy icon; the keyed-out shield
  /// for Android's adaptive foreground.
  final ui.Image image;

  /// Draws the shield alone on nothing, inset to Android's safe zone.
  final bool foregroundOnly;

  /// One flat silhouette for Android 13's themed icons, tinted by the system.
  final bool monochrome;

  const AppMarkPainter({
    required this.image,
    this.foregroundOnly = false,
    this.monochrome = false,
  });

  /// ⚠️ THE SAFE ZONE IS WHAT SIZES THE SHIELD. An Android adaptive icon is
  /// 108dp and every launcher masks it — circle, squircle, rounded square — so
  /// only the centre **66dp** is guaranteed to survive. 66/108 = 0.611, and the
  /// shield is drawn just inside that so its point and shoulders are never
  /// shaved by an aggressive mask.
  ///
  /// The source artwork does NOT respect this on its own: measured, its shield
  /// spans 76% of the frame. Dropped in unchanged it would lose its point on a
  /// circular launcher, so the foreground layer rescales it rather than
  /// trusting the file.
  static const double safeZone = 0.58;

  /// The ground the shield sits on, sampled from the source rather than picked.
  static const Color navy = Color(0xFF01133F);

  @override
  void paint(Canvas canvas, Size size) {
    if (!foregroundOnly && !monochrome) {
      // iOS and the legacy launcher icon: the frame as supplied, edge to edge.
      // ⚠️ NO TRANSPARENCY AND NO PRE-ROUNDED CORNERS — iOS rounds the corners
      // itself and rejects an icon shipping an alpha channel.
      _drawCover(canvas, size, image);
      return;
    }

    // Both remaining layers place the shield inside the safe zone.
    final side = size.width * safeZone;
    final dst = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: side,
      height: side,
    );
    final src =
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

    final paint = Paint()..filterQuality = FilterQuality.high;
    if (monochrome) {
      // The system tints this one flat colour, so only the SILHOUETTE carries
      // any information. Drawing the shield's own colours here would produce a
      // solid blob once the launcher recoloured it.
      paint.colorFilter =
          const ColorFilter.mode(Colors.white, BlendMode.srcIn);
    }
    canvas.drawImageRect(image, src, dst, paint);
  }

  /// Scales the image to cover the square, centred, cropping the overflow.
  void _drawCover(Canvas canvas, Size size, ui.Image img) {
    final w = img.width.toDouble(), h = img.height.toDouble();
    final side = w < h ? w : h;
    final src = Rect.fromCenter(
        center: Offset(w / 2, h / 2), width: side, height: side);
    canvas.drawImageRect(
      img,
      src,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(covariant AppMarkPainter old) =>
      old.image != image ||
      old.foregroundOnly != foregroundOnly ||
      old.monochrome != monochrome;
}

/// Loads the source artwork and separates the shield from its ground.
///
/// ⚠️ THE KEYING IS SOFT, NOT A THRESHOLD. The shield is anti-aliased against
/// the navy, so a hard cut-off leaves a one-pixel dark fringe all the way round
/// — the same halo the background-removal tool left on the version of this art
/// that was tried first. Ramping alpha across a band instead keeps the edge
/// smooth, which matters most at mdpi where the whole icon is 108 pixels.
abstract final class AppMarkImages {
  /// Decode [bytes], and return the frame plus the shield keyed out of it.
  static Future<({ui.Image full, ui.Image shield})> prepare(
      Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final full = (await codec.getNextFrame()).image;

    final raw = await full.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (raw == null) return (full: full, shield: full);

    final w = full.width, h = full.height;
    final px = raw.buffer.asUint8List();

    // Sampled from the corner rather than assumed: the ground is a flat navy
    // with a faint texture, so the constant is a starting point and the actual
    // corner pixel is the truth for THIS file.
    final bgR = px[0], bgG = px[1], bgB = px[2];

    // Below `clear` a pixel is ground; above `keep` it is shield; between the
    // two it fades. Wide enough to swallow the texture, narrow enough that the
    // shield's dark red border does not dissolve.
    const clear = 40.0, keep = 110.0;

    var minX = w, minY = h, maxX = 0, maxY = 0;
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      final d = ((px[o] - bgR).abs() +
              (px[o + 1] - bgG).abs() +
              (px[o + 2] - bgB).abs())
          .toDouble();
      final a = d <= clear
          ? 0.0
          : d >= keep
              ? 1.0
              : (d - clear) / (keep - clear);
      px[o + 3] = (px[o + 3] * a).round();
      if (a > 0.5) {
        final x = i % w, y = i ~/ w;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }

    final keyed = await _fromPixels(px, w, h);
    if (minX >= maxX || minY >= maxY) return (full: full, shield: keyed);

    // Cropped to the shield's own bounds and squared off, so the caller can
    // scale it into the safe zone without having to know the artwork's
    // margins. Measured on this file: the shield sits ~13% in from each side.
    final side = (maxX - minX) > (maxY - minY) ? maxX - minX : maxY - minY;
    final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
    final shield = await _crop(keyed, cx, cy, side.toDouble());
    return (full: full, shield: shield);
  }

  static Future<ui.Image> _fromPixels(Uint8List px, int w, int h) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  static Future<ui.Image> _crop(
      ui.Image src, double cx, double cy, double side) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      src,
      Rect.fromCenter(center: Offset(cx, cy), width: side, height: side),
      Rect.fromLTWH(0, 0, side, side),
      Paint()..filterQuality = FilterQuality.high,
    );
    return recorder.endRecording().toImage(side.round(), side.round());
  }
}

/// The adaptive icon's background layer: the shield's own ground, flat.
///
/// ⚠️ FLAT, AND THE SAME NAVY THE ARTWORK SITS ON. A launcher masks this to its
/// own shape and may parallax it behind the foreground, so anything with
/// detail — a gradient, a border, the artwork itself — would slide visibly
/// against the shield and show its edge. One colour cannot.
///
/// It matches [AppMarkPainter.navy] on purpose: the shield is keyed OUT of that
/// exact ground for the foreground layer, so any drift between the two would
/// draw a seam around the shield at the join.
class AppMarkBackgroundPainter extends CustomPainter {
  const AppMarkBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppMarkPainter.navy);
  }

  @override
  bool shouldRepaint(covariant AppMarkBackgroundPainter oldDelegate) => false;
}
