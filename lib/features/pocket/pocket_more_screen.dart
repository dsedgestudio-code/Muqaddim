import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../providers/pocket_ic_provider.dart';
import '../../widgets/more_tile.dart';
import '../shared/more_scaffold.dart';
import '../shared/role_shell.dart';
import 'pocket_dashboard.dart';

/// The Pocket In-Charge's fifth tab: everything that does not earn a tab.
class PocketMoreScreen extends ConsumerWidget {
  const PocketMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // `MoreScaffold` reads the profile for the shell; this screen needs it too,
    // for the pocket id the Add-a-member link carries.
    final profile = watchProfile(ref);
    final waiting = (ref.watch(myPocketExpensesProvider).valueOrNull ?? const [])
        .where((e) => !e.submittedToFinance)
        .length;

    return MoreScaffold(
      currentIndex: 4,
      onTabSelected: (i) => pocketTab(context, i),
      sections: [
        MoreSection('Pocket', [
          MoreTile(
            icon: Icons.receipt_long,
            label: 'Expenses',
            subtitle: waiting == 0
                ? 'Log what the pocket spends.'
                : '$waiting awaiting the Bazm In-Charge.',
            onTap: () => context.push('${Routes.pocket}/expenses'),
          ),
          MoreTile(
            icon: Icons.forum_outlined,
            label: 'Wall',
            subtitle: 'Post news and reminders for your members.',
            onTap: () => context.push('${Routes.pocket}/wall'),
          ),
          MoreTile(
            icon: Icons.person_add_alt,
            label: 'Add a member',
            subtitle: 'Pockets have no join requests — add people directly.',
            // ⚠️ `push`, NOT `go`. This was the last drill-down in the app
            // still replacing the stack — item 14's bug class — so adding a
            // member left you with no way back to More except the bottom nav.
            // The existing drill-down guard test missed it because its pattern
            // does not match a target carrying a query string.
            onTap: () => context.push(
                '${Routes.pocket}/members/add?pocket=${profile?.pocketId ?? ''}'),
          ),
          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budget',
            subtitle: 'Your ceiling this month, and how to raise it.',
            onTap: () => context.push('${Routes.pocket}/budget'),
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
    );
  }
}
