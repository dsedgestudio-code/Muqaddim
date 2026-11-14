import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_feedback.dart';
import '../../models/profile.dart';
import '../../providers/members_provider.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/confirm.dart';
import '../../widgets/wall_composer.dart';
import '../../widgets/wall_post_card.dart';

/// Compose / edit / delete, shared by all three wall screens.
///
/// The circle wall, the pocket wall and the member's read-only view of their
/// circle wall are three screens over one table. Before this, each one had its
/// own copy of the compose flow — and none of them had edit or delete at all,
/// so adding those would have meant writing each of them three times.
///
/// Kept as functions rather than a widget because the screens differ in their
/// scaffolding (one has a FAB, one has none) and only agree on the actions.

/// Whether [me] may post to a wall of [wallType] at all.
///
/// ⚠️ MIRRORS `wall_insert` (99u §3), which is what actually enforces it. A
/// wall is the In-Charge's noticeboard: everyone else receives the post as an
/// announcement and answers it. Before 99u the POCKET branch also allowed any
/// member of the pocket, so `pocket_wall_screen` showed a compose button to
/// everybody and the database accepted what it wrote.
///
/// Kept in one function rather than inlined per screen because the two are
/// only correct while they agree — a screen that offers a compose button RLS
/// will refuse is the same trapdoor as a link the router guard rejects.
///
/// The Nazim is included for completeness even though their router guard
/// refuses `/circle` and `/pocket` today; the predicate is about the rule, not
/// about which screens currently reach it.
bool mayPostToWall(Profile? me, String wallType) {
  if (me == null) return false;
  if (me.isNazim) return true;
  return switch (wallType) {
    'circle' => me.isCircleIncharge && me.circleId != null,
    // `isPocketIncharge` is a global flag, not a per-pocket one — the pocket
    // it applies to is the one on the profile, which is also the only pocket
    // wall these screens ever open.
    'pocket' => me.isBazmIncharge || (me.isPocketIncharge && me.pocketId != null),
    // The org wall is the Nazim's alone — handled by the `isNazim` short
    // circuit above, so nobody else reaches this branch and gets a yes.
    _ => false,
  };
}

/// Announce a freshly logged programme on its wall, asking who is coming.
///
/// Shared by every scope that logs programmes — the circle, the pocket, and the
/// Nazim's organisation-wide wall — so the announcement reads the same
/// everywhere and there is one place that knows the post has to carry
/// `program_id`. Without that link the attendance screen cannot find out who
/// answered, which is the entire point of asking.
///
/// Best-effort: the programme is already saved by the time this runs, so a
/// failure here loses the announcement, never the programme. The caller decides
/// whether to say so.
Future<void> announceProgram({
  required WidgetRef ref,
  required String wallType,
  String? scopeId,
  required String programId,
  required String name,
  required DateTime heldOn,
}) async {
  await ref.read(wallActionsProvider.notifier).post(
        wallType: wallType,
        scopeId: scopeId,
        content: '$name — ${heldOn.day}/${heldOn.month}/${heldOn.year}.\n'
            'Let us know if you can make it.',
        asksRsvp: true,
        programId: programId,
      );
}

/// Who a post to this scope will reach — SUGGESTIONS S5.1.
///
/// ⚠️ THE ORG WALL IS WORDED, NOT COUNTED, AND THAT IS DELIBERATE. Its audience
/// is defined by an RLS policy — `wall_select_org` after `114`, which is the
/// Nazim plus anyone holding a responsibility — not by a roster anybody can
/// count. A number derived here would be a second implementation of that
/// policy, free to drift from it, and a wrong reach figure on a noticeboard is
/// worse than none: it would be believed.
///
/// Circle and pocket ARE rosters, so those get the real figure. Null while the
/// count is still loading, which simply omits the line rather than showing a
/// spinner or a zero — a "0 members" flash on a wall with fifty people on it
/// is the one thing this must never do.
String? _audienceLine(
  WidgetRef ref, {
  required String wallType,
  String? scopeId,
}) {
  if (wallType == 'halqa') {
    return 'Goes to every active member in this Halqa.';
  }
  if (scopeId == null) return null;

  // ⚠️ `read`, NOT `watch`. This runs from a button's callback, not from a
  // build method — see the note further down this file about `wallPostTile`,
  // which is the same trap. A `watch` here would subscribe whatever happened
  // to be building, and the value is wanted once, at the moment the sheet
  // opens: a roster count that changed while someone typed would not change
  // who the post reaches anyway.
  final count = switch (wallType) {
    'circle' => ref.read(circleRosterCountProvider(scopeId)).valueOrNull,
    'pocket' => ref.read(pocketRosterCountProvider(scopeId)).valueOrNull,
    _ => null,
  };
  if (count == null) return null;

  final where = wallType == 'circle' ? 'this circle' : 'this pocket';
  return count == 1
      ? 'Goes to 1 member of $where.'
      : 'Goes to $count members of $where.';
}

/// Open the composer and post. Returns true when something was posted.
Future<bool> composeWallPost({
  required BuildContext context,
  required WidgetRef ref,
  /// Null on the org wall — an organisation-wide post belongs to no scope.
  required String wallType,
  String? scopeId,
  bool canPin = true,
}) async {
  final draft = await showWallComposer(
    context: context,
    audience: _audienceLine(ref, wallType: wallType, scopeId: scopeId),
    canPin: canPin,
  );
  if (draft == null || !context.mounted) return false;

  try {
    await ref.read(wallActionsProvider.notifier).post(
          wallType: wallType,
          scopeId: scopeId,
          content: draft.content,
          image: draft.image,
          asksRsvp: draft.asksRsvp,
          isPinned: draft.isPinned,
          eventDate: draft.eventDate,
          eventLocation: draft.eventLocation,
          pollQuestion: draft.pollQuestion,
          pollOptions: draft.pollOptions,
        );
    if (context.mounted) {
      AppFeedback.showSuccess(context,
          message: 'Posted. Everyone on this wall has been notified.');
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      AppFeedback.showError(context, message: _explain(e, 'post that'));
    }
    return false;
  }
}

