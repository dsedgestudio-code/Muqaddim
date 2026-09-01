import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/money.dart';
import '../../models/circle.dart';
import '../../providers/bazm_provider.dart';
import '../../providers/circles_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/error_state.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/prayer_check_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// The Bazm In-Charge's dashboard. Complete stewardship over all Pockets.
class BazmDashboard extends ConsumerWidget {
  const BazmDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final summaryAsync = ref.watch(bazmSummaryProvider);
    final grouped = ref.watch(pocketsGroupedByCircleProvider).valueOrNull ?? const {};
    final circles = ref.watch(circlesNotifierProvider).valueOrNull ?? const [];
    final pending = ref.watch(pendingPocketExpensesProvider).valueOrNull ?? const [];

    return RoleShell(
      profile: profile,
      currentIndex: 0,
      onTabSelected: (i) => bazmTab(context, i),
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(bazmSummaryProvider);
          await ref.read(bazmSummaryProvider.future);
        },
        child: summaryAsync.when(
          loading: () => const ShimmerList(itemCount: 5, itemHeight: 90),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(e, () => ref.invalidate(bazmSummaryProvider)),
          ]),
          data: (s) => ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              // 1. Hero Card
              DashboardHeader(
                name: profile.fullName,
                subtitle: 'Bazm In-Charge  ·  ${s.totalPockets} pockets  ·  '
                      '${s.totalMembers} members',
                ),

              // 2. Quick Cockpit Grid (2x2)
              // The same day asks the same of everyone. Holding a responsibility
              // does not change what five prayers are, so this card is identical
              // on every role's dashboard.
              const PrayerCheckCard(),

              const SectionHeader(title: 'Quick Cockpit'),
              CockpitGrid(
                crossAxisCount: 2,
                cards: [
                  CockpitCardData(
                    label: 'All Pockets',
                    value: s.totalPockets,
                    icon: Icons.account_tree_rounded,
                    statusBadge: 'Manage',
                    statusColor: colorPrimary,
                    onTap: () => context.push('${Routes.bazm}/pockets'),
                  ),
                  CockpitCardData(
                    label: 'Pocket Members',
                    value: s.totalMembers,
                    icon: Icons.people_alt_rounded,
                    statusBadge: 'All zones',
                  ),
                  // ⚠️ ONE CARD, NOT TWO. BUILD_18 item 41.
                  //
                  // "Expense Review" (the count) and "Pending Amount" (the
                  // total) were two cockpit cards side by side, both tapping
                  // through to the SAME `/bazm/expenses` screen — and the
                  // section below is a third route to it. Three surfaces for
                  // one function, on the dashboard of the role whose whole job
                  // is that function.
                  //
                  // The count is the thing to act on and the total is what it
                  // is worth, so the total belongs in this card's subtitle
                  // rather than on a card of its own.
                  CockpitCardData(
                    label: 'Expense Review',
                    value: s.pendingExpenseCount,
                    subtitle: s.hasPendingReview
                        ? '${pkr(s.pendingExpenseTotal)} awaiting'
                        : 'Nothing waiting',
                    icon: Icons.receipt_long_rounded,
                    accentColor: s.hasPendingReview ? colorRed : null,
                    isAlert: s.hasPendingReview,
                    statusBadge: s.hasPendingReview ? 'Needs approval' : 'Cleared',
                    statusColor: s.hasPendingReview ? colorRed : colorSuccess,
                    onTap: () => context.push('${Routes.bazm}/expenses'),
                  ),
                ],
              ),

              // 3. Expenses Awaiting Approval
              if (pending.isNotEmpty) ...[
                SectionHeader(
                  title: 'Pending Expense Approvals  ·  ${pending.length}',
                  isAlert: true,
                  actionLabel: 'Review',
                  onAction: () => context.push('${Routes.bazm}/expenses'),
                ),
                for (final e in pending.take(3))
                  AppCard(
                    title: e.description,
                    subtitle: 'Logged by ${e.loggedByName}  ·  ${e.expenseDate.day}/${e.expenseDate.month}/${e.expenseDate.year}',
                    trailingText: pkr(e.amount),
                    isAlert: true,
                    accentStripeColor: colorRed,
                    onTap: () => context.push('${Routes.bazm}/expenses'),
                  ),
              ],

              // 4. Pockets Grouped Geographically
              const SectionHeader(title: 'Pockets by Circle'),
              for (final entry in grouped.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(spaceScreen, spaceMedium, spaceScreen, spaceMicro),
                  child: Text(
                    _circleName(circles, entry.key),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: context.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final p in entry.value)
                  AppCard(
                    title: p.name,
                    subtitle: '${p.memberCount} member${p.memberCount == 1 ? '' : 's'}',
                    trailing: const Icon(Icons.chevron_right_rounded, color: colorTextSecondary),
                    accentStripeColor: colorPrimary,
                    onTap: () => context.push('${Routes.bazm}/pockets/${p.id}'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _circleName(List<Circle> circles, String id) {
    for (final c in circles) {
      if (c.id == id) return c.name;
    }
    return 'Circle';
  }
}

void bazmTab(BuildContext context, int index) {
  switch (index) {
    case 0:
      context.go(Routes.bazm);
    case 1:
      context.go('${Routes.bazm}/pockets');
    case 2:
      context.go('${Routes.bazm}/expenses');
    case 3:
      context.go('${Routes.bazm}/rudad');
    case 4:
      context.go('${Routes.bazm}/more');
  }
}
