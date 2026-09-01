import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../providers/promotions_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/more_tile.dart';
import '../shared/more_scaffold.dart';
import 'bazm_dashboard.dart';

/// The Bazm In-Charge's fifth tab: the actions that do not earn a tab of their
/// own, plus the promotions this person has proposed.
///
/// Those promotions are READ-ONLY here on purpose. The Bazm In-Charge starts
/// the move and the receiving Circle In-Charge finishes it — there is no
/// button on this screen that could complete one, because there is no
/// authority behind it (CLAUDE.md rule 17). `99a_build08_gaps.sql` §3 revokes
/// UPDATE on the table outright, so the database agrees.
class BazmMoreScreen extends ConsumerWidget {
  const BazmMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proposed =
        ref.watch(promotionRequestsProvider).valueOrNull ?? const [];

    return MoreScaffold(
      currentIndex: 4,
      onTabSelected: (i) => bazmTab(context, i),
      sections: [
        MoreSection('Manage', [
          MoreTile(
            icon: Icons.person_add_alt,
            label: 'Add a pocket member',
            subtitle: 'Pockets have no join requests — add people directly.',
            onTap: () => context.push('${Routes.bazm}/members/add'),
          ),
          MoreTile(
            icon: Icons.receipt_long,
            label: 'Review expenses',
            subtitle: 'Send reviewed pocket expenses on to Finance.',
            onTap: () => context.push('${Routes.bazm}/expenses'),
          ),
          // ⚠️ MOVED UP, out of the middle of the promotions list. It used to
          // render AFTER the read-only promotions, so an action sat below a
          // list of things that are explicitly not actions.
          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budget',
            subtitle: 'Your ceiling this month, and how to raise it.',
            onTap: () => context.push('${Routes.bazm}/budget'),
          ),
        ]),
        MoreSection('Promotions awaiting a circle  ·  ${proposed.length}', [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Text(
              'Proposed from a pocket member’s card. The receiving Circle '
              'In-Charge accepts or declines — you cannot decide these.',
              style: AppTextStyles.labelSmall,
            ),
          ),
          const SizedBox(height: spaceSmall),
          if (proposed.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: spaceScreen),
              child: Text('Nothing waiting.', style: AppTextStyles.bodyMedium),
            )
          else
            for (final r in proposed)
              AppCard(
                title: r.memberName,
                subtitle: '${r.fromPocketName}  →  ${r.toCircleName}',
                trailing: const Icon(Icons.hourglass_empty,
                    size: 18, color: colorTextSecondary),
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