/// One post, with the actions this viewer is actually allowed to perform.
///
/// The permission checks mirror `wall_update_scoped` and `wall_delete_scoped`
/// exactly. RLS is what enforces them; matching here is what stops the menu
/// offering a Delete that fails.
Widget wallPostTile({
  required BuildContext context,
  required WidgetRef ref,
  required WallPost post,
  required Profile? me,
  required bool isScopeIncharge,
  /// Every post on this page, so the tally query asks for the posts actually
  /// on screen instead of an arbitrary slice — bugv2 CORE-02. Shared by every
  /// card in one list, so the five cards on a wall make ONE request between
  /// them rather than five.
  required String rsvpCacheKey,
}) {
  final viewerId = me?.id ?? '';
  final isNazim = me?.isNazim ?? false;

  final mayEdit = post.canEdit(viewerId: viewerId, isNazim: isNazim);
  final mayDelete = post.canDelete(
    viewerId: viewerId,
    isNazim: isNazim,
    isScopeIncharge: isScopeIncharge,
  );
  final canSeeReach = isNazim || isScopeIncharge;

  // The watch belongs inside a build method of its own.
  //
  // Every wall screen calls this from a `ListView.builder` itemBuilder, which
  // Flutter invokes lazily while laying the list out — after the screen's own
  // `build` has returned. Watching the screen's ref from there happens to work
  // in this Riverpod version, but it subscribes the whole screen rather than
  // the row, so one answer arriving rebuilds every post on the wall.
  //
  // `Consumer` scopes the subscription to one card and keeps the watch where
  // Riverpod expects it.
  return Consumer(
    builder: (context, cardRef, _) {
      final rsvp = cardRef.watch(wallRsvpProvider(rsvpCacheKey)).valueOrNull;

      return WallPostCard(
        post: post,
        showReach: canSeeReach,
        onEdit: mayEdit ? () => _edit(context, ref, post, canPin: canSeeReach) : null,
        onDelete: mayDelete ? () => _confirmDelete(context, ref, post) : null,
        tally: rsvp?.counts[post.id],
        myResponse: rsvp?.mine[post.id],
        // The author does not answer their own invitation — they called the
        // gathering. Offering them the buttons would let the count include the
        // one person whose attendance was never in question.
        onRespond:
            post.asksRsvp && post.authorId != viewerId && viewerId.isNotEmpty
                ? (r) => _respond(context, ref, post.id, r)
                : null,
      );
    },
  );
}

Future<void> _respond(
  BuildContext context,
  WidgetRef ref,
  String postId,
  String? response,
) async {
  try {
    await ref
        .read(wallActionsProvider.notifier)
        .respond(postId: postId, response: response);
  } catch (e) {
    if (context.mounted) {
      AppFeedback.showError(context, message: _explain(e, 'save your answer'));
    }
  }
}

Future<void> _edit(
  BuildContext context,
  WidgetRef ref,
  WallPost post, {
  bool canPin = true,
}) async {
  final draft = await showWallComposer(
    context: context,
    initialContent: post.content,
    initialImageUrl: post.imageUrl,
    initialAsksRsvp: post.asksRsvp,
    initialIsPinned: post.isPinned,
    initialEventDate: post.eventDate,
    initialEventLocation: post.eventLocation,
    canPin: canPin,
  );
  if (draft == null || !context.mounted) return;

  try {
    await ref.read(wallActionsProvider.notifier).edit(
          postId: post.id,
          content: draft.content,
          image: draft.image,
          removeImage: draft.removeImage,
          asksRsvp: draft.asksRsvp,
          isPinned: draft.isPinned,
          eventDate: draft.eventDate,
          eventLocation: draft.eventLocation,
        );
    if (context.mounted) {
      AppFeedback.showSuccess(context, message: 'Post updated.');
    }
  } catch (e) {
    if (context.mounted) {
      AppFeedback.showError(context, message: _explain(e, 'save that edit'));
    }
  }
}

Future<void> _confirmDelete(
    BuildContext context, WidgetRef ref, WallPost post) async {
  final ok = await ConfirmDialog.show(
    context,
    title: 'Delete this post?',
    message: post.content.length > 120
        ? '${post.content.substring(0, 120)}…'
        : post.content,
    actionLabel: 'Delete',
    isDestructive: true,
  );
  if (ok != true || !context.mounted) return;

  try {
    await ref.read(wallActionsProvider.notifier).remove(post.id);
    if (context.mounted) {
      AppFeedback.showSuccess(context, message: 'Post removed.');
    }
  } catch (e) {
    if (context.mounted) {
      AppFeedback.showError(context, message: _explain(e, 'delete that'));
    }
  }
}

/// Turn a Postgres failure into something a person can act on.
///
/// A raw `PostgrestException` reaching a member reads as a crash. The two
/// cases worth separating are the ones that are not the user's fault to fix by
/// retrying: RLS refused them, or they are offline.
String _explain(Object e, String action) {
  final s = e.toString().toLowerCase();
  if (s.contains('row-level security') ||
      s.contains('permission') ||
      s.contains('42501')) {
    return 'You do not have permission to $action on this wall. If you think '
        'that is wrong, ask your In-Charge.';
  }
  if (s.contains('socket') ||
      s.contains('network') ||
      s.contains('failed host lookup')) {
    return 'No connection, so we could not $action. It will work once you '
        'are back online.';
  }
  return 'Could not $action. Nothing was changed.';
}
