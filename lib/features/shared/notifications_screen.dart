import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/notification_route.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/confirm.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/nudge_banner.dart';
import '../../widgets/notification_detail_sheet.dart';
import '../../widgets/shimmer_list.dart';

enum _NotificationCategory {
  all,
  action,
  wall,
  unread,
}

/// Everything this person has been sent, grouped and filterable.
class NotificationsScreen extends ConsumerStatefulWidget {
  final DateTime? now;

  const NotificationsScreen({this.now, super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  _NotificationCategory _selectedCategory = _NotificationCategory.all;

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(notificationHistoryProvider);
    final unread = ref.watch(unreadBadgeCountProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: () {
                AppFeedback.tap();
                ref.read(unreadNotificationsProvider.notifier).markAllRead();
              },
              child: const Text('Mark all read'),
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: 'Notification options',
            onSelected: (value) async {
              AppFeedback.tap();
              if (value == 'clear_read') {
                await ref.read(unreadNotificationsProvider.notifier).clearRead();
                if (context.mounted) {
                  AppFeedback.showSuccess(context, message: 'Read notifications cleared');
                }
              } else if (value == 'clear_all') {
                final confirmed = await ConfirmDialog.show(
                  context,
                  title: 'Clear all notifications?',
                  message:
                      'This will remove all notifications from your board. This cannot be undone.',
                  actionLabel: 'Clear all',
                  isDestructive: true,
                );
                if (confirmed == true && context.mounted) {
                  await ref.read(unreadNotificationsProvider.notifier).clearAll();
                  if (context.mounted) {
                    AppFeedback.showSuccess(context, message: 'All notifications cleared');
                  }
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'clear_read',
                child: Row(
                  children: [
                    Icon(Icons.cleaning_services_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Clear read'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear_all',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep_rounded, size: 18, color: colorRed),
                    SizedBox(width: 8),
                    Text('Clear all', style: TextStyle(color: colorRed)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceSmall, spaceScreen, spaceSmall),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: _selectedCategory == _NotificationCategory.all,
                    onSelected: () => setState(
                        () => _selectedCategory = _NotificationCategory.all),
                  ),
                  const SizedBox(width: spaceSmall),
                  _FilterChip(
                    label: 'Action items',
                    icon: Icons.bolt_rounded,
                    selected: _selectedCategory == _NotificationCategory.action,
                    onSelected: () => setState(() =>
                        _selectedCategory = _NotificationCategory.action),
                  ),
                  const SizedBox(width: spaceSmall),
                  _FilterChip(
                    label: 'Wall & Updates',
                    icon: Icons.campaign_rounded,
                    selected: _selectedCategory == _NotificationCategory.wall,
                    onSelected: () => setState(
                        () => _selectedCategory = _NotificationCategory.wall),
                  ),
                  const SizedBox(width: spaceSmall),
                  _FilterChip(
                    label: 'Unread',
                    count: unread,
                    selected: _selectedCategory == _NotificationCategory.unread,
                    onSelected: () => setState(() =>
                        _selectedCategory = _NotificationCategory.unread),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: history.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                e,
                () => ref.invalidate(notificationHistoryProvider),
              ),
              data: (items) {
                final filtered = _filterItems(items, _selectedCategory);

                if (filtered.isEmpty) {
                  return EmptyState(
                    illustration: EmptyStateArt.tasks,
                    title: _selectedCategory == _NotificationCategory.unread
                        ? 'No unread notifications'
                        : 'Nothing waiting',
                    subtitle: _selectedCategory == _NotificationCategory.unread
                        ? 'You are all caught up.'
                        : 'Reminders, nudges and updates will appear here.',
                  );
                }

                // Group by dates
                final groups = _groupByDate(filtered, widget.now);

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceSmall, spaceScreen, navCapsuleHeight),
                  itemCount: groups.length,
                  itemBuilder: (ctx, index) {
                    final group = groups[index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(
                              top: spaceMedium, bottom: spaceSmall),
                          child: Text(
                            group.title,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: context.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (final item in group.items) ...[
                          _NotificationRow(item: item, now: widget.now),
                          const SizedBox(height: spaceSmall),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<AppNotification> _filterItems(
      List<AppNotification> items, _NotificationCategory category) {
    return switch (category) {
      _NotificationCategory.all => items,
      _NotificationCategory.action => items
          .where((i) => const {
                'nudge',
                'nudge_reply',
                'rudad_reminder',
                'rudad_submitted',
                'problem_report',
                'member_transfer',
                'budget_extension',
                'circle_approved',
              }.contains(i.type))
          .toList(),
      _NotificationCategory.wall =>
        items.where((i) => i.type.startsWith('wall')).toList(),
      _NotificationCategory.unread => items.where((i) => !i.isRead).toList(),
    };
  }

  List<_DateGroup> _groupByDate(List<AppNotification> items, DateTime? now) {
    final clock = now ?? DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final weekStart = today.subtract(const Duration(days: 7));

    final todayItems = <AppNotification>[];
    final yesterdayItems = <AppNotification>[];
    final thisWeekItems = <AppNotification>[];
    final earlierItems = <AppNotification>[];

    for (final item in items) {
      final itemDate = DateTime(
          item.createdAt.year, item.createdAt.month, item.createdAt.day);
      if (itemDate.isAtSameMomentAs(today) || itemDate.isAfter(today)) {
        todayItems.add(item);
      } else if (itemDate.isAtSameMomentAs(yesterday)) {
        yesterdayItems.add(item);
      } else if (itemDate.isAfter(weekStart)) {
        thisWeekItems.add(item);
      } else {
        earlierItems.add(item);
      }
    }

    final groups = <_DateGroup>[];
    if (todayItems.isNotEmpty) groups.add(_DateGroup('Today', todayItems));
    if (yesterdayItems.isNotEmpty) {
      groups.add(_DateGroup('Yesterday', yesterdayItems));
    }
    if (thisWeekItems.isNotEmpty) {
      groups.add(_DateGroup('This Week', thisWeekItems));
    }
    if (earlierItems.isNotEmpty) {
      groups.add(_DateGroup('Earlier', earlierItems));
    }
    return groups;
  }
}

class _DateGroup {
  final String title;
  final List<AppNotification> items;
  const _DateGroup(this.title, this.items);
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final int? count;
  final bool selected;
  final VoidCallback onSelected;

  const _FilterChip({
    required this.label,
    this.icon,
    this.count,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? context.accent.withValues(alpha: 0.15)
          : context.cardSurface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () {
          AppFeedback.tap();
          onSelected();
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? context.accent : context.hairline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? context.accent : context.textSecondary,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: AppTextStyles.labelSmall.copyWith(
                  color: selected ? context.accent : context.textPrimary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (count != null && count! > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? context.accent : context.textSecondary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: context.pageSurface,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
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

class _NotificationRow extends ConsumerWidget {
  final AppNotification item;
  final DateTime? now;
  const _NotificationRow({required this.item, this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = !item.isRead;
    final isNudge = item.type == 'nudge';
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    return Dismissible(
      key: ValueKey('notif_${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: spaceScreen),
        decoration: BoxDecoration(
          color: colorRed.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(radiusCard),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: colorRed),
      ),
      onDismissed: (_) {
        AppFeedback.tap();
        ref.read(unreadNotificationsProvider.notifier).deleteNotification(item.id);
      },
      child: Material(
        color: context.cardSurface.withValues(alpha: unread ? 1.0 : 0.55),
        borderRadius: BorderRadius.circular(radiusCard),
        child: InkWell(
        borderRadius: BorderRadius.circular(radiusCard),
        onTap: () {
          AppFeedback.tap();
          showNotificationDetailSheet(context, ref: ref, item: item);
        },
        child: Container(
          padding: const EdgeInsets.all(spaceMedium),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radiusCard),
            border: Border.all(
              color: unread ? context.hairline : Colors.transparent,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconMedallion(
                icon: _iconFor(item.type),
                color: _tintFor(item.type, context),
                tone: unread ? MedallionTone.solid : MedallionTone.wash,
                size: MedallionSize.medium,
              ),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTextStyles.headlineMedium.copyWith(
                        color: context.textPrimary,
                        fontWeight:
                            unread ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.body,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: context.textSecondary),
                    ),
                    const SizedBox(height: spaceSmall),
                    Row(
                      children: [
                        Text(
                          _ago(item.createdAt, now),
                          style: AppTextStyles.labelSmall
                              .copyWith(color: context.textMuted),
                        ),
                        if (isNudge) ...[
                          const Spacer(),
                          InkWell(
                            onTap: () {
                              AppFeedback.tap();
                              if (unread) {
                                ref
                                    .read(
                                        unreadNotificationsProvider.notifier)
                                    .markRead(item.id);
                              }
                              showNudgeReplySheet(
                                context,
                                ref: ref,
                                nudgeId: item.data?['nudge_id'] as String? ??
                                    item.id,
                                nudgeMessage: item.body,
                              );
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.reply_rounded,
                                      size: 15, color: context.accent),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Reply',
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: context.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ] else if (item.isRudad && profile != null) ...[
                          const Spacer(),
                          InkWell(
                            onTap: () {
                              AppFeedback.tap();
                              if (unread) {
                                ref
                                    .read(
                                        unreadNotificationsProvider.notifier)
                                    .markRead(item.id);
                              }
                              final targetRoute = notificationRoute(
                                  {'type': item.type, ...?item.data}, profile);
                              if (targetRoute != null &&
                                  targetRoute.isNotEmpty) {
                                context.push(targetRoute);
                              }
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.description_outlined,
                                      size: 15, color: context.accent),
                                  const SizedBox(width: 4),
                                  Text(
                                    'View Report',
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: context.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (unread) ...[
                const SizedBox(width: spaceSmall),
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: context.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
}

/// One glyph per kind of thing that can reach a person.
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

/// Colour means something here, so it is spent only where it does.
Color _tintFor(String type, BuildContext context) => switch (type) {
      'rudad_reminder' => colorWarning,
      'problem_report' => colorRed,
      _                => context.accent,
    };

/// Relative time, in the app's own plain register.
String _ago(DateTime at, [DateTime? clock]) {
  final d = (clock ?? DateTime.now()).difference(at);
  if (d.inMinutes < 1)  return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours   < 24) return '${d.inHours}h ago';
  if (d.inDays    == 1) return 'Yesterday';
  if (d.inDays    < 7)  return '${d.inDays}d ago';
  return '${at.day}/${at.month}/${at.year}';
}

