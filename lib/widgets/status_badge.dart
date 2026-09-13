import 'package:flutter/material.dart';
import '../app/theme.dart';

/// Status states used across the app.
///
/// [draft], [submitted] and [seen] mirror the `rudad_reports.status` column so
/// a Rudad row does not need its own badge type.
enum BadgeStatus {
  active,
  overdue,
  returned,
  pending,
  approved,
  rejected,
  draft,
  submitted,
  seen,
}

/// A small pill showing state.
///
/// Colour alone never carries the meaning — the label always states it, so the
/// badge still reads for anyone who cannot distinguish the colours.
class StatusBadge extends StatelessWidget {
  final BadgeStatus status;
  final String? customLabel;

  const StatusBadge({required this.status, this.customLabel, super.key});

  /// Map a Rudad status string straight from the model.
  factory StatusBadge.fromRudadStatus(String status) => StatusBadge(
        status: switch (status) {
          'submitted' => BadgeStatus.submitted,
          'seen' => BadgeStatus.seen,
          _ => BadgeStatus.draft,
        },
      );

  @override
  Widget build(BuildContext context) {
    final (label, color, bg) = switch (status) {
      BadgeStatus.active =>
        ('Active', context.accent, context.accentSoft),
      BadgeStatus.overdue =>
        ('Overdue', colorRed, colorRed.withValues(alpha: 0.1)),
      BadgeStatus.returned =>
        ('Returned', context.textSecondary, context.pageSurface),
      BadgeStatus.pending =>
        ('Pending', context.highlight, context.pillTint),
      BadgeStatus.approved =>
        ('Approved', context.accent, context.accentSoft),
      BadgeStatus.rejected =>
        ('Rejected', colorRed, colorRed.withValues(alpha: 0.1)),
      BadgeStatus.draft =>
        ('Draft', context.textSecondary, context.pageSurface),
      BadgeStatus.submitted =>
        ('Submitted', context.accent, context.accentSoft),
      BadgeStatus.seen =>
        ('Seen', context.highlight, context.pillTint),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: spaceSmall,
        vertical: spaceMicro,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        customLabel ?? label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.labelSmall.copyWith(color: color),
      ),
    );
  }
}
