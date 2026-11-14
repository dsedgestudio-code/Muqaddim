import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';

/// Ask before doing something that cannot be taken back.
///
/// Implements Apple-style alert dialog geometry (centered text, compact width,
/// hairline dividers, side-by-side balanced action buttons) fully styled with
/// Muqaddim's deep card surface, brand typography, and accent colors.
///
/// [danger] renders the action verb in red for destructive choices (demoting,
/// removing, deleting).
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String verb,
  bool danger = false,
  String cancel = 'Cancel',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      child: Container(
        width: 290,
        decoration: BoxDecoration(
          color: ctx.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ctx.hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headlineMedium.copyWith(
                      color: ctx.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: ctx.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: ctx.hairline),
            SizedBox(
              height: 48,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          AppFeedback.tap();
                          Navigator.of(ctx).pop(false);
                        },
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(16),
                        ),
                        child: Center(
                          child: Text(
                            cancel,
                            style: AppTextStyles.labelLarge.copyWith(
                              color: ctx.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: ctx.hairline),
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          AppFeedback.tap();
                          Navigator.of(ctx).pop(true);
                        },
                        borderRadius: const BorderRadius.only(
                          bottomRight: Radius.circular(16),
                        ),
                        child: Center(
                          child: Text(
                            verb,
                            style: AppTextStyles.labelLarge.copyWith(
                              color: danger ? colorRed : ctx.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  return ok == true;
}

abstract final class ConfirmDialog {
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String actionLabel,
    bool isDestructive = false,
    String cancelLabel = 'Cancel',
  }) =>
      confirm(
        context,
        title: title,
        body: message,
        verb: actionLabel,
        danger: isDestructive,
        cancel: cancelLabel,
      );
}

