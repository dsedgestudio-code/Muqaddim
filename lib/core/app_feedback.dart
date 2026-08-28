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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall + 2)),
        backgroundColor: colorNavy,
        elevation: 6,
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: colorAccent, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: colorWhite,
                ),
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
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colorAccent,
                  ),
                ),
              ),
            ],
          ],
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall + 2)),
        backgroundColor: colorPrimary,
        elevation: 6,
        content: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: colorSkyLight, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: colorWhite,
                ),
              ),
            ),
          ],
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
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: spaceScreen, vertical: spaceMedium),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall + 2)),
        backgroundColor: colorRed,
        elevation: 6,
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: colorWhite, size: 20),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: colorWhite,
                ),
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
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colorWhite,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
