import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/circle_ic_provider.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

/// The circle's wall.
///
/// Visibility is decided by `wall_select_circle`: the Nazim, this circle's
/// In-Charge, and members of this circle. Posting requires
/// `posted_by = auth.uid()` AND that the wall belongs to the poster's own
/// circle, so a post cannot be planted on another circle's wall.
///
/// Edit and delete arrived with `99t` — before it, `wall_posts` had no UPDATE
/// policy at all, and although DELETE was permitted the screens never offered
/// it. See [wallPostActions] for the shared wiring.
class CircleWallScreen extends ConsumerWidget {
  const CircleWallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallAsync = ref.watch(circleWallProvider);
    final me = watchProfile(ref);

    return Scaffold(
      appBar: const AppHeader(title: 'Circle Wall'),
      // The route guard already keeps everyone but the Circle In-Charge out of
      // `/circle`, so this is belt and braces — but it is the SAME predicate
      // the pocket wall uses and `wall_insert` enforces, which is what stops
      // the three drifting apart the next time one of them is edited.
      floatingActionButton: mayPostToWall(me, 'circle')
          ? FloatingActionButton.extended(
              onPressed: () => _compose(context, ref, me?.circleId),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Post'),
            )
          : null,
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(circleWallProvider)),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing posted yet',
              subtitle:
                  'Share news, reminders or encouragement with your circle. '
                  'Everyone gets a notification.',
            );
          }

          final posts = rows.map(WallPost.fromJson).toList();

          return ListView.builder(
            padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
            itemCount: posts.length,
            itemBuilder: (_, i) => wallPostTile(
              context: context,
              rsvpCacheKey: rsvpKey(posts.map((p) => p.id)),
              ref: ref,
              post: posts[i],
              me: me,
              // The Circle In-Charge moderates their own wall — they may
              // remove a post they did not write, but never rewrite one.
              isScopeIncharge: me?.isCircleIncharge ?? false,
            ),
          );
        },
      ),
    );
  }

  Future<void> _compose(
      BuildContext context, WidgetRef ref, String? circleId) async {
    if (circleId == null) {
      AppFeedback.showInfo(context,
          message: 'You are not in a circle yet, so there is no wall to post '
              'to. Once your join request is approved this will open.');
      return;
    }
    await composeWallPost(
      context: context,
      ref: ref,
      wallType: 'circle',
      scopeId: circleId,
    );
  }
}
