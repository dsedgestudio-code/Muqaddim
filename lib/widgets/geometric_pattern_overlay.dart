import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../app/theme.dart';

/// Islamic geometric pattern, drawn behind content.
///
/// Opacity by context (CLAUDE.md rule 7):
///   hero cards        8%
///   empty states      40–50%
///   utility screens   20–25%
///   onboarding        25–35%
///   data-heavy lists  0% — hidden, never competing with rows of numbers
///
/// ⚠️ EXTENDED FROM BUILD_04, which takes only an opacity.
/// The pattern SVGs are authored with white strokes, correct over the navy
/// hero card. On a light surface — or in dark mode — they need re-tinting, and
/// with opacity alone the empty-state illustrations stay stuck at one colour.
/// [color] applies a `srcIn` filter so a single asset serves every context.
class GeometricPatternOverlay extends StatelessWidget {
  final double opacity;
  final PatternVariant variant;

  /// Tint for the pattern strokes. Null keeps the asset's own white, which is
  /// what the hero card wants.
  final Color? color;

  const GeometricPatternOverlay({
    required this.opacity,
    this.variant = PatternVariant.geo,
    this.color,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // Rule 7 hides the pattern entirely on data-heavy screens. Returning an
    // empty box means no SVG is decoded at all, rather than one drawn invisibly.
    if (opacity <= 0) return const SizedBox.shrink();

    // ⚠️ NO `Opacity` WIDGET HERE, DELIBERATELY.
    //
    // `Opacity` forces Flutter to rasterise its subtree into an offscreen
    // buffer (`saveLayer`) and composite it back every frame. This overlay sits
    // behind the hero header of every dashboard and behind every empty state,
    // so that was a full-width offscreen buffer on the most-visited surface in
    // the app — one of the few genuinely expensive things a widget tree can do,
    // and the kind of cost that only shows up as dropped frames on the cheap
    // phones this runs on.
    //
    // `BlendMode.srcIn` multiplies the source alpha by the filter colour's
    // alpha, so folding the opacity into the tint produces the identical
    // result with no layer at all. The asset's own white is the fallback tint,
    // which is what the hero card wants.
    final tint = (color ?? context.onHeader)
        .withValues(alpha: (color?.a ?? 1.0) * opacity.clamp(0.0, 1.0));

    return IgnorePointer(
      child: SvgPicture.asset(
        variant.assetPath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      ),
    );
  }
}

enum PatternVariant {
  /// 8-fold khatam star lattice. Empty states and utility screens.
  geo('assets/illustrations/pattern_geo.svg'),

  /// Octagon-and-square tessellation — calmer, sits behind hero-card text.
  hero('assets/illustrations/pattern_hero.svg'),

  /// Centre-anchored burst for achievement overlays. Not tileable by design:
  /// it rotates and scales about the centre without a visible seam.
  radiate('assets/illustrations/pattern_radiate.svg');

  final String assetPath;
  const PatternVariant(this.assetPath);
}
