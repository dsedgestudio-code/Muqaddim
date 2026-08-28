import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/app_feedback.dart';
import '../../providers/promotions_provider.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'circle_dashboard.dart';
import 'circle_expense_form.dart';

/// The Circle In-Charge's fifth tab.
///
/// ⚠️ THIS SCREEN DID NOT EXIST. `/circle/more` was a `RolePlaceholderScreen`,
/// which meant `circle_expense_form.dart` — a finished form with a working
/// provider behind it — had no way in from anywhere in the app. BUILD_07 lists
/// logging circle expenses as a core Circle In-Charge capability, so it is the
/// first thing here.
class CircleMoreScreen extends ConsumerWidget {
  const CircleMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final promotions =
        ref.watch(promotionRequestsProvider).valueOrNull ?? const [];

    return RoleShell(
      profile: profile,
      currentIndex: 4,
      onTabSelected: (i) => circleTab(context, i),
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
          const SectionHeader(title: 'Circle'),
          MoreTile(
            icon: Icons.receipt_long,
            label: 'Log an expense',
            subtitle: 'Circle expenses go straight to Finance.',
            onTap: () async {
              final saved = await CircleExpenseForm.show(context);
              if (saved && context.mounted) {
                AppFeedback.showSuccess(context, message: 'Expense logged.');
              }
            },
          ),
          MoreTile(
            icon: Icons.forum_outlined,
            label: 'Wall',
            subtitle: 'Post news and reminders for your circle.',
            onTap: () => context.go('${Routes.circle}/wall'),
          ),
          MoreTile(
            icon: Icons.upgrade,
            label: 'Promotions from pockets',
            subtitle: promotions.isEmpty
                ? 'Nothing waiting.'
                : '${promotions.length} member${promotions.length == 1 ? '' : 's'} '
                    'proposed by the Bazm In-Charge.',
            alert: promotions.isNotEmpty,
            onTap: () => context.go('${Routes.circle}/promotions'),
          ),
          MoreTile(
            icon: Icons.how_to_reg_outlined,
            label: 'Join requests',
            subtitle: 'Approve people into your circle.',
            onTap: () => context.go('${Routes.circle}/requests'),
          ),

          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budget',
            subtitle: 'Your ceiling this month, and how to raise it.',
            onTap: () => context.go('${Routes.circle}/budget'),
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
