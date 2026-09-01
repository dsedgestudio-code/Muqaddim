import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../widgets/more_tile.dart';
import '../shared/more_scaffold.dart';
import 'member_dashboard.dart';

/// The member's fourth tab.
///
/// Everything here works with the radio off (CLAUDE.md rule 14) — prayer times,
/// Qibla and the Islamic date are computed on-device. That is the point of the
/// member experience: the personal half of the app never depends on a server.
///
/// ⚠️ `showSharedTiles: false`. `SharedMoreTiles` offers Profile and Library,
/// and this screen already carries both in its own words under "You" — it is
/// the one role that never needed them added. Rendering both would list them
/// twice.
class MemberMoreScreen extends ConsumerWidget {
  const MemberMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MoreScaffold(
      currentIndex: 3,
      onTabSelected: (i) => memberTab(context, i),
      showSharedTiles: false,
      showUtilities: false,
      sections: [
        MoreSection('You', [
          // 103. The catalogue was readable by its own In-Charge and nobody
          // else, so no member screen had any reason to link to it. Now that
          // it opens, this is a member's way in — the feature is not finished
          // until somebody who is not a librarian can reach it.
          MoreTile(
            icon: Icons.menu_book_outlined,
            label: 'Library',
            subtitle: 'Browse the catalogue and read what is there.',
            onTap: () => context.push(Routes.books),
          ),
          MoreTile(
            icon: Icons.person_outline,
            label: 'My profile',
            subtitle: 'Name, phone, streak and attendance.',
            onTap: () => context.push(Routes.profile),
          ),
          MoreTile(
            icon: Icons.emoji_events_outlined,
            label: 'Badges',
            subtitle: 'What you have earned and what is next.',
            // ⚠️ `Routes.honours`, and the history is worth keeping. This was
            // BUILD_18 item 12: the tile navigated to a bare `/honours` while
            // the route was registered NESTED under `/member`, so it matched
            // nothing and the guard sent the member to their own dashboard.
            // The fix then was to spell the nested path. S9.2 has since moved
            // the route to a genuinely shared top-level `/honours`, so the
            // constant is now the right answer for a different reason —
            // In-Charges reach the same screen.
            onTap: () => context.push(Routes.honours),
          ),
        ]),
        MoreSection('Daily', [
          MoreTile(
            icon: Icons.mosque_outlined,
            label: 'Prayer times & Qibla',
            subtitle: 'Works offline — no signal needed.',
            onTap: () => context.push(Routes.utilities),
          ),
          MoreTile(
            icon: Icons.search,
            label: 'Search',
            subtitle: 'Members, programmes and whatever else your role covers.',
            onTap: () => context.push(Routes.search),
          ),
        ]),
      ],
    );
  }
}
