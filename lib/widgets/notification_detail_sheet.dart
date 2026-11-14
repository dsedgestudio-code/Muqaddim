import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../core/notification_route.dart';
import '../models/profile.dart';
import '../providers/auth_provider.dart';
import '../providers/notifications_provider.dart';
import 'icon_medallion.dart';

/// Show full details of a notification in a bottom sheet.
Future<void> showNotificationDetailSheet(
  BuildContext context, {
  required WidgetRef ref,
  required AppNotification item,
}) async {
  AppFeedback.tap();
  final profile = ref.read(currentProfileProvider).valueOrNull;

  if (!item.isRead) {
    ref.read(unreadNotificationsProvider.notifier).markRead(item.id);
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _NotificationDetailSheet(item: item, profile: profile),
  );
}

class _NotificationDetailSheet extends ConsumerWidget {
  final AppNotification item;
  final Profile? profile;

  const _NotificationDetailSheet({
    required this.item,
    required this.profile,
  });

  IconData _iconFor(String type) => switch (type) {
        'rudad_reminder' || 'rudad_submitted' => Icons.description_rounded,
        'problem_report'  => Icons.flag_rounded,
        'nudge'           => Icons.waving_hand_rounded,
        'nudge_reply'     => Icons.reply_rounded,
        'circle_approved' => Icons.verified_rounded,
        'member_transfer' => Icons.swap_horiz_rounded,
        'budget_extension'=> Icons.account_balance_wallet_rounded,
        'wall_post'       => Icons.campaign_rounded,
        'wall_rsvp'       => Icons.how_to_reg_rounded,
        'year_in_review'  => Icons.auto_awesome_rounded,
        _                 => Icons.notifications_rounded,
      };

  Color _tintFor(String type, BuildContext context) => switch (type) {
        'rudad_reminder' => colorWarning,
        'problem_report' => colorRed,
        _                => context.accent,
      };

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final minuteStr = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} · $hour12:$minuteStr $period';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targetRoute = profile != null
        ? notificationRoute({'type': item.type, ...?item.data}, profile!)
        : null;

    final categoryLabel = switch (item.type) {
      'wall_post' || 'wall_rsvp' => 'Wall & Announcement',
      'rudad_reminder' || 'rudad_submitted' => 'Rudad Report',
      'nudge' || 'nudge_reply' => 'Direct Notice',
      'problem_report' => 'Problem Report',
      'budget_extension' => 'Finance & Budget',
      'member_transfer' => 'Member Roster',
      'circle_approved' => 'Circle Update',
      _ => 'Notification',
    };

    return Container(
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: context.hairline),
      ),
      padding: EdgeInsets.fromLTRB(
        spaceScreen,
        spaceSmall,
        spaceScreen,
        MediaQuery.of(context).padding.bottom + spaceLarge,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: spaceMedium),
              decoration: BoxDecoration(
                color: context.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header Row
          Row(
            children: [
              IconMedallion(
                icon: _iconFor(item.type),
                color: _tintFor(item.type, context),
                tone: MedallionTone.solid,
                size: MedallionSize.medium,
              ),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      categoryLabel,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: context.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(item.createdAt),
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),

          const SizedBox(height: spaceMedium),
          const Divider(height: 1),
          const SizedBox(height: spaceMedium),

          // Title
          Text(
            item.title,
            style: AppTextStyles.headlineMedium.copyWith(
              color: context.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: spaceSmall),

          // Body (Full text)
          Text(
            item.body,
            style: AppTextStyles.bodyMedium.copyWith(
              color: context.textSecondary,
              height: 1.4,
            ),
          ),

          const SizedBox(height: spaceXL),

          // Action Button
          if (targetRoute != null && targetRoute.isNotEmpty) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(targetRoute);
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Open Details'),
              ),
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
