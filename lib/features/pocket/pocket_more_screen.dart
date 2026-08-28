import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../providers/pocket_ic_provider.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'pocket_dashboard.dart';

/// The Pocket In-Charge's fifth tab: everything that does not earn a tab.
class PocketMoreScreen extends ConsumerWidget {
  const PocketMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final waiting = (ref.watch(myPocketExpensesProvider).valueOrNull ?? const [])
        .where((e) => !e.submittedToFinance)
        .length;

    return RoleShell(
      profile: profile,
      currentIndex: 4,
      onTabSelected: (i) => pocketTab(context, i),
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
          const SectionHeader(title: 'Pocket'),
          MoreTile(
            icon: Icons.receipt_long,
            label: 'Expenses',
            subtitle: waiting == 0
                ? 'Log what the pocket spends.'
                : '$waiting awaiting the Bazm In-Charge.',
            onTap: () => context.go('${Routes.pocket}/expenses'),
          ),
          MoreTile(
            icon: Icons.forum_outlined,
            label: 'Wall',
            subtitle: 'Post news and reminders for your members.',
            onTap: () => context.go('${Routes.pocket}/wall'),
          ),
          MoreTile(
            icon: Icons.person_add_alt,
            label: 'Add a member',
            subtitle: 'Pockets have no join requests — add people directly.',
            onTap: () => context.go(
                '${Routes.pocket}/members/add?pocket=${profile.pocketId ?? ''}'),
          ),

          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budget',
            subtitle: 'Your ceiling this month, and how to raise it.',
            onTap: () => context.go('${Routes.pocket}/budget'),
          ),

          MoreTile(
            icon: Icons.checklist_rounded,
            label: 'Tasks',
            subtitle: 'What you owe, and what you asked of others.',
            onTap: () => context.go(Routes.tasks),
          ),
          MoreTile(
            icon: Icons.search,
            label: 'Search',
            subtitle: 'Members, programmes and whatever else your role covers.',
            onTap: () => context.go(Routes.search),
          ),

          const MoreAppSection(),
        ],
      ),
    );
  }
}

