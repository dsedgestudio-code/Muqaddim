import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../core/app_feedback.dart';

/// The standard list row across the app.
///
/// Provides a consistent, elevated presentation for members, programs, books,
/// donations, and expenses with crisp typography, an optional category tint,
/// and press feedback that behaves like a physical object.
///
/// ── What changed and why ──────────────────────────────────────────────────
///
/// **The press is now physical.** An `InkWell` ripple is Android's idea of
/// touch feedback, not this app's: it fires *after* the finger lands, expands
/// past the corner radius, and does nothing at all on the web build. The card
/// now scales to 0.985 and drops its shadow the instant the finger touches
/// down, and settles back on release. Scale and shadow together are what sell
/// it — scale alone reads as the card shrinking, shadow alone as the light
/// changing. Together the card moves *down*, under the finger.
///
/// **The category stripe is gone.** It was a 3.5px coloured bar down the left
/// edge, which is the stock way to say "this row has a type" and looks it. The
/// same information now arrives as a soft wash of the category's own colour
/// bleeding in from the leading edge and fading out across the card. It reads
/// as the row being *tinted* rather than *labelled*, which is both quieter and
/// more expensive-looking, and it survives being placed next to five other
/// rows without turning the list into a barcode.
///
/// **Two-layer shadow.** [shadowCard] is a tight contact shadow plus a wide
/// ambient one, both tinted navy. The old single blurred drop was a grey
/// smudge that desaturated the page around every card.
class AppCard extends StatefulWidget {
  final String title;
  final String? subtitle;

  /// Right-aligned value — an amount, a count, a date.
  final String? trailingText;

  /// Right-aligned widget, e.g. a [StatusBadge]. Takes precedence over [trailingText].
  final Widget? trailing;

  final Widget? leading;
  final VoidCallback? onTap;

  /// Highlight state — for rows needing attention (e.g. overdue loans, rejected expenses).
  /// How many lines the title may take. One everywhere by default — a roster
  /// of names reads as a column and a wrapping name breaks that rhythm.
  ///
  /// Two for a catalogue. A book's title IS the row: 'The Sealed Ne…' is not
  /// a shorter way of saying it, it is a different book as far as the reader
  /// scanning the list is concerned.
  final int titleMaxLines;

  final bool isAlert;

  /// Tints the row with a category or status colour.
  ///
  /// Named `accentStripeColor` for the 30 files that already pass it; the
  /// treatment is a wash now, not a stripe.
  final Color? accentStripeColor;

