import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../providers/budget_provider.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'nazim_circles_screen.dart';

/// The Nazim's fifth tab.
///
/// Also where one-time setup tools live, because there is nowhere better and
/// hiding them behind a secret gesture means nobody finds them when they are
/// actually needed.
class NazimMoreScreen extends ConsumerWidget {
  const NazimMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final pendingBudgets =
        (ref.watch(pendingBudgetExtensionsProvider).valueOrNull ?? const []).length;

    return RoleShell(
      profile: profile,
      currentIndex: 4,
      onTabSelected: (i) => nazimTab(context, i),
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
          const SectionHeader(title: 'Oversight'),
          MoreTile(
            icon: Icons.article_outlined,
            label: 'Rudad',
            subtitle: 'Every report, bundled by month.',
            onTap: () => context.go('${Routes.nazim}/rudad'),
          ),
          MoreTile(
            icon: Icons.center_focus_strong_rounded,
            label: 'Rudad calibration',
            subtitle: 'Line the boxes up with the form scan.',
            onTap: () => context.go('${Routes.nazim}/rudad-calibration'),
          ),
          MoreTile(
            icon: Icons.grid_on,
            label: 'Activity heatmap',
            subtitle: 'Programmes across the year.',
            onTap: () => context.go('${Routes.nazim}/heatmap'),
          ),
          MoreTile(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Finance',
            subtitle: 'Read the books, fix what Finance missed.',
            onTap: () => context.go('${Routes.nazim}/finance'),
          ),
          MoreTile(
            icon: Icons.menu_book_outlined,
            label: 'Library',
            subtitle: 'The catalogue and every loan.',
            onTap: () => context.go('${Routes.nazim}/library'),
          ),
          MoreTile(
            icon: Icons.receipt_long_outlined,
            label: 'Audit log',
            subtitle: 'Role changes, expense submissions, sign-ins.',
            onTap: () => context.go('${Routes.nazim}/audit'),
          ),

          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budgets',
            subtitle: pendingBudgets == 0
                ? 'Ceilings per circle, pocket and Bazm.'
                : '$pendingBudgets extension request'
                    '${pendingBudgets == 1 ? '' : 's'} waiting.',
            alert: pendingBudgets > 0,
            onTap: () => context.go('${Routes.nazim}/budgets'),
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

