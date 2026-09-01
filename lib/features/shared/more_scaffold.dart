import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shared_more_tiles.dart';
import '../../widgets/shimmer_list.dart';
import 'role_shell.dart';

/// One titled block of a More screen.
///
/// Holds arbitrary widgets rather than only [MoreTile]s: Finance's More screen
/// carries a handover card and a loop over closed months, and a section type
/// that only accepted tiles would have forced that screen back out of the
/// shared scaffold — which is how the seven copies happened in the first place.
class MoreSection {
  final String title;
  final List<Widget> children;

  const MoreSection(this.title, this.children);
}

/// The shape every More screen shares — SUGGESTIONS 3D-2.
///
/// ── WHY THIS EXISTS ───────────────────────────────────────────────────────
///
/// Seven More screens repeated one structure: `RoleShell` + `AppHeader` +
/// a `ListView` with the nav-capsule padding + `SectionHeader`/`MoreTile` runs
/// + `SharedMoreTiles` + `MoreAppSection`. 1,017 lines of it.
///
/// The drift was already visible and already costly. The comment explaining
/// the bottom padding — the one that records WHY it is `navCapsuleHeight +
/// spaceXL` and not `spaceXL`, after Sign out sat permanently underneath the
/// floating capsule for every role — had been copy-pasted into all seven, and
/// in two of them the first line had been duplicated in the paste. That is the
/// cheapest possible evidence that one structure was being maintained seven
/// times.
///
/// ── DAILY WORK AND ADMIN ARE SEPARATED ────────────────────────────────────
///
/// [admin] renders last, under its own header. Archive, reassign, opening
/// balance and one-time calibration are rare and some of them are hard to undo;
/// sitting them between two everyday rows means the everyday rows train your
/// thumb to land next to them.
///
/// ⚠️ AND THE SECTIONS KEEP THEIR OWN NAMES. The original proposal was two
/// sections for every screen, "Daily" and "Admin", with the daily tiles sorted
/// by tap frequency. Flattening Finance's `Ledgers` and `Closed months` into
/// one generic "Daily" would lose real grouping, and re-sorting tiles by usage
/// moves them under the reader's thumb — muscle memory beats frequency
/// ordering, which is why keyboards and car controls do not reorder either.
/// What survives is the half that was right: dangerous things live apart from
/// routine things, in a fixed and learnable place.
class MoreScaffold extends ConsumerWidget {
  /// This role's index for its own bottom nav — the More tab.
  final int currentIndex;

  final ValueChanged<int> onTabSelected;

  /// Everyday blocks, in the order the role reads them.
  final List<MoreSection> sections;

  /// Rare or destructive rows. Empty means no Admin header is drawn at all —
  /// a heading over nothing is worse than no heading.
  final List<Widget> admin;

  /// Profile and Library, which every role can reach and six of seven linked
  /// to from nowhere (BUILD_18 items 4 and 9).
  final bool showSharedTiles;

  /// The member screen words its utilities entry itself, so it opts out.
  final bool showUtilities;

  const MoreScaffold({
    required this.currentIndex,
    required this.onTabSelected,
    required this.sections,
    this.admin = const [],
    this.showSharedTiles = true,
    this.showUtilities = true,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    return RoleShell(
      profile: profile,
      currentIndex: currentIndex,
      onTabSelected: onTabSelected,
      appBar: const AppHeader(title: 'More'),
      body: ListView(
        // ⚠️ MUST clear the floating nav capsule. `RoleShell` sets
        // `extendBody: true`, so the capsule hovers OVER the last 76pt of this
        // list — and Sign out is the final row. Padding of only `spaceXL` left
        // it permanently underneath the bar, for every role, which is why
        // nobody could find it. The dashboards all got this right; the More
        // screens did not. Stated once now, rather than seven times.
        padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
        children: [
          for (final section in sections) ...[
            SectionHeader(title: section.title),
            ...section.children,
          ],
          if (showSharedTiles) const SharedMoreTiles(),
          if (admin.isNotEmpty) ...[
            const SectionHeader(title: 'Admin'),
            ...admin,
          ],
          MoreAppSection(showUtilities: showUtilities),
        ],
      ),
    );
  }
}