  const AppCard({
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailing,
    this.leading,
    this.onTap,
    this.isAlert = false,
    this.titleMaxLines = 1,
    this.accentStripeColor,
    super.key,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed == v || widget.onTap == null) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final onSurface = context.textPrimary;
    final tint = widget.accentStripeColor ?? (widget.isAlert ? colorRed : null);
    final tappable = widget.onTap != null;

    // Reduced motion keeps the state change but drops the travel: the card
    // still confirms the touch by dimming its shadow, it just does not move.
    final reduced = context.reducedMotion;
    final scale = (_pressed && !reduced) ? 0.985 : 1.0;

    // ⚠️ ONE implicit animation, not two.
    //
    // This was `AnimatedScale` wrapping `AnimatedContainer`, so that the shadow
    // could ease down as the card scaled. Both are `ImplicitlyAnimatedWidget`s
    // and each builds its own `AnimationController` in `initState` — meaning a
    // 200-person roster paid for 400 controllers just to sit still. That is the
    // sort of cost that never shows up on a fast phone and makes a cheap one
    // feel like it is thinking.
    //
    // The scale is the signal the finger actually reads; the shadow just has to
    // be *gone* while pressed, not to travel there. Swapping it instantly is
    // imperceptible across 140ms and halves the per-row cost.
    final card = AnimatedScale(
      scale: scale,
      duration: motionFast,
      curve: curveEmphasized,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard - 2),
          border: Border.all(
            color: widget.isAlert
                ? colorRed.withValues(alpha: 0.45)
                : context.hairline,
            width: widget.isAlert ? 1.4 : 1,
          ),
          // Dark mode gets no drop shadow: on a near-black page a navy shadow
          // is invisible, and faking one with a lighter colour produces the
          // grey halo that gives away a dark theme built by tinting a light one.
          // Separation there comes from the surface step and the border.
          boxShadow: isDark ? null : (_pressed ? context.shadowPressed : context.shadowCard),
        ),
        // The clip exists ONLY to keep the category wash inside the rounded
        // corners. A row without a tint has nothing overflowing, and an
        // antialiased clip on every row of a 200-person roster is a real cost
        // on a cheap phone for a rectangle that never needed rounding.
        child: _maybeClip(
          clip: tint != null,
          child: Stack(
            children: [
              // The category wash. Starts at the leading edge and is gone by
              // the halfway mark, so the trailing value always sits on a clean
              // surface and stays legible.
              //
              // ⚠️ Suppressed for an ALERT row in dark mode. Red at 20% over
              // the #011F65 card mixes to a muddy purple that reads as a third
              // colour rather than as red — the wash works over white and
              // fights the surface over navy. There the red border and the
              // badge carry the state on their own, which is enough: the
              // border is at full saturation and the label says "Overdue".
              if (tint != null && !(isDark && widget.isAlert))
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [
                          tint.withValues(alpha: isDark ? 0.20 : 0.10),
                          tint.withValues(alpha: 0),
                        ],
                        stops: const [0.0, 0.55],
                      ),
                    ),
                  ),
                ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: tappable
                      ? () {
                          AppFeedback.tap();
                          widget.onTap!();
                        }
                      : null,
                  onTapDown: (_) => _setPressed(true),
                  onTapUp: (_) => _setPressed(false),
                  onTapCancel: () => _setPressed(false),
                  // Highlight is handled by the scale + shadow above, so the
                  // ripple only needs to carry the hover and keyboard-focus
                  // states the web build depends on.
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                  hoverColor: context.accent.withValues(alpha: 0.04),
                  focusColor: context.accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(radiusCard - 2),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: spaceStandard,
                      vertical: spaceStandard - 1,
                    ),
                    child: Row(
                      children: [
                        if (widget.leading != null) ...[
                          widget.leading!,
                          const SizedBox(width: spaceMedium),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                style: AppTextStyles.bodyLarge.copyWith(
                                  color: onSurface,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  height: 1.3,
                                ),
                                maxLines: widget.titleMaxLines,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (widget.subtitle != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  widget.subtitle!,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    fontSize: 13,
                                    color: context.textSecondary,
                                    height: 1.35,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        // Flexible, not a bare child: a StatusBadge's label
                        // grows with the reader's text size, and at 1.6× an
                        // unbounded trailing widget pushed this row 53px past
                        // its own edge. Now the badge gets at most 45% of the
                        // row and the title yields the rest.
                        //
                        // ⚠️ `flex: 0`, AND IT IS LOAD-BEARING. A bare
                        // `Flexible` defaults to flex 1 — the same flex the
                        // title column's `Expanded` carries — and a `Row`
                        // divides its free space between equal flexes BEFORE
                        // asking anyone what size they want. So a 24pt chevron
                        // was handed half the row and used 24pt of it, and the
                        // other half was thrown away: on a 390pt card the
                        // title column measured 254pt bare and 135pt with a
                        // chevron. That is what truncated "Promotions from …"
                        // on every More screen in all six roles with a third
                        // of the card blank, and what wrapped a programme's
                        // date line around its own attendance figure.
                        //
                        // At flex 0 the trailing widget is laid out first, at
                        // its own size, and the title takes the remainder. The
                        // `ConstrainedBox` below is what still caps it — which
                        // is the whole job the `Flexible` was reached for.
                        // `app_card_trailing_width_test.dart` pins both halves.
                        if (widget.trailing != null) ...[
                          const SizedBox(width: spaceMedium),
                          Flexible(
                            flex: 0,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * 0.45,
                              ),
                              child: widget.trailing!,
                            ),
                          ),
                        ] else if (widget.trailingText != null) ...[
                          const SizedBox(width: spaceMedium),
                          // `flex: 0` for the same reason as above — and the
                          // cap comes WITH it. This branch had none, because
                          // at flex 1 the 50% split was doing that job by
                          // accident; a long figure ("12/30 members" at 1.6×)
                          // laid out at its own width would now take the row
                          // and leave the name an ellipsis. Same 45% as the
                          // widget branch, so the two behave alike.
                          Flexible(
                            flex: 0,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * 0.45,
                              ),
                              child: Text(
                                widget.trailingText!,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                // Poppins with tabular figures: these are
                                // amounts and counts stacked in a column, and
                                // proportional digits make the column edge
                                // ragged. Poppins also actually ships a Bold,
                                // which Inter here does not.
                                style: AppTextStyles.numberInline.copyWith(
                                  color: widget.isAlert ? colorRed : onSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                        // A chevron only where there is somewhere to go. An
                        // affordance on a row that does nothing is a small lie
                        // the reader discovers by tapping it.
                        if (tappable &&
                            widget.trailing == null &&
                            widget.trailingText == null) ...[
                          const SizedBox(width: spaceSmall),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: context.textMuted,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: spaceScreen,
        vertical: 5.0,
      ),
      child: card,
    );
  }
}

/// Wraps [child] in a rounded clip only when something actually overflows.
///
/// See the call site: the clip is for the category wash, and a row without one
/// is a plain rectangle that gains nothing from being rasterised through a
/// clip layer.
Widget _maybeClip({required bool clip, required Widget child}) => clip
    ? ClipRRect(
        borderRadius: BorderRadius.circular(radiusCard - 2),
        child: child,
      )
    : child;
