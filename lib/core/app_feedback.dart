import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/theme.dart';

/// Centralized UI feedback system: crisp floating snackbars, haptic touches,
/// and reassuring contextual notifications.
///
/// Designed so that every action feels rewarding and transparent: the user
/// always gets immediate visual and tactile confirmation without clutter.
class AppFeedback {
  /// Light haptic tap for buttons, chips, and cockpit selections.
  static void tap() {
    HapticFeedback.lightImpact();
  }

  /// Medium haptic click for successful completions (e.g. attendance logged, report sent).
  static void successHaptic() {
    HapticFeedback.mediumImpact();
  }

  /// Warning / alert haptic.
  static void alertHaptic() {
    HapticFeedback.heavyImpact();
  }

  /// Floating success banner with custom icon and optional action.
  static void showSuccess(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    successHaptic();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: spaceScreen, vertical: spaceMedium),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall)),
        backgroundColor: context.deep,
        elevation: 6,
        content: Semantics(
          // ⚠️ FLUTTER DOES NOT ANNOUNCE SNACKBAR CONTENT ON ITS OWN. Without
          // a live region a screen-reader user got NO confirmation for any
          // success, info or error in the app — the haptic fired and nothing
          // was spoken. WCAG 4.1.3 Status Messages (AA).
          liveRegion: true,
          child: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: context.highlight, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.bodyMedium.copyWith(color: context.onHeader),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(width: spaceSmall),
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  onAction();
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  actionLabel,
                  style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w700, color: context.highlight),
                ),
              ),
            ],
          ],
          ),
        ),
      ),
    );
  }

  /// Floating informational / guidance banner.
  static void showInfo(
    BuildContext context, {
    required String message,
  }) {
    tap();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: spaceScreen, vertical: spaceMedium),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall)),
        backgroundColor: context.accent,
        elevation: 6,
        content: Semantics(
          // ⚠️ FLUTTER DOES NOT ANNOUNCE SNACKBAR CONTENT ON ITS OWN. Without
          // a live region a screen-reader user got NO confirmation for any
          // success, info or error in the app — the haptic fired and nothing
          // was spoken. WCAG 4.1.3 Status Messages (AA).
          liveRegion: true,
          child: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: context.onHeaderSoft, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.bodyMedium.copyWith(color: context.onHeader),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }

  /// Actionable error / warning banner.
  static void showError(
    BuildContext context, {
    required String message,
    String? retryLabel,
    VoidCallback? onRetry,
  }) {
    alertHaptic();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        // ⚠️ AN ERROR WITH AN ACTION HAS TO OUTLIVE THE READING OF IT. The
        // default is 4 seconds, which is not long enough to read an unfamiliar
        // message and decide to retry — the button was gone before the sentence
        // landed. Errors without an action keep the ordinary duration.
        duration: onRetry != null
            ? const Duration(seconds: 12)
            : const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: spaceScreen, vertical: spaceMedium),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall)),
        backgroundColor: colorRed,
        elevation: 6,
        content: Semantics(
          // ⚠️ FLUTTER DOES NOT ANNOUNCE SNACKBAR CONTENT ON ITS OWN. Without
          // a live region a screen-reader user got NO confirmation for any
          // success, info or error in the app — the haptic fired and nothing
          // was spoken. WCAG 4.1.3 Status Messages (AA).
          liveRegion: true,
          child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: context.onHeader, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.bodyMedium.copyWith(color: context.onHeader),
              ),
            ),
            if (retryLabel != null && onRetry != null) ...[
              const SizedBox(width: spaceSmall),
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  onRetry();
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  retryLabel,
                  style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w700, color: context.onHeader),
                ),
              ),
            ],
          ],
          ),
        ),
      ),
    );
  }
}
