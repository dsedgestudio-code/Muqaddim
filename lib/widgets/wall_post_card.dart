import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../providers/wall_provider.dart';
import 'avatar.dart';
import 'icon_medallion.dart';
import 'rsvp_answers_sheet.dart';
import 'rsvp_bar.dart';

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
                  // 126: on a circle or pocket wall the tile is the WALL's
                  // own picture, not the author's face. Only that entity's
                  // In-Charge can post here (the wall_insert policy in 99v),
                  // so every post is the circle speaking officially — and
                  // D-017's requirement, that the reader can see who acted in
                  // an official capacity, is carried by the NAME below, which
                  // is still the author's.
                  //
                  // The org wall has no entity, so it falls through to the
                  // author's face — the only identity a post there has.
                  // 26a0Fe0f PERSON OR ENTITY DEPENDING ON THE WALL, and the
                  // insignia may only ride the first. On a circle or pocket
                  // wall this face is the CIRCLE's picture; only the org wall,
                  // which has no entity, falls through to the author's own —
                  // and only there can it be the Nazim's.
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
              RsvpBar(
                tally: tally,
                mine: myResponse,
                // ⚠️ A GATHERING THAT HAS HAPPENED CANNOT BE ANSWERED — item
                // 10a as the owner actually meant it.
                //
                // The strip stayed live forever. Scrolling back through a wall
                // and tapping "I'll be there" on last month's programme
                // recorded a real answer, into the shared tally the In-Charge
                // reads as expected attendance. The owner found it by tapping
                // around old posts, which is exactly how anybody would.
                //
                // Null, not swallowed: the chips disable rather than accepting
                // a tap that means nothing — the same dead-affordance rule this
                // codebase applies to a closed month and a full shelf.
                onRespond: post.invitationClosed ? null : onRespond,
                closed: post.invitationClosed,
                programName: post.programName,
                // BUILD_18 item 10b. Only once somebody has answered: a
                // chevron opening an empty list is a promise the sheet
                // cannot keep.
                onOpenAnswers: (tally?.total ?? 0) == 0
                    ? null
                    : () => RsvpAnswersSheet.open(
                          context,
                          postId: post.id,
                          programName: post.programName,
                        ),
              ),
          ],
        ),
      ),
    );
  }
}
