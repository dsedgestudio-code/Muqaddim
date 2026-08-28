import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../providers/wall_provider.dart';
import 'avatar.dart';
import 'icon_medallion.dart';

/// One post on a circle or pocket wall.
///
/// Takes a [WallPost] rather than loose strings: the card now needs the
/// author's id and avatar as well as their name, and a six-argument
/// constructor of plain values was one `content`/`authorName` swap away from
/// putting somebody's name in the body of their own post.
///
/// ── ACTIONS ARE OFFERED ONLY WHEN THEY WILL WORK ──────────────────────────
/// `onEdit` and `onDelete` are null unless RLS would actually allow them. The
/// database is what enforces the rule — this keeps the menu from showing a
/// member a Delete that fails, which is the same trapdoor class as a button
/// linking somewhere the router guard refuses.
class WallPostCard extends StatelessWidget {
  final WallPost post;

  /// Null when this viewer may not rewrite it — an In-Charge may moderate a
  /// post away but never edit someone else's words.
  final VoidCallback? onEdit;

  final VoidCallback? onDelete;

  /// Full-size view. Null leaves the image inert rather than falsely tappable.
  final VoidCallback? onImageTap;

  /// How everyone has answered so far. Null while the counts are still loading.
  final RsvpTally? tally;

  /// This viewer's own answer — `yes`, `no`, `maybe`, or null for unanswered.
  final String? myResponse;

  /// Answer, change an answer, or withdraw one (null). Null CALLBACK means
  /// this viewer does not get to answer at all — the post did not ask, or they
  /// wrote it.
  final ValueChanged<String?>? onRespond;

  const WallPostCard({
    required this.post,
    this.onEdit,
    this.onDelete,
    this.onImageTap,
    this.tally,
    this.myResponse,
    this.onRespond,
    super.key,
  });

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
    final hasActions = onEdit != null || onDelete != null;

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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceStandard, spaceStandard, spaceSmall, spaceSmall),
              child: Row(
                children: [
                  // Was a CircleAvatar. The design system bans it, and now
                  // that members can have a photo this is where it shows up
                  // most — a wall is the one screen that is mostly faces.
                  Avatar(
                    url: post.authorAvatarUrl,
                    name: post.authorName,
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
                              // Stated, not hidden. Someone who read the first
                              // version deserves to know it changed.
                              Text('edited',
                                  style: AppTextStyles.labelSmall
                                      .copyWith(color: context.textMuted)),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (hasActions)
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_horiz_rounded,
                          size: 20, color: context.textSecondary),
                      tooltip: 'Post options',
                      onSelected: (v) =>
                          v == 'edit' ? onEdit?.call() : onDelete?.call(),
                      itemBuilder: (_) => [
                        if (onEdit != null)
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                        if (onDelete != null)
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete',
                                style: TextStyle(color: colorRed)),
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

            if (post.imageUrl != null)
              GestureDetector(
                onTap: onImageTap,
                child: Image.network(
                  post.imageUrl!,
                  width: double.infinity,
                  // Capped rather than free: a portrait photo at natural aspect
                  // would push the next post entirely off screen, and a wall is
                  // read by scrolling past things.
                  height: 220,
                  fit: BoxFit.cover,
                  // Reserves the same height while loading, so the feed does
                  // not jump as images arrive under the reader's thumb.
                  frameBuilder: (_, child, frame, wasSync) =>
                      wasSync || frame != null
                          ? child
                          : Container(
                              height: 220,
                              color: context.insetSurface,
                            ),
                  // Rule 14 — this app works offline. A failed image is a quiet
                  // placeholder, never a broken-image glyph on a member's post.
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

            if (post.asksRsvp)
              _RsvpBar(
                tally: tally,
                mine: myResponse,
                onRespond: onRespond,
              ),
          ],
        ),
      ),
    );
  }
}

/// The answer strip under an invitation.
///
/// Shown to the In-Charge too — with [onRespond] null they get the count and
/// no buttons, which is the whole reason they ticked the box.
class _RsvpBar extends StatelessWidget {
  final RsvpTally? tally;
  final String? mine;
  final ValueChanged<String?>? onRespond;

  const _RsvpBar({required this.tally, required this.mine, this.onRespond});

  static const _options = [
    ('yes', "I'll be there", Icons.check_rounded),
    ('maybe', 'Maybe', Icons.help_outline_rounded),
    ('no', "Can't make it", Icons.close_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final t = tally;

    return Container(
      width: double.infinity,
      // A groove, not a hairline. `context.hairline` is a saturated blue in
      // dark mode and would read as a filled band rather than a recess.
      color: context.insetSurface,
      padding: const EdgeInsets.fromLTRB(
          spaceStandard, spaceMedium, spaceStandard, spaceMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // Never "0 coming". The state every invitation starts in should
            // not read as a failed one.
            t == null || t.total == 0
                ? 'No answers yet'
                : '${t.yes} coming'
                    '${t.maybe > 0 ? '  ·  ${t.maybe} maybe' : ''}'
                    '${t.no > 0 ? '  ·  ${t.no} cannot' : ''}',
            style: AppTextStyles.labelSmall
                .copyWith(color: context.textSecondary),
          ),
          if (onRespond != null) ...[
            const SizedBox(height: spaceSmall),
            Wrap(
              spacing: spaceSmall,
              runSpacing: spaceSmall,
              children: [
                for (final (value, label, icon) in _options)
                  ChoiceChip(
                    selected: mine == value,
                    // Tapping your current answer withdraws it. Withdrawing is
                    // not the same as answering "no" — one is silence, the
                    // other is information the In-Charge can plan around.
                    onSelected: (_) =>
                        onRespond!(mine == value ? null : value),
                    avatar: Icon(icon,
                        size: 16,
                        color: mine == value
                            ? colorWhite
                            : context.textSecondary),
                    label: Text(label),
                    labelStyle: AppTextStyles.labelSmall.copyWith(
                      color: mine == value ? colorWhite : context.textPrimary,
                    ),
                    selectedColor: context.accent,
                    backgroundColor: context.cardSurface,
                    showCheckmark: false,
                    side: BorderSide(color: context.hairline),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
