import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../core/app_feedback.dart';

/// The standard full-width action button.
///
/// While [isLoading] the button is disabled, which also prevents the
/// double-submit that creates duplicate rows when someone taps twice on a slow
/// connection.
///
/// ── Why it is built rather than themed ────────────────────────────────────
///
/// Two things a plain `ElevatedButton` cannot do, and both of them are what
/// makes a submit button feel expensive:
///
/// **It compresses under the finger.** Scale plus a shadow collapse on
/// touch-down, released on lift. This is the app's primary action; it should
/// answer the touch before the network does.
///
/// **It keeps its label while it works.** Swapping the label for a spinner is
/// the default everywhere and it is a small act of vandalism: at the exact
/// moment the user is waiting to find out whether their submission worked, the
/// button stops saying what it was doing. Here the label stays put and the
/// spinner cross-fades in beside it, so the button reads "Saving…" by
/// behaviour rather than losing its voice.
class PrimaryButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  /// Destructive actions — delete, reject — render in red.
  final bool isDestructive;

  const PrimaryButton({
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.isDestructive = false,
    super.key,
  });

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool v) {
    if (!_enabled || _pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final fill = widget.isDestructive ? colorRed : context.accent;
    final reduced = context.reducedMotion;

    return Semantics(
      button: true,
      enabled: _enabled,
      // Without this, a screen reader announces only the label and gives no
      // indication that the action is in flight.
      label: widget.isLoading ? '${widget.label}, working' : widget.label,
      child: AnimatedScale(
        scale: (_pressed && !reduced) ? 0.975 : 1.0,
        duration: motionFast,
        curve: curveEmphasized,
        child: AnimatedOpacity(
          // Disabled reads as dimmed-but-present, not as Material's dead grey
          // slab — the user should still see which button they are waiting on.
          opacity: _enabled ? 1.0 : 0.55,
          duration: motionBase,
          child: GestureDetector(
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            child: AnimatedContainer(
              duration: motionFast,
              curve: curveEmphasized,
              height: 52,
              width: double.infinity,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(radiusSmall + 4),
                // The glow is the one legitimate haloed shadow in the system:
                // this surface is saturated and is meant to look like it is
                // emitting. It collapses on press along with the scale.
                boxShadow: (_pressed || !_enabled)
                    ? null
                    : glowOf(fill, alpha: 0.32, blur: 18),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _enabled
                      ? () {
                          AppFeedback.tap();
                          widget.onPressed!();
                        }
                      : null,
                  borderRadius: BorderRadius.circular(radiusSmall + 4),
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                  hoverColor: context.onHeader.withValues(alpha: 0.08),
                  focusColor: context.onHeader.withValues(alpha: 0.16),
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The leading slot cross-fades icon → spinner, so the
                        // row never changes width and the label never moves.
                        AnimatedSize(
                          duration: motionBase,
                          curve: curveEmphasized,
                          child: AnimatedSwitcher(
                            duration: motionBase,
                            child: widget.isLoading
                                ? Padding(
                                    key: const ValueKey('spin'),
                                    padding:
                                        const EdgeInsets.only(right: spaceMedium),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        color: context.onHeader,
                                        strokeWidth: 2,
                                        strokeCap: StrokeCap.round,
                                      ),
                                    ),
                                  )
                                : widget.icon != null
                                    ? Padding(
                                        key: ValueKey(widget.icon),
                                        padding: const EdgeInsets.only(
                                            right: spaceSmall),
                                        child: Icon(widget.icon,
                                            size: 18, color: context.onHeader),
                                      )
                                    : const SizedBox.shrink(
                                        key: ValueKey('none')),
                          ),
                        ),
                        Flexible(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelLarge.copyWith(
                              color: context.onHeader,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
