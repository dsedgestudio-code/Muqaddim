import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../providers/library_provider.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'library_dashboard.dart';

/// The librarian's fourth tab.
///
/// Short by design. BUILD_12: the librarian sees no join requests, no
/// programs, no reports and no circle or pocket structure — so there is
/// nothing here but the offline utilities and the way out.
class LibraryMoreScreen extends ConsumerWidget {
  const LibraryMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final overdue = ref.watch(overdueLoansProvider).valueOrNull ?? const [];

    return RoleShell(
      profile: profile,
      currentIndex: 3,
      onTabSelected: (i) => libraryTab(context, i),
      appBar: const AppHeader(title: 'More'),
      body: ListView(
        // ⚠️ MUST clear the floating nav capsule. RoleShell sets
        // ⚠️ MUST clear the floating nav capsule. RoleShell sets
        // extendBody: true, so the capsule hovers OVER the last 76pt of this
        // list — and Sign out is the final row. Padding only spaceXL left it
        // permanently underneath the bar, for every role, which is why nobody
        // could find it. The dashboards all got this right; the More screens
        // did not.
        padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
        children: [
          const SectionHeader(title: 'Library'),
          MoreTile(
            icon: Icons.schedule,
            label: 'Overdue loans',
            subtitle: overdue.isEmpty
                ? 'Nothing is late.'
                : '${overdue.length} book${overdue.length == 1 ? '' : 's'} '
                    'past their due date.',
            alert: overdue.isNotEmpty,
            onTap: () => context.go('${Routes.library}/loans'),
          ),

          const SectionHeader(title: 'Daily'),
          MoreTile(
            icon: Icons.mosque_outlined,
            label: 'Prayer times & Qibla',
            subtitle: 'Works offline — no signal needed.',
            onTap: () => context.go(Routes.utilities),
          ),

          MoreTile(
            icon: Icons.search,
            label: 'Search',
            subtitle: 'Members, programmes and whatever else your role covers.',
            onTap: () => context.go(Routes.search),
          ),

          const MoreAppSection(showUtilities: false),
        ],
      ),
    );
  }
}

