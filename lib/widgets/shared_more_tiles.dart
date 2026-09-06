import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/router.dart';
import 'more_tile.dart';
import 'section_header.dart';

/// The two destinations every signed-in person may reach, whatever they run.
///
/// ⚠️ THESE ROUTES WERE ALWAYS REACHABLE AND ALMOST NOTHING LINKED TO THEM.
/// `Routes.profile` and `Routes.books` are both in `router.dart`'s
/// `_sharedPrefixes`, so the guard admits every role — and yet only
/// `member_more_screen.dart` offered either. The Nazim, both In-Charges,
/// Finance and Library each had **no route to their own profile** and **no
/// route to the library**, which is BUILD_18 items 4 and 9.
///
/// One widget rather than two tiles pasted into six files, because the six
/// More screens have already drifted apart once — `finance_more_screen.dart` is
/// 362 lines against `library_more_screen.dart`'s 78 — and twelve copies would
/// be twelve places for the next change to be applied five-sevenths of the way.
///
/// `member_more_screen.dart` deliberately does NOT use this: it states both in
/// its own words, alongside Badges, and its wording is better for the audience
/// that has nothing else on the screen.
class SharedMoreTiles extends StatelessWidget {
  /// Shown above the tiles. Null omits it, for a screen that already has a
  /// heading in the right place.
  final String? sectionTitle;

  const SharedMoreTiles({this.sectionTitle = 'Yours', super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sectionTitle != null) SectionHeader(title: sectionTitle!),
        MoreTile(
          icon: Icons.person_outline,
          label: 'My profile',
          subtitle: 'Your photo, name and phone.',
          onTap: () => context.push(Routes.profile),
        ),
        MoreTile(
          icon: Icons.menu_book_outlined,
          label: 'Library',
          subtitle: 'Browse and read the catalogue.',
          onTap: () => context.push(Routes.books),
        ),
        // S9.2 — staff attend programmes and earn the same badges for it, and
        // `_memberTabs` is the only nav with an Honours tab. Until `/honours`
        // became a shared route this tile could not exist: the guard refused
        // `/member/honours` to every role but one, so the tile would have been
        // a trapdoor rather than a link.
        MoreTile(
          icon: Icons.emoji_events_outlined,
          label: 'My honours',
          subtitle: 'Your badges, standing and streak.',
          onTap: () => context.push(Routes.honours),
        ),
        // Circles and pockets are org-wide boards — an In-Charge or Finance
        // has as much reason to check where their circle or pocket stands as
        // any member does. `Routes.leaderboard` is shared for exactly that
        // reason (see router.dart); this is the tile that makes it reachable
        // for every role that has no bottom-nav tab pointed at it.
        MoreTile(
          icon: Icons.leaderboard_outlined,
          label: 'Leaderboard',
          subtitle: 'Circles, pockets and your own standing.',
          onTap: () => context.push(Routes.leaderboard),
        ),
        // ⚠️ HERE RATHER THAN ON EACH ROLE'S OWN MORE SCREEN, AND THAT IS THE
        // WHOLE POINT. All seven More screens render `SharedMoreTiles`, so one
        // tile reaches every role — and a role added later gets it without
        // anybody remembering to. Copying it into seven screens is how six of
        // them end up with it and the seventh quietly does not.
        MoreTile(
          icon: Icons.flag_outlined,
          label: 'Report a problem',
          subtitle: 'Something wrong or confusing? Tell the Nazim.',
          onTap: () => context.push(Routes.reportProblem),
        ),
      ],
    );
  }
}
