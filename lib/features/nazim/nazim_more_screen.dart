import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../providers/budget_provider.dart';
import '../../widgets/more_tile.dart';
import '../shared/more_scaffold.dart';
import 'nazim_circles_screen.dart';

/// The Nazim's fifth tab.
///
/// ⚠️ THE SETUP TOOLS MOVED TO `admin`. They used to sit between Rudad and the
/// heatmap — Rudad calibration in particular, which is a one-time alignment of
/// the form scan and is not something anybody does twice. Mixing a one-time
/// tool into the daily list trains the thumb to land beside it.
class NazimMoreScreen extends ConsumerWidget {
  const NazimMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingBudgets =
        (ref.watch(pendingBudgetExtensionsProvider).valueOrNull ?? const [])
            .length;

    return MoreScaffold(
      currentIndex: 4,
      onTabSelected: (i) => nazimTab(context, i),
      sections: [
        MoreSection('Oversight', [
          // BUILD_18 item 29.
          MoreTile(
            icon: Icons.forum_outlined,
            label: 'Circle walls',
            subtitle: 'The latest post from every circle, and who replied.',
            onTap: () => context.push('${Routes.nazim}/circle-walls'),
          ),
          MoreTile(
            icon: Icons.article_outlined,
            label: 'Rudad',
            subtitle: 'Every report, bundled by month.',
            onTap: () => context.push('${Routes.nazim}/rudad'),
          ),
          // 106. The statement used to exist only in whatever chat Finance
          // forwarded it to. Now closing a month files it, and this is the way
          // in — without it the feature would be built at both ends with
          // nothing connecting them.
          MoreTile(
            icon: Icons.receipt_long_outlined,
            label: 'Monthly statements',
            subtitle: 'What Finance filed when they closed each month.',
            onTap: () => context.push('${Routes.nazim}/finance/statements'),
          ),
          MoreTile(
            icon: Icons.grid_on,
            label: 'Activity heatmap',
            subtitle: 'Programmes across the year.',
            onTap: () => context.push('${Routes.nazim}/heatmap'),
          ),
          MoreTile(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Finance',
            subtitle: 'Read the books, fix what Finance missed.',
            onTap: () => context.push('${Routes.nazim}/finance'),
          ),
          MoreTile(
            icon: Icons.menu_book_outlined,
            label: 'Library',
            subtitle: 'The catalogue and every loan.',
            onTap: () => context.push('${Routes.nazim}/library'),
          ),
          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budgets',
            subtitle: pendingBudgets == 0
                ? 'Ceilings per circle, pocket and Bazm.'
                : '$pendingBudgets extension request'
                    '${pendingBudgets == 1 ? '' : 's'} waiting.',
            alert: pendingBudgets > 0,
            onTap: () => context.push('${Routes.nazim}/budgets'),
          ),
        ]),
        MoreSection('Daily', [
          MoreTile(
            icon: Icons.checklist_rounded,
            label: 'Tasks',
            subtitle: 'What you owe, and what you asked of others.',
            onTap: () => context.push(Routes.tasks),
          ),
          MoreTile(
            icon: Icons.search,
            label: 'Search',
            subtitle: 'Members, programmes and whatever else your role covers.',
            onTap: () => context.push(Routes.search),
          ),
        ]),
      ],
      admin: [
        // Read-only and permanent, but nobody opens it in the course of a day —
        // it is what you reach for when something has already gone wrong.
        MoreTile(
          icon: Icons.receipt_long_outlined,
          label: 'Audit log',
          subtitle: 'Role changes, expense submissions, sign-ins.',
          onTap: () => context.push('${Routes.nazim}/audit'),
        ),
        MoreTile(
          icon: Icons.center_focus_strong_rounded,
          label: 'Rudad calibration',
          subtitle: 'Line the boxes up with the form scan. Done once.',
          onTap: () => context.push('${Routes.nazim}/rudad-calibration'),
        ),
      ],
    );
  }
}
