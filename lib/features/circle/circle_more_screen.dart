import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/app_feedback.dart';
import '../../providers/promotions_provider.dart';
import '../../widgets/more_tile.dart';
import '../shared/more_scaffold.dart';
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
    final promotions =
        ref.watch(promotionRequestsProvider).valueOrNull ?? const [];

    return MoreScaffold(
      sections: [
        MoreSection('Circle', [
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
            onTap: () => context.push('${Routes.circle}/wall'),
          ),
          MoreTile(
            icon: Icons.upgrade,
            label: 'Promotions from pockets',
            subtitle: promotions.isEmpty
                ? 'Nothing waiting.'
                : '${promotions.length} member${promotions.length == 1 ? '' : 's'} '
                    'proposed by the Bazm In-Charge.',
            alert: promotions.isNotEmpty,
            onTap: () => context.push('${Routes.circle}/promotions'),
          ),
          MoreTile(
            icon: Icons.how_to_reg_outlined,
            label: 'Join requests',
            subtitle: 'Approve people into your circle.',
            onTap: () => context.push('${Routes.circle}/requests'),
          ),
          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budget',
            subtitle: 'Your ceiling this month, and how to raise it.',
            onTap: () => context.push('${Routes.circle}/budget'),
          ),
          // ⚠️ THE END THAT WAS MISSING. `circle_prayer_support()` has existed
          // since 99z and no screen ever rendered it, so an In-Charge has
          // never once seen who in his circle has gone quiet. Prayers now
          // carry ranking too, which is why the list opens into a full month
          // rather than stopping at the thirty-day count.
          MoreTile(
            icon: Icons.mosque_outlined,
            label: 'Namaz',
            subtitle: 'Who has gone quiet, and any member\'s full month.',
            onTap: () => context.push('${Routes.circle}/prayers'),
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
