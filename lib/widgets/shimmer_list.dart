import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app/theme.dart';

/// Loading skeleton for list screens — used instead of a spinner.
///
/// ── Why it is shaped like the content ─────────────────────────────────────
///
/// The old version drew plain grey slabs. A slab tells the reader "something
/// is loading"; a skeleton that carries the *shape* of the row tells them what
/// is loading and where it will be, so the arriving data lands in a layout
/// their eye has already learned. It also means the page does not reflow when
/// the data appears, which is the single most noticeable cheapness in a list
/// screen — everything jumping half a centimetre as the real rows measure out.
///
/// So each placeholder mirrors [AppCard]: a leading medallion, a long title
/// bar, a shorter subtitle bar, a trailing value bar. The bar widths vary
/// slightly per row, because six identical rows read as a loading graphic and
/// six varied ones read as content that has not resolved yet.
///
/// The sweep runs left-to-right across the whole list on a shared clock rather
/// than each row shimmering on its own — one light passing over one surface.
class ShimmerList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  /// Whether the highlight sweeps. Default true.
  ///
  /// ⚠️ Set FALSE for a skeleton that is not the only thing on screen.
  ///
  /// The sweep is `onPlay: (c) => c.repeat()` — an animation that never ends.
  /// A repeating animation anywhere in the tree keeps Flutter's engine
  /// producing frames continuously, at 60fps, forever, whether or not the thing
  /// animating is even visible. That is fine for a full-page loading state that
  /// exists for half a second and is then replaced.
  ///
  /// It is NOT fine for the paging footer at the bottom of a ledger, which
  /// stays mounted for as long as there are more rows to fetch. That one
  /// skeleton was pinning the whole app at a continuous frame rate — burning
  /// battery, and leaving every other animation competing for a frame budget
  /// something invisible had already spent. Exactly the kind of thing that
  /// reads as "the app feels clunky" with nothing obviously wrong on screen.
  final bool pulse;

  const ShimmerList({
    this.itemCount = 5,
    this.itemHeight = 80,
    this.pulse = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // Respect reduced-motion: a shimmering page is exactly the kind of movement
    // people disable it for. The skeleton still shows, it just holds still.
    final animate = pulse && !context.reducedMotion;

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: spaceMedium),
      itemCount: itemCount,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (ctx, i) {
        final item = _SkeletonRow(height: itemHeight, seed: i);
        if (!animate) return item;

        // The delay staggers where each row is in the sweep, so the highlight
        // travels down the list as one wave instead of every row pulsing in
        // unison.
        return item
            .animate(delay: (i * 90).ms, onPlay: (c) => c.repeat())
            .shimmer(
              duration: 1400.ms,
              curve: curveEmphasized,
              color: (ctx.isDark ? ctx.accent : ctx.accentSoft)
                  .withValues(alpha: 0.35),
            );
      },
    );
  }
}

/// One placeholder row, shaped like [AppCard].
class _SkeletonRow extends StatelessWidget {
  final double height;

  /// Varies the bar widths so the rows are not identical. Deterministic — a
  /// rebuild must not reshuffle the skeleton while the reader is looking at it.
  final int seed;

  const _SkeletonRow({required this.height, required this.seed});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    // The bones are drawn slightly darker than the card they sit on, never
    // lighter: a lighter bone on a white card reads as a hole in the page.
    final bone = isDark
        ? context.hairline.withValues(alpha: 0.45)
        : context.textMuted.withValues(alpha: 0.16);

    // 0.72 / 0.60 / 0.84 — three widths, cycling.
    final titleFactor = const [0.72, 0.60, 0.84][seed % 3];
    final subtitleFactor = const [0.44, 0.52, 0.36][seed % 3];

    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: 5.0),
      padding: const EdgeInsets.symmetric(
          horizontal: spaceStandard, vertical: spaceStandard - 1),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard - 2),
        border: Border.all(color: context.hairline),
        boxShadow: isDark ? null : context.shadowSoft,
      ),
      child: Row(
        children: [
          // Leading medallion.
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: bone, shape: BoxShape.circle),
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Bone(widthFactor: titleFactor, height: 11, bone: bone),
                const SizedBox(height: spaceSmall),
                _Bone(widthFactor: subtitleFactor, height: 9, bone: bone),
              ],
            ),
          ),
          const SizedBox(width: spaceMedium),
          // Trailing value.
          _Bone(width: 42, height: 11, bone: bone),
        ],
      ),
    );
  }
}

/// A single rounded placeholder bar.
class _Bone extends StatelessWidget {
  final double? widthFactor;
  final double? width;
  final double height;
  final Color bone;

  const _Bone({
    required this.height,
    required this.bone,
    this.widthFactor,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bone,
        borderRadius: BorderRadius.circular(radiusPill),
      ),
    );

    if (widthFactor == null) return bar;
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: bar,
    );
  }
}
