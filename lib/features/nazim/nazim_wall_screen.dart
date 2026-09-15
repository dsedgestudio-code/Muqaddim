import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

/// The Nazim's wall — one noticeboard for the whole Jamiat.
///
/// The Nazim had no wall at all: `wall_type` was `CHECK IN ('circle','pocket')`,
/// so the one person who speaks to the entire organisation had to ask eight
/// Circle In-Charges to relay it. `99v` §3 adds the third scope.
///
/// ⚠️ RUFQA AND IN-CHARGES ONLY — the owner's decision, enforced by
/// `wall_select_org`. Ordinary members are reached through their own Circle
/// In-Charge, which is also how every other instruction in this organisation
/// travels. The empty state says so, because a Nazim posting here needs to know
/// who is actually going to read it.
///
/// It has no scope id: an org post belongs to no circle and no pocket, and
/// `wall_posts_one_scope` requires both columns to be NULL for this type.
class NazimWallScreen extends ConsumerWidget {
  const NazimWallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = watchProfile(ref);
    if (me == null) return const Scaffold(body: ShimmerList());

    final wallAsync = ref.watch(orgWallProvider);

    return Scaffold(
      appBar: const AppHeader(
        title: 'Halqa Wall',
        subtitle: 'Rufqa and In-Charges',
      ),
      floatingActionButtonLocation: aboveNavCapsule,
      floatingActionButton: mayPostToWall(me, 'halqa')
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => composeWallPost(
                context: context,
                ref: ref,
                wallType: 'halqa',
              ),
              icon: const Icon(Icons.campaign_outlined),
              label: const Text('Announce'),
            )
          : null,
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(orgWallProvider)),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing announced yet',
              subtitle: 'Anything posted here reaches every Rufqa and '
                  'In-Charge at once. Members hear it from their own Circle '
                  'In-Charge.',
            );
          }

          final posts = rows.map(WallPost.fromJson).toList();

          return ListView.builder(
            padding: const EdgeInsets.only(
                top: spaceSmall, bottom: navCapsuleHeight + spaceXL),
            itemCount: posts.length,
            itemBuilder: (_, i) => wallPostTile(
              context: context,
              rsvpCacheKey: rsvpKey(posts.map((p) => p.id)),
              ref: ref,
              post: posts[i],
              me: me,
              // The Nazim moderates this wall, and `isNazim` already grants
              // that inside `wallPostTile` — passing it twice would be two
              // sources for one rule.
              isScopeIncharge: false,
            ),
          );
        },
      ),
    );
  }
}
