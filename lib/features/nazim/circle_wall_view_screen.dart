import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../providers/circles_provider.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

/// One circle's wall, as the Nazim sees it.
///
/// ── THE BUG THIS FIXES ────────────────────────────────────────────────────
/// `CircleWallsScreen` is the Nazim's survey of every circle's wall, and
/// tapping a row sent them to `${Routes.nazim}/circles/<id>` — the PROMOTION
/// screen, whose first section is "Circle In-Charge · Assign". Its own comment
/// argued for "the circle, and the post is already quoted above", but the
/// destination it named is where you go to staff a circle, not to read it. So
/// a Nazim tapping "Circle Noor has gone quiet" landed on an assign-an-
/// In-Charge page with no way to see the wall they had just been reading a
/// line of.
///
/// The useful next step from a quoted post is the rest of the posts. That is
/// this screen.
///
/// ── READ-ONLY, AND THAT IS A DESIGN DECISION, NOT A LIMITATION ────────────
/// `CircleWallsScreen` already says it: "The Nazim has their own wall for
/// saying things; standing over somebody else's and posting to it is a
/// different act." This screen keeps that. The database agrees — `wall_insert`
/// (99v) does permit a Nazim to post to any wall, so the restraint is the
/// app's, deliberately, and there is no composer here.
///
/// ⚠️ THE MODERATION MENU IS STILL WIRED, AND ON PURPOSE. `wallPostTile`
/// offers edit and delete only where RLS would allow them, and for a Nazim
/// that is both. Removing something that should not be on a circle's wall is
/// exactly the job a Nazim opens this screen to do — that is moderation, not
/// posting, and it is the one action this read-only view keeps.
class CircleWallViewScreen extends ConsumerWidget {
  final String circleId;

  const CircleWallViewScreen({required this.circleId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    final circle = ref.watch(circleByIdProvider(circleId)).valueOrNull;
    final async = ref.watch(wallForCircleProvider(circleId));

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        // The circle's name while it loads is unknown, not "Circle" — a header
        // that renames itself once the row arrives reads as a glitch, so the
        // fallback is the generic word and the name replaces it.
        title: circle?.name ?? 'Circle wall',
        subtitle: 'Read-only — post from your own wall',
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(wallForCircleProvider(circleId));
          await ref.read(wallForCircleProvider(circleId).future);
        },
        child: async.when(
          loading: () => const ShimmerList(itemHeight: 120),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(
                e, () => ref.invalidate(wallForCircleProvider(circleId))),
          ]),
          data: (rows) => rows.isEmpty
              ? const EmptyState(
                  illustration: EmptyStateArt.wall,
                  title: 'Nothing posted yet',
                  subtitle: 'This circle has not put anything on its wall.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(
                      top: spaceSmall, bottom: spaceXL),
                  itemCount: rows.length,
                  itemBuilder: (_, i) => wallPostTile(
                    context: context,
                    rsvpCacheKey: rsvpKey(rows.map((r) => r['id'] as String)),
                    ref: ref,
                    post: WallPost.fromJson(rows[i]),
                    me: profile,
                    // ⚠️ FALSE, AND NOT A SHORTCUT. `isScopeIncharge` asks
                    // "are you the In-Charge OF THIS WALL" — a Nazim is not,
                    // whatever else they are. Their own delete permission
                    // comes from `isNazim` inside `wallPostTile`, so passing
                    // true here would change nothing for them and would be a
                    // lie the next reader has to untangle.
                    isScopeIncharge: false,
                  ),
                ),
        ),
      ),
    );
  }
}
