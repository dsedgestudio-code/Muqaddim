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
        // ⚠️ THE BOARD LEADS THIS BLOCK, AND IT DID NOT USED TO.
        //
        // Owner, on seeing every role's More screen rendered: the leaderboard
        // "should be accessible by all" and they could not find it outside the
        // member's tab. It WAS reachable — this tile has always been here, and
        // the screen it opens is the same one the Nazim gets, all three boards
        // and no role gating anywhere in it. It was simply fifth in a block
        // that renders BELOW the role's own sections, which on the Finance
        // More screen puts it under four ledgers, the closed-months list and
        // the handover briefing. Reachable and undiscoverable are not the same
        // thing, and a board nobody opens is a board that does not exist.
        MoreTile(
          icon: Icons.leaderboard_outlined,
          label: 'Leaderboard',
          subtitle: 'Members, circles and pockets — the same board the '
              'Nazim sees.',
          onTap: () => context.push(Routes.leaderboard),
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
        // Shared for the same reason honours is: every role prays, and the
        // record now carries ranking, so everybody needs to be able to read
        // their own month rather than only the five chips for today.
        MoreTile(
          icon: Icons.mosque_outlined,
          label: 'My Namaz record',
          subtitle: 'Every prayer, month by month.',
          onTap: () => context.push(Routes.prayers),
        ),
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
