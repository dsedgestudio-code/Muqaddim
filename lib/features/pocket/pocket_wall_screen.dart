import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/pocket_ic_provider.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

/// This pocket's wall.
///
/// ⚠️ A NOTICEBOARD, NOT A CONVERSATION — and it did not used to be. `wall_insert`
/// (99d §5) was wider here than on a circle wall: the Bazm In-Charge, the Pocket
/// In-Charge AND any member of the pocket could post, and this screen showed the
/// compose button to all of them. `99u` §3 narrows the policy to the two
/// In-Charges; [mayPostToWall] is what keeps the button in step with it.
///
/// Everyone else receives a post as an announcement and answers it — see the
/// RSVP strip on [WallPostCard].
class PocketWallScreen extends ConsumerWidget {
  const PocketWallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallAsync = ref.watch(myPocketWallProvider);
    final me = watchProfile(ref);

    return Scaffold(
      appBar: const AppHeader(title: 'Pocket Wall'),
      floatingActionButton: mayPostToWall(me, 'pocket')
          ? FloatingActionButton.extended(
              onPressed: () => _compose(context, ref, me?.pocketId),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Post'),
            )
          : null,
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(myPocketWallProvider)),
        data: (rows) {
          if (rows.isEmpty) {
            return EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing posted yet',
              // An empty state that tells a reader to post, on a wall they
              // cannot post to, is a dead end dressed as an invitation.
              subtitle: mayPostToWall(me, 'pocket')
                  ? 'Share news, reminders or a gathering with your pocket. '
                      'Everyone gets a notification.'
                  : 'News and reminders from your In-Charge appear here.',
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
              isScopeIncharge: me?.isPocketIncharge ?? false,
            ),
          );
        },
      ),
    );
  }

  Future<void> _compose(
      BuildContext context, WidgetRef ref, String? pocketId) async {
    if (pocketId == null) {
      AppFeedback.showInfo(context,
          message: 'You are not in a pocket, so there is no wall to post to.');
      return;
    }
    await composeWallPost(
      context: context,
      ref: ref,
      wallType: 'pocket',
      scopeId: pocketId,
    );
  }
}
