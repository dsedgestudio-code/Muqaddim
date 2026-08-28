import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../app/theme.dart';
import 'geometric_pattern_overlay.dart';

/// Shown whenever a list has nothing in it.
///
/// CLAUDE.md rule 6: always an SVG ILLUSTRATION, never a bare icon. The
/// illustrations in assets/illustrations/ are line art with a khatam star
/// behind them — that backdrop is what makes them illustrations rather than
/// glyphs.
///
/// Both the pattern and the illustration are tinted from the theme, so the
/// whole state re-colours correctly in dark mode. The SVGs are authored
/// monochrome with opacity variation precisely so one filter can do that.
///
/// ── Why it is composed this way ───────────────────────────────────────────
///
/// An empty state is the first thing a new member sees on most screens, and it
/// is where an app either looks unfinished or looks like it was expecting them.
///
/// **The pattern is a halo, not a wallpaper.** It used to sit at 40% flat
/// behind the whole block, competing with the line art drawn on top of it. It
/// is now a radial vignette centred behind the illustration and faded to
/// nothing at the edge, so it reads as light behind the subject rather than a
/// texture the subject is lying on.
///
/// **The action is the point.** An empty list is a prompt, not a report. The
/// heading and the single sentence exist to get the reader to the button, so
/// the button is full-weight rather than a text link, and the copy names the
/// action rather than describing the emptiness.
///
/// **It arrives in sequence** — illustration, then words, then action — which
/// is the order they should be read in.
class EmptyState extends StatelessWidget {
  /// Path to an SVG in assets/illustrations/ — see [EmptyStateArt].
  final String illustration;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyState({
    required this.illustration,
    required this.title,
    this.subtitle,
    this.action,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final reduced = context.reducedMotion;

    Widget step(int i, Widget child) {
      if (reduced) return child;
      return child
          .animate(delay: motionStagger * i * 2)
          .fadeIn(duration: motionSlow, curve: curveEmphasized)
          .slideY(begin: 0.07, end: 0, curve: curveEmphasized);
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceXL, vertical: spaceLarge),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            step(0, _Illustration(asset: illustration)),
            const SizedBox(height: spaceLarge),
            step(
              1,
              Text(
                title,
                style: AppTextStyles.displayMedium.copyWith(
                  color: context.textPrimary,
                  fontSize: 19,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: spaceSmall),
              step(
                2,
                // Capped measure — a centred sentence running the full width
                // of a tablet is one long line the eye loses its place in.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Text(
                    subtitle!,
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: context.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
            if (action != null) ...[
              // A full section's worth of space above the action: it is a
              // different kind of thing from the words, and the gap is what
              // says so.
              const SizedBox(height: spaceXL),
              step(3, action!),
            ],
          ],
        ),
      ),
    );
  }
}

/// The line art, lit from behind by the khatam pattern.
class _Illustration extends StatelessWidget {
  final String asset;

  const _Illustration({required this.asset});

  @override
  Widget build(BuildContext context) {
    final onSurface = context.textPrimary;

    return SizedBox(
      width: 240,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The halo. `ShaderMask` fades the pattern radially to nothing before
          // it reaches the edge of the box, so there is no visible seam where
          // the texture stops — the flat 40% version had a hard rectangular
          // boundary that gave the whole state a pasted-on look.
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => RadialGradient(
                colors: [
                  colorWhite,
                  colorWhite.withValues(alpha: 0),
                ],
                stops: const [0.25, 1.0],
              ).createShader(rect),
              child: GeometricPatternOverlay(
                opacity: 0.55,
                color: context.accent.withValues(alpha: 0.5),
              ),
            ),
          ),
          SvgPicture.asset(
            asset,
            width: 148,
            height: 148,
            colorFilter: ColorFilter.mode(
              onSurface.withValues(alpha: context.isDark ? 0.62 : 0.5),
              BlendMode.srcIn,
            ),
          ),
        ],
      ),
    );
  }
}

/// The eight empty-state illustrations, so screens reference a constant rather
/// than retyping an asset path that fails silently when mistyped.
abstract final class EmptyStateArt {
  static const members   = 'assets/illustrations/empty_members.svg';
  static const programs  = 'assets/illustrations/empty_programs.svg';
  static const reports   = 'assets/illustrations/empty_reports.svg';
  static const books     = 'assets/illustrations/empty_books.svg';
  static const loans     = 'assets/illustrations/empty_loans.svg';
  static const donations = 'assets/illustrations/empty_donations.svg';
  static const wall      = 'assets/illustrations/empty_wall.svg';
  static const tasks     = 'assets/illustrations/empty_tasks.svg';
}
