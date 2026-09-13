import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';

/// What every other circle is saying — BUILD_18 item 29.
///
/// ⚠️ THE SILENT CIRCLES ARE THE POINT. A circle that has posted nothing keeps
/// its row here, worded as silence rather than left out. The Nazim opens this
/// to find out where nothing is happening at least as often as to read what is
/// — a list of circles WITH posts would answer only half the question and look
/// complete while doing it.
///
/// Read-only. The Nazim has their own wall for saying things; standing over
/// somebody else's and posting to it is a different act, and not one this
/// screen offers.
class CircleWallsScreen extends ConsumerWidget {
  const CircleWallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(circleWallOverviewProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Circle walls',
        subtitle: 'The latest from each circle',
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(circleWallOverviewProvider);
          await ref.read(circleWallOverviewProvider.future);
        },
        child: async.when(
          loading: () => const ShimmerList(itemHeight: 88),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(
                e, () => ref.invalidate(circleWallOverviewProvider)),
          ]),
          data: (rows) => rows.isEmpty
              ? const EmptyState(
                  illustration: EmptyStateArt.members,
                  title: 'No circles yet',
                  subtitle: 'Circle walls appear here once circles exist.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: spaceXL),
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final r = rows[i];
                    return AppCard(
                      title: r.circleName,
                      subtitle: r.isSilent
                          ? 'Nothing posted yet'
                          : '${r.authorName ?? "Someone"}: ${r.content}',
                      leading: Icon(
                        r.isSilent ? Icons.forum_outlined : Icons.forum_rounded,
                        color: r.isSilent ? context.textMuted : context.accent,
                      ),
                      // Replies are the reason this is not just a list of last
                      // posts: "posted, and nobody answered" is a different
                      // circle from "posted, and eleven replied".
                      trailingText: r.isSilent
                          ? null
                          : '${r.replies} '
                              'repl${r.replies == 1 ? 'y' : 'ies'}',
                      // ⚠️ WAS `${Routes.nazim}/circles/<id>` — THE PROMOTION
                      // SCREEN, whose first section is "Circle In-Charge ·
                      // Assign". The comment that used to sit here argued for
                      // "the circle", which is right, and then named the page
                      // you go to in order to STAFF a circle rather than to
                      // read it. So a Nazim tapping a quoted post landed on an
                      // assign-an-In-Charge page with no way back to the wall
                      // they had just been reading a line of.
                      //
                      // The useful next step from one quoted post is the rest
                      // of the posts.
                      onTap: () => context
                          .push('${Routes.nazim}/circle-walls/${r.circleId}'),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
