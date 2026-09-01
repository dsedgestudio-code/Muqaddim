import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/book_request_provider.dart';
import '../../providers/library_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/error_state.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/prayer_check_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// The Librarian's stewardship dashboard.
class LibraryDashboard extends ConsumerWidget {
  const LibraryDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final summaryAsync = ref.watch(librarySummaryProvider);
    final overdue = ref.watch(overdueLoansProvider).valueOrNull ?? const [];
    final pending =
        ref.watch(pendingBookRequestsProvider).valueOrNull ?? const [];

    return RoleShell(
      profile: profile,
      currentIndex: 0,
      onTabSelected: (i) => libraryTab(context, i),
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(booksNotifierProvider);
          ref.invalidate(loanActionsProvider);
          await ref.read(librarySummaryProvider.future);
        },
        child: summaryAsync.when(
          loading: () => const ShimmerList(itemCount: 5, itemHeight: 90),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(e, () => ref.invalidate(librarySummaryProvider)),
          ]),
          data: (s) => ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              // 1. Hero Card
              DashboardHeader(
                name: profile.fullName,
                subtitle: 'Library  ·  ${s.available} available  ·  ${s.onLoan} on loan',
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
                    label: 'Book Catalogue',
                    value: s.titles,
                    icon: Icons.menu_book_rounded,
                    statusBadge: '${s.totalCopies} copies',
                    statusColor: colorPrimary,
                    onTap: () => context.push('${Routes.library}/books'),
                  ),
                  CockpitCardData(
                    label: 'Active Loans',
                    value: s.onLoan,
                    icon: Icons.swap_horiz_rounded,
                    statusBadge: 'Circulation',
                    onTap: () => context.push('${Routes.library}/loans'),
                  ),
                  CockpitCardData(
                    label: 'Overdue Books',
                    value: s.overdue,
                    icon: Icons.schedule_rounded,
                    accentColor: s.hasOverdue ? colorRed : null,
                    isAlert: s.hasOverdue,
                    statusBadge: s.hasOverdue ? 'Needs return' : 'All returned',
                    statusColor: s.hasOverdue ? colorRed : colorSuccess,
                    onTap: () => context.push('${Routes.library}/loans'),
                  ),
                  CockpitCardData(
                    label: 'Available Stock',
                    value: s.available,
                    icon: Icons.inventory_2_rounded,
                    statusBadge: 'In Library',
                    // BUILD_18 item 38 — this was the one card on the grid
                    // with no tap target, so the figure the librarian is most
                    // often asked about could be read and never broken down.
                    onTap: () => context.push('${Routes.library}/stock'),
                  ),
                  // BUILD_18 items 13 and 42. People asking for books off the
                  // shelf had nowhere to be seen, because they had no way to
                  // ask in the first place.
                  CockpitCardData(
                    label: 'Requests',
                    value: pending.length,
                    icon: Icons.pan_tool_alt_rounded,
                    isAlert: pending.isNotEmpty,
                    accentColor: pending.isNotEmpty ? colorWarning : null,
                    statusBadge:
                        pending.isEmpty ? 'None waiting' : 'Needs an answer',
                    statusColor:
                        pending.isEmpty ? colorSuccess : colorWarning,
                    onTap: () => context.push('${Routes.library}/requests'),
                  ),
                ],
              ),

              // 3. Overdue Loans
              if (s.hasOverdue) ...[
                SectionHeader(
                  title: 'Overdue Returns  ·  ${overdue.length}',
                  isAlert: true,
                  actionLabel: 'See all',
                  onAction: () => context.push('${Routes.library}/loans'),
                ),
                for (final l in overdue.take(4))
                  AppCard(
                    title: l.bookTitle,
                    subtitle: '${l.borrowerName}  ·  ${l.daysOverdue} day${l.daysOverdue == 1 ? '' : 's'} late',
                    isAlert: true,
                    accentStripeColor: colorRed,
                    leading: const Icon(Icons.schedule_rounded, color: colorRed, size: 20),
                    onTap: () => context.push('${Routes.library}/loans'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

void libraryTab(BuildContext context, int index) {
  switch (index) {
    case 0:
      context.go(Routes.library);
    case 1:
      context.go('${Routes.library}/books');
    case 2:
      context.go('${Routes.library}/loans');
    case 3:
      context.go('${Routes.library}/more');
  }
}
