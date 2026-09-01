import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/money.dart';
import '../../providers/expense_admin_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';

/// The other end of "Flag for the Nazim" — BUILD_18 item 36.
///
/// ⚠️ THE FLAG WAS WRITE-ONLY. Finance could raise it from the expense form and
/// from the expense card, the expense detail screen rendered it, and no screen
/// the Nazim has ever selected on it. The owner's question — "how does the
/// Nazim flag for the Nazim?" — has the answer that they never did and never
/// could: Finance raises it, and until this screen there was nobody on the
/// other end.
///
/// A flag is a request for a decision, so the row leads straight into the
/// expense the Nazim may edit (`exp_update_scoped` already allows it) rather
/// than into a read-only copy of what they are being asked about.
class FlaggedExpensesScreen extends ConsumerWidget {
  const FlaggedExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(flaggedExpensesProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Flagged for you',
        subtitle: 'What Finance wants a decision on',
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(flaggedExpensesProvider);
          await ref.read(flaggedExpensesProvider.future);
        },
        child: async.when(
          loading: () => const ShimmerList(itemHeight: 88),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(e, () => ref.invalidate(flaggedExpensesProvider)),
          ]),
          data: (rows) => rows.isEmpty
              ? const EmptyState(
                  illustration: EmptyStateArt.reports,
                  title: 'Nothing flagged',
                  subtitle: 'When Finance marks an expense for your attention, '
                      'it appears here.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: spaceXL),
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final e = rows[i];
                    return AppCard(
                      title: e.description,
                      // The note is the whole reason the flag was raised, so it
                      // goes on the row rather than one tap in. A flag with no
                      // note is stated as such — silence there is a fact about
                      // how the flag was raised, not an empty field.
                      subtitle: e.flaggedNote?.isNotEmpty == true
                          ? e.flaggedNote!
                          : 'No note was left explaining the flag.',
                      trailingText: pkr(e.amount),
                      isAlert: true,
                      accentStripeColor: colorRed,
                      leading: const Icon(Icons.flag_rounded, color: colorRed),
                      // The NAZIM's copy of the route. `/finance/...` is a
                      // department root the guard bounces them out of.
                      onTap: () => context
                          .push('${Routes.nazim}/finance/expenses/${e.id}'),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
