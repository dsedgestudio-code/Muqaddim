import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../providers/member_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../../providers/wall_provider.dart';
import '../shared/wall_actions.dart';
import '../shared/role_shell.dart';
import 'member_dashboard.dart';

/// The circle wall, read-only.
///
/// No compose button, and that is not the enforcement — 99d §5 narrowed
/// `wall_insert` so only the Circle In-Charge and the Nazim may post to a
/// circle wall. Before that, `my_circle_id()` matched any member's own circle
/// and every member could post; hiding the button would have left the API open.
class MemberWallScreen extends ConsumerWidget {
  const MemberWallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final wallAsync = ref.watch(myCircleWallProvider);

    return RoleShell(
      profile: profile,
      currentIndex: 2,
      onTabSelected: (i) => memberTab(context, i),
      appBar: const AppHeader(title: 'Circle Wall'),
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(myCircleWallProvider)),
        data: (posts) {
          if (posts.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing posted yet',
              subtitle: 'News and reminders from your Circle In-Charge appear '
                  'here.',
            );
          }

          final wall = posts.map(WallPost.fromJson).toList();

          return ListView.builder(
            padding: const EdgeInsets.only(
                top: spaceSmall, bottom: navCapsuleHeight + spaceXL),
            itemCount: wall.length,
            itemBuilder: (_, i) => wallPostTile(
              context: context,
              ref: ref,
              post: wall[i],
              me: profile,
              // A member is never the In-Charge of the circle they read. They
              // still get Edit and Delete on their OWN post — a member can be
              // the author here if they were an In-Charge when they wrote it,
              // or if the Nazim posted while holding a member profile.
              // `wallPostTile` works that out from the post, not from a flag
              // this screen would have to keep in step.
              isScopeIncharge: false,
            ),
          );
        },
      ),
    );
  }
}
