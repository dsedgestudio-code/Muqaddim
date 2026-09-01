import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/router.dart';
import '../app/theme.dart';
import '../models/budget.dart';
import '../providers/budget_provider.dart';
import 'budget_bar.dart';
import 'section_header.dart';

/// This month's ceiling for one circle or pocket, ready to drop into a detail
/// screen.
///
/// The Finance spec puts budget-setting "in Circles/Bazm management screens",
/// which is where the Nazim already is when they are thinking about a circle.
/// Making them navigate to a separate budgets screen to answer "what is this
/// circle allowed to spend" is the kind of trip that stops getting made.
///
/// Read-only here. Setting and changing happen on the budgets screen, which
/// this links to — one write path is easier to reason about than two, and the
/// RPC is the only thing that can actually authorise it either way.
class BudgetSection extends ConsumerWidget {
  final BudgetScope scope;

  /// Null only for [BudgetScope.bazm].
  final String? scopeId;

  /// Named in the "no budget set" line, so it says which thing has none.
  final String scopeName;

  const BudgetSection({
    required this.scope,
    required this.scopeId,
    required this.scopeName,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final all = ref.watch(budgetsForMonthProvider(now.year, now.month));

    // Absent while loading rather than a spinner: this is one block on a long
    // screen, and a shimmer here just makes the page twitch as it settles.
    final budget = all.valueOrNull
        ?.where((b) => b.scope == scope && b.scopeId == scopeId)
        .firstOrNull;

    if (all.isLoading) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Budget this month'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
          child: budget == null
              ? BudgetUnset(
                  scopeName: scopeName,
                  onSet: () => context.push('${Routes.nazim}/budgets'),
                )
              : BudgetBar(
                  status: budget,
                  showScopeName: false,
                  onTap: () => context.push('${Routes.nazim}/budgets'),
                ),
        ),
      ],
    );
  }
}
