import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'member_dashboard.dart';

/// The member's fourth tab.
///
/// Everything here works with the radio off (CLAUDE.md rule 14) — prayer times,
/// Qibla and the Islamic date are computed on-device. That is the point of the
/// member experience: the personal half of the app never depends on a server.
class MemberMoreScreen extends ConsumerWidget {
  const MemberMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    return RoleShell(
      profile: profile,
      currentIndex: 3,
      onTabSelected: (i) => memberTab(context, i),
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
          const SectionHeader(title: 'You'),
          MoreTile(
            icon: Icons.person_outline,
            label: 'My profile',
            subtitle: 'Name, phone, streak and attendance.',
            onTap: () => context.go(Routes.profile),
          ),
          MoreTile(
            icon: Icons.emoji_events_outlined,
            label: 'Badges',
            subtitle: 'What you have earned and what is next.',
            onTap: () => context.go('${Routes.member}/badges'),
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

