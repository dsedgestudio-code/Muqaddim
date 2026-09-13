import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import 'cockpit_grid.dart';
import 'icon_medallion.dart';
import 'stat_counter.dart';

/// One tile in a [CockpitGrid].
///
/// A soft wash of the tile's own accent, a solid rounded icon chip, an optional
/// badge pill in the top-right, and the label anchored to the bottom. The wash
/// is what makes six tiles read as one instrument panel rather than six
/// unrelated buttons — every tile is the same shape and weight, and only the
/// hue tells them apart.
///
/// The public API is [CockpitCardData], unchanged, so every dashboard picks up
/// this treatment without touching a line.
class CockpitCard extends StatefulWidget {
  final CockpitCardData data;
  const CockpitCard({required this.data, super.key});

  @override
  State<CockpitCard> createState() => _CockpitCardState();
}

class _CockpitCardState extends State<CockpitCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 160),
  );

  late final Animation<double> _scale = Tween<double>(begin: 1, end: 0.955)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final isDark = context.isDark;

    final accent =
        data.accentColor ?? (data.isAlert ? colorRed : context.accent);

    // Dark mode needs a stronger wash to separate from the near-black page;
    // light mode needs a weaker one or the tint turns into a solid button.
    final wash = accent.withValues(alpha: isDark ? 0.16 : 0.09);

    // ⚠️ ONE NODE, LABEL FIRST — SUGGESTIONS S7.4.
    //
    // The tile rendered four separate semantics nodes in layout order, so a
    // screen reader read the NUMBER before it read what the number was:
    // "82,000 … Collection … +12% … ". Merging them puts the subject first and
    // makes the tile one thing to swipe past rather than four.
    //
    // `mergeUp` is not enough here: the children still speak in their own
    // order inside the merge. An explicit label with `ExcludeSemantics` on the
    // children is what fixes the ORDER, which was the actual complaint.
    //
    // ⚠️ AND IT MUST STAY A BUTTON. Dropping `button:` here would make every
    // dashboard tile announce as static text, so nobody could tell the six
    // that navigate from the ones that do not.
    final spoken = [
      data.label.replaceAll('\n', ' '),
      if (data.value != null) '${data.value}',
      if (data.subtitle != null) data.subtitle!,
      if (data.statusBadge != null) data.statusBadge!,
    ].join(', ');

    return Semantics(
      container: true,
      button: data.onTap != null,
      label: spoken,
      child: ExcludeSemantics(
        child: _tile(context, accent, wash),
      ),
    );
  }

  Widget _tile(BuildContext context, Color accent, Color wash) {
    final data = widget.data;
    final isDark = context.isDark;

    return ScaleTransition(
      scale: _scale,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radiusTile),
        child: InkWell(
          borderRadius: BorderRadius.circular(radiusTile),
          onTapDown: (_) => _controller.forward(),
          onTapCancel: () => _controller.reverse(),
          onTapUp: (_) => _controller.reverse(),
          onTap: data.onTap == null
              ? null
              : () {
                  AppFeedback.tap();
                  data.onTap!();
                },
          child: Ink(
            decoration: BoxDecoration(
              color: wash,
              borderRadius: BorderRadius.circular(radiusTile),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.28 : 0.16),
              ),
            ),
            padding: const EdgeInsets.all(spaceMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The shared medallion, not a local lookalike. This chip
                    // was the app's best detail and also its only instance of
                    // one — now the same object frames a roster avatar, a More
                    // tile and an empty state, so the cockpit reads as the
                    // loudest member of a family instead of a one-off.
                    IconMedallion(
                      icon: data.icon,
                      color: accent,
                      tone: MedallionTone.solid,
                      size: MedallionSize.small,
                      iconColor: data.iconColor,
                    ),
                    // ⚠️ NOT `Spacer() + Flexible()`. Both are flex-1, so they SPLIT
                    // the leftover width and the badge was squeezed to a bare
                    // circle with its text clipped away entirely. One Expanded
                    // that right-aligns its child gives the badge everything
                    // the icon chip does not need.
                    if (data.statusBadge != null)
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _Badge(
                            label: data.statusBadge!,
                            color: data.statusColor ??
                                (data.isAlert ? colorRed : accent),
                          ),
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                // Flexible, so that if a tile is ever squeezed below the height
                // the grid reserves for it, the text ellipsises instead of the
                // column overflowing. The grid's `mainAxisExtent` is what makes
                // that rare; this is what makes it harmless when it happens.
                if (data.value != null)
                  Flexible(
                    child: StatCounter(
                      value: data.value!,
                      style: AppTextStyles.displayMedium.copyWith(
                        color: context.textPrimary,
                        height: 1.05,
                      ),
                    ),
                  ),
                Flexible(
                  child: Text(
                    data.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelLarge.copyWith(
                      color: context.textPrimary,
                      height: 1.25,
                    ),
                  ),
                ),
                if (data.subtitle != null)
                  Flexible(
                    child: Text(
                      data.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The small pill in a tile's top-right — "3 pending", "PKR 142k", "12 today".
class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceSmall - 2, vertical: 1),
        decoration: BoxDecoration(
          color: color.withValues(alpha: context.isDark ? 0.30 : 0.16),
          borderRadius: BorderRadius.circular(radiusPill),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSmall.copyWith(
            color: context.isDark ? context.onHeader : color,
            fontWeight: FontWeight.w700,
            // ⚠️ THE ONE DELIBERATE OFF-SCALE SIZE — SUGGESTIONS S8.2.
            //
            // The eight other `.5` sizes in the app were rounded onto the
            // declared scale (11 · 13 · 14 · 15 · 16 · 18 · 20 · 22 · 24 · 28 ·
            // 32). This one is not a rounding away from a scale step, it is
            // BELOW the scale entirely: the nearest rung is 11, a 16% jump on
            // a badge that already has about eight characters to work with in
            // a three-column tile. `3 due`, `142k`, `12 held` fit at 9.5 and
            // ellipsise at 11.
            //
            // The section's own escape hatch is to adjust weight or spacing
            // rather than size when a rounding looks wrong; here the size IS
            // the constraint, so the honest thing is to keep it and say why.
            fontSize: 9.5,
            letterSpacing: 0,
          ),
        ),
      );
}
