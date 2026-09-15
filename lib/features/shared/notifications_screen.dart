import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/shimmer_list.dart';

/// Everything this person has been sent.
///
/// ── ⚠️ WHY THIS EXISTS AT ALL ────────────────────────────────────────────
///
/// Push was the ONLY delivery path. A notification that arrived while the
/// phone was off, or silenced during a lecture, was gone permanently — and the
/// app's whole job is telling somebody what is due. The rows have been in
/// `in_app_notifications` the entire time with an `is_read` column nobody
/// could see; this is the screen that reads them back.
///
/// ── ⚠️ WHAT IS DELIBERATELY NOT HERE ─────────────────────────────────────
///
/// Owner: "do not build an extravagant one — just make a notification icon
/// that you press and there are your notifications." So: no filter chips, no
/// grouping by day, no swipe actions, no settings. A list, newest first, and
/// one button to clear it.
///
/// The adhan is absent and needs no filtering to be absent. It is a LOCAL
/// alarm scheduled on the device by `AdhanAlarm` and never writes a row here —
/// the call to prayer IS the notification, and a saved copy of every azan
/// would bury the four things that actually need a person.
class NotificationsScreen extends ConsumerWidget {
  /// The instant timestamps are read against. Null means the real clock, which
  /// is what the app always passes.
  ///
  /// ⚠️ EXISTS FOR THE PREVIEW GOLDENS, AND IT IS A REAL BUG IT FIXES — the
  /// same one [DashboardHeader.now] was added for. `_ago()` renders "3h ago"
  /// against `DateTime.now()`, so a golden of this screen changes every hour
  /// and goes red on nobody's change. A suite that rots on its own teaches
  /// people to re-baseline without looking, which is how a genuine visual
  /// regression gets waved through.
  final DateTime? now;

  const NotificationsScreen({this.now, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        ],
      ),
      body: history.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
          e,
          () => ref.invalidate(notificationHistoryProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.tasks,
              title: 'Nothing waiting',
              // ⚠️ NOT "no notifications". An empty inbox here is the good
              // state, not a missing feature — the reader is up to date, and
              // the copy should say so rather than report a count of zero.
              subtitle:
                  'Reminders, nudges and anything filed for you will appear '
                  'here.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceStandard, spaceScreen, navCapsuleHeight),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: spaceSmall),
            itemBuilder: (_, i) => _NotificationRow(item: items[i], now: now),
          );
        },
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

    return Material(
      color: unread ? context.cardSurface : Colors.transparent,
      borderRadius: BorderRadius.circular(radiusCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(radiusCard),
        onTap: unread
            ? () {
                AppFeedback.tap();
                ref.read(unreadNotificationsProvider.notifier).markRead(item.id);
              }
            : null,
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
                        // ⚠️ WEIGHT CARRIES IT, NOT COLOUR. Read and unread
                        // must be distinguishable in greyscale and by somebody
                        // who cannot tell cyan from slate.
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
                    Text(
                      _ago(item.createdAt, now),
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textMuted),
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
    );
  }
}

/// One glyph per kind of thing that can reach a person.
///
/// ⚠️ EVERY TYPE ANY TRIGGER CAN WRITE IS NAMED. The fallback is a real
/// notification with the wrong icon rather than a crash, but a type arriving
/// here unnamed means a new trigger shipped without anyone deciding what it
/// looks like — so the default is the plain bell, which is visibly the
/// "nobody chose this" answer.
IconData _iconFor(String type) => switch (type) {
      'rudad_reminder'  => Icons.description_rounded,
      'problem_report'  => Icons.flag_rounded,
      'nudge'           => Icons.waving_hand_rounded,
      'circle_approved' => Icons.verified_rounded,
      'wall_post'       => Icons.campaign_rounded,
      'wall_rsvp'       => Icons.how_to_reg_rounded,
      'year_in_review'  => Icons.auto_awesome_rounded,
      _                 => Icons.notifications_rounded,
    };

/// Colour means something here, so it is spent only where it does.
///
/// A Rudad reminder and a problem report are the two that carry a deadline or
/// a fault; everything else is the ordinary accent. Tinting all seven
/// differently would turn the list into a colour chart and make the two that
/// matter disappear into it.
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
