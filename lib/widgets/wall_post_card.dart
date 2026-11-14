import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../providers/wall_provider.dart';
import 'avatar.dart';
import 'icon_medallion.dart';
import 'rsvp_answers_sheet.dart';
import 'rsvp_bar.dart';
import 'wall_poll_widget.dart';
import 'wall_seen_sheet.dart';

/// One post on a circle or pocket wall.
class WallPostCard extends StatelessWidget {
  final WallPost post;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onImageTap;
  final RsvpTally? tally;
  final String? myResponse;
  final ValueChanged<String?>? onRespond;
  final bool showReach;

  const WallPostCard({
    required this.post,
    this.onEdit,
    this.onDelete,
    this.onImageTap,
    this.tally,
    this.myResponse,
    this.onRespond,
    this.showReach = false,
    super.key,
  });

  String _formatEventDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final minuteStr = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    return '${dt.day} ${months[dt.month - 1]} · $hour12:$minuteStr $period';
  }

  Future<void> _openMaps(String location) async {
    final query = Uri.encodeComponent(location);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  String get _relativeTime {
    final diff = DateTime.now().difference(post.postedAt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${post.postedAt.day}/${post.postedAt.month}/${post.postedAt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: spaceScreen,
        vertical: spaceMicro,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        // Clipped so the image can run edge to edge inside the card's radius
        // instead of floating in padding with its own smaller corners.
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (post.isPinned)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    horizontal: spaceStandard, vertical: 6),
                color: colorWarning.withValues(alpha: 0.12),
                child: Row(
                  children: [
                    const Icon(Icons.push_pin_rounded,
                        size: 14, color: colorWarning),
                    const SizedBox(width: 6),
                    Text(
                      'PINNED NOTICE',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: colorWarning,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceStandard, spaceStandard, spaceSmall, spaceSmall),
              child: Row(
                children: [
                  post.wallAvatarUrl == null && post.wallName == null
                      ? Avatar.person(
                          url: post.authorAvatarUrl,
                          name: post.authorName,
                          profileId: post.authorId,
                          size: MedallionSize.small,
                        )
                      : Avatar.entity(
                          url: post.wallAvatarUrl ?? post.authorAvatarUrl,
                          name: post.wallName ?? post.authorName,
                          size: MedallionSize.small,
                        ),
                  const SizedBox(width: spaceMedium),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.authorName,
                          style: AppTextStyles.labelLarge
                              .copyWith(color: context.textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            Text(_relativeTime,
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: context.textSecondary)),
                            if (post.editedAt != null) ...[
                              Text(' · ',
                                  style: AppTextStyles.labelSmall
                                      .copyWith(color: context.textMuted)),
                              Text('edited',
                                  style: AppTextStyles.labelSmall
                                      .copyWith(color: context.textMuted)),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.menu_rounded,
                        size: 20, color: context.textSecondary),
                    tooltip: 'Post options',
                    onSelected: (v) {
                      switch (v) {
                        case 'copy':
                          Clipboard.setData(ClipboardData(text: post.content));
                          AppFeedback.showSuccess(context,
                              message: 'Notice text copied to clipboard.');
                          break;
                        case 'edit':
                          onEdit?.call();
                          break;
                        case 'delete':
                          onDelete?.call();
                          break;
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'copy',
                        child: Row(
                          children: [
                            Icon(Icons.copy_rounded, size: 16),
                            SizedBox(width: 8),
                            Text('Copy text'),
                          ],
                        ),
                      ),
                      if (onEdit != null)
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 16),
                              SizedBox(width: 8),
                              Text('Edit'),
                            ],
                          ),
                        ),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded,
                                  size: 16, color: colorRed),
                              SizedBox(width: 8),
                              Text('Delete', style: TextStyle(color: colorRed)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            if (post.content.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceStandard, 0, spaceStandard, spaceMedium),
                child: Text(
                  post.content,
                  style: AppTextStyles.bodyLarge
                      .copyWith(color: context.textPrimary),
                ),
              ),

            if (post.isEvent)
              Container(
                margin: const EdgeInsets.fromLTRB(
                    spaceStandard, 0, spaceStandard, spaceMedium),
                padding: const EdgeInsets.all(spaceMedium),
                decoration: BoxDecoration(
                  color: context.insetSurface,
                  borderRadius: BorderRadius.circular(radiusCard),
                  border: Border.all(color: context.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (post.eventDate != null)
                      Row(
                        children: [
                          Icon(Icons.event_rounded,
                              size: 16, color: context.accent),
                          const SizedBox(width: 8),
                          Text(
                            _formatEventDate(post.eventDate!),
                            style: AppTextStyles.labelLarge.copyWith(
                              color: context.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    if (post.eventLocation != null &&
                        post.eventLocation!.isNotEmpty) ...[
                      if (post.eventDate != null) const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.place_outlined,
                              size: 16, color: context.textSecondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              post.eventLocation!,
                              style: AppTextStyles.bodyMedium
                                  .copyWith(color: context.textSecondary),
                            ),
                          ),
                          InkWell(
                            onTap: () => _openMaps(post.eventLocation!),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.directions_outlined,
                                      size: 14, color: context.accent),
                                  const SizedBox(width: 4),
                                  Text('Directions',
                                      style: AppTextStyles.labelSmall.copyWith(
                                          color: context.accent,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

            if (post.imageUrl != null)
              GestureDetector(
                onTap: onImageTap,
                child: Image.network(
                  post.imageUrl!,
                  width: double.infinity,
                  height: 220,
                  fit: BoxFit.cover,
                  frameBuilder: (_, child, frame, wasSync) =>
                      wasSync || frame != null
                          ? child
                          : Container(
                              height: 220,
                              color: context.insetSurface,
                            ),
                  errorBuilder: (_, __, ___) => Container(
                    height: 220,
                    color: context.insetSurface,
                    alignment: Alignment.center,
                    child: const IconMedallion(
                      icon: Icons.image_not_supported_outlined,
                      tone: MedallionTone.ghost,
                    ),
                  ),
                ),
              ),

            WallPollWidget(postId: post.id),

            if (post.asksRsvp)
              RsvpBar(
                tally: tally,
                mine: myResponse,
                onRespond: post.invitationClosed ? null : onRespond,
                closed: post.invitationClosed,
                programName: post.programName,
                onOpenAnswers: (tally?.total ?? 0) == 0
                    ? null
                    : () => RsvpAnswersSheet.open(
                          context,
                          postId: post.id,
                          programName: post.programName,
                        ),
              ),

            if (showReach)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceStandard, spaceSmall, spaceStandard, spaceSmall),
                child: Row(
                  children: [
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: () =>
                          WallSeenSheet.open(context, post: post),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.textSecondary,
                        side: BorderSide(color: context.hairline),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.remove_red_eye_outlined,
                          size: 14),
                      label: const Text(
                        'Audience Reach',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
