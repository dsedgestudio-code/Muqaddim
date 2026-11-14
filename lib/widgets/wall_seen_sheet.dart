import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../providers/wall_provider.dart';
import 'avatar.dart';
import 'error_state.dart';
import 'icon_medallion.dart';
import 'shimmer_list.dart';

/// Sheet for In-Charges & Nazim showing who has read a notice and who hasn't.
/// Unseen members can be nudged with an automatic in-app reminder.
class WallSeenSheet extends ConsumerStatefulWidget {
  final WallPost post;

  const WallSeenSheet({required this.post, super.key});

  static Future<void> open(BuildContext context, {required WallPost post}) =>
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: context.cardSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
        ),
        builder: (_) => WallSeenSheet(post: post),
      );

  @override
  ConsumerState<WallSeenSheet> createState() => _WallSeenSheetState();
}

class _WallSeenSheetState extends ConsumerState<WallSeenSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: 2, vsync: this);
  final Set<String> _nudgedUserIds = {};

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _relativeSeenTime(DateTime at) {
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${at.day}/${at.month}';
  }

  Future<void> _nudge(SeenRecord member) async {
    if (_nudgedUserIds.contains(member.userId)) return;
    AppFeedback.tap();
    setState(() => _nudgedUserIds.add(member.userId));

    try {
      await ref.read(wallActionsProvider.notifier).sendNoticeNudge(
            postId: widget.post.id,
            targetUserId: member.userId,
          );
      if (mounted) {
        AppFeedback.showSuccess(context,
            message: 'Notice reminder sent to ${member.fullName}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _nudgedUserIds.remove(member.userId));
        AppFeedback.showError(context,
            message: 'Could not send reminder. Only the In-Charge may nudge.');
      }
    }
  }

  Future<void> _nudgeAll(List<SeenRecord> unseenMembers) async {
    final toNudge = unseenMembers
        .where((m) => !_nudgedUserIds.contains(m.userId))
        .toList();
    if (toNudge.isEmpty) return;

    AppFeedback.tap();
    setState(() {
      for (final m in toNudge) {
        _nudgedUserIds.add(m.userId);
      }
    });

    int succeeded = 0;
    for (final member in toNudge) {
      try {
        await ref.read(wallActionsProvider.notifier).sendNoticeNudge(
              postId: widget.post.id,
              targetUserId: member.userId,
            );
        succeeded++;
      } catch (_) {}
    }

    if (mounted) {
      if (succeeded > 0) {
        AppFeedback.showSuccess(context,
            message: 'Reminders sent to $succeeded unseen member${succeeded > 1 ? 's' : ''}.');
      } else {
        AppFeedback.showError(context,
            message: 'Could not send reminders. Only In-Charges may nudge.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ledgerAsync = ref.watch(wallSeenLedgerProvider(
      postId: widget.post.id,
      wallType: widget.post.wallType,
      circleId: widget.post.circleId,
      pocketId: widget.post.pocketId,
    ));

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle bar
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: spaceSmall),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceMedium, spaceScreen, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Notice Reach',
                            style: AppTextStyles.headlineMedium
                                .copyWith(color: context.textPrimary)),
                        const SizedBox(height: 2),
                        Text(
                          widget.post.content.length > 50
                              ? '�'
                              : widget.post.content,
                          style: AppTextStyles.labelSmall
                              .copyWith(color: context.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded,
                        color: context.textSecondary, size: 20),
                  ),
                ],
              ),
            ),
            const SizedBox(height: spaceSmall),

            // Tab bar
            ledgerAsync.maybeWhen(
              data: (data) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                child: TabBar(
                  controller: _tabController,
                  labelColor: context.accent,
                  unselectedLabelColor: context.textSecondary,
                  indicatorColor: context.accent,
                  indicatorWeight: 2.5,
                  tabs: [
                    Tab(text: 'Seen (${data.seen.length})'),
                    Tab(text: 'Unseen (${data.unseen.length})'),
                  ],
                ),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
            const Divider(height: 1),

            Expanded(
              child: ledgerAsync.when(
                loading: () => const ShimmerList(itemCount: 5, itemHeight: 56),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(spaceScreen),
                  child: ErrorState.fromError(
                    e,
                    () => ref.invalidate(wallSeenLedgerProvider(
                      postId: widget.post.id,
                      wallType: widget.post.wallType,
                      circleId: widget.post.circleId,
                      pocketId: widget.post.pocketId,
                    )),
                  ),
                ),
                data: (data) {
                  return TabBarView(
                    controller: _tabController,
                    children: [
                      // Seen List
                      data.seen.isEmpty
                          ? Center(
                              child: Text('No members have opened this post yet.',
                                  style: AppTextStyles.bodyMedium
                                      .copyWith(color: context.textSecondary)),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: spaceScreen, vertical: spaceSmall),
                              itemCount: data.seen.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (ctx, i) {
                                final member = data.seen[i];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Avatar.person(
                                    url: member.avatarUrl,
                                    name: member.fullName,
                                    profileId: member.userId,
                                    size: MedallionSize.small,
                                  ),
                                  title: Text(member.fullName,
                                      style: AppTextStyles.labelLarge
                                          .copyWith(color: context.textPrimary)),
                                  trailing: Text(
                                    member.readAt != null
                                        ? _relativeSeenTime(member.readAt!)
                                        : 'read',
                                    style: AppTextStyles.labelSmall
                                        .copyWith(color: context.textSecondary),
                                  ),
                                );
                              },
                            ),

                      // Unseen List with In-App Nudge
                      data.unseen.isEmpty
                          ? Center(
                              child: Text('All members have read this notice!',
                                  style: AppTextStyles.bodyMedium
                                      .copyWith(color: context.textPrimary)),
                            )
                          : Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      spaceScreen, spaceSmall, spaceScreen, 4),
                                  child: Row(
                                    children: [
                                      Text(
                                        '${data.unseen.length} member${data.unseen.length > 1 ? 's' : ''} unread',
                                        style: AppTextStyles.labelSmall.copyWith(
                                          color: context.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const Spacer(),
                                      FilledButton.icon(
                                        onPressed: data.unseen.every((m) =>
                                                _nudgedUserIds.contains(m.userId))
                                            ? null
                                            : () => _nudgeAll(data.unseen),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: context.accent,
                                          foregroundColor: Colors.white,
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                        ),
                                        icon: const Icon(Icons.forward_to_inbox_rounded,
                                            size: 14),
                                        label: Text(
                                          'Nudge All (${data.unseen.where((m) => !_nudgedUserIds.contains(m.userId)).length})',
                                          style: AppTextStyles.labelSmall.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Divider(height: 1),
                                Expanded(
                                  child: ListView.separated(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: spaceScreen, vertical: spaceSmall),
                                    itemCount: data.unseen.length,
                                    separatorBuilder: (_, __) =>
                                        const Divider(height: 1),
                              itemBuilder: (ctx, i) {
                                final member = data.unseen[i];
                                final isNudged =
                                    _nudgedUserIds.contains(member.userId);
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Avatar.person(
                                    url: member.avatarUrl,
                                    name: member.fullName,
                                    profileId: member.userId,
                                    size: MedallionSize.small,
                                  ),
                                  title: Text(member.fullName,
                                      style: AppTextStyles.labelLarge
                                          .copyWith(color: context.textPrimary)),
                                  trailing: OutlinedButton.icon(
                                    onPressed:
                                        isNudged ? null : () => _nudge(member),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: isNudged
                                          ? context.textMuted
                                          : context.accent,
                                      side: BorderSide(
                                        color: isNudged
                                            ? context.hairline
                                            : context.accent,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                    ),
                                    icon: Icon(
                                      isNudged
                                          ? Icons.check_rounded
                                          : Icons.waving_hand_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      isNudged ? 'Nudged' : 'Nudge',
                                      style: AppTextStyles.labelSmall.copyWith(
                                        color: isNudged ? context.textMuted : context.accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
