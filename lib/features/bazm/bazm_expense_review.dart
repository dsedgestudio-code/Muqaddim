import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/expense.dart';
import '../../providers/bazm_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'bazm_dashboard.dart';

/// Pocket expenses awaiting review.
///
/// This screen is the ONLY gate between a pocket and Finance. An expense is
/// invisible to Finance until `submitted_to_finance` is true (CLAUDE.md rule
/// 19), and the Bazm In-Charge is the only role that can set it —
/// `exp_update_scoped` permits it for pocket/bazm sources and nobody else.
/// Finance cannot flip it for itself.
///
/// Approving is one-way: once submitted, the Pocket In-Charge can no longer
/// edit their own row, so the confirmation says so.
class BazmExpenseReview extends ConsumerWidget {
  const BazmExpenseReview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final pendingAsync = ref.watch(pendingPocketExpensesProvider);
    final pockets = ref.watch(pocketsNotifierProvider).valueOrNull ?? const [];

    String pocketName(String? id) {
      if (id == null) return 'Unknown pocket';
      for (final p in pockets) {
        if (p.id == id) return p.name;
      }
      return 'Unknown pocket';
    }

    return RoleShell(
      profile: profile,
      currentIndex: 2,
      onTabSelected: (i) => bazmTab(context, i),
      appBar: const AppHeader(title: 'Expense Review'),
      body: pendingAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(pendingPocketExpensesProvider)),
        data: (pending) {
          if (pending.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.donations,
              title: 'Nothing to review',
              subtitle:
                  'Pocket expenses appear here when an In-Charge logs one. '
                  'Finance sees them only after you send them on.',
            );
          }

          final total = pending.fold<double>(0, (t, e) => t + e.amount);

          return ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              SectionHeader(
                title: '${pending.length} awaiting  ·  ${total.toStringAsFixed(0)}',
                isAlert: true,
              ),
              for (final e in pending)
                _ReviewCard(expense: e, pocketName: pocketName(e.pocketId)),
            ],
          );
        },
      ),
    );
  }
}

class _ReviewCard extends ConsumerStatefulWidget {
  final Expense expense;
  final String pocketName;

  const _ReviewCard({required this.expense, required this.pocketName});

  @override
  ConsumerState<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends ConsumerState<_ReviewCard> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.expense;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    e.description,
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: theme.colorScheme.onSurface),
                  ),
                ),
                const SizedBox(width: spaceSmall),
                Text(
                  e.amount.toStringAsFixed(2),
                  style: AppTextStyles.headlineMedium
                      .copyWith(color: colorOutflow),
                ),
              ],
            ),
            const SizedBox(height: spaceMicro),
            Text(
              [
                widget.pocketName,
                if (e.category != null) e.category!,
                '${e.expenseDate.day}/${e.expenseDate.month}/${e.expenseDate.year}',
                'by ${e.loggedByName}',
              ].join('  ·  '),
              style: AppTextStyles.bodyMedium,
            ),
            if (e.notes != null && e.notes!.isNotEmpty) ...[
              const SizedBox(height: spaceSmall),
              Text(e.notes!, style: AppTextStyles.bodyMedium),
            ],
            const SizedBox(height: spaceMedium),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _approve,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: colorWhite),
                      )
                    : const Icon(Icons.send_outlined, size: 18),
                label: const Text('Review and send to Finance'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approve() async {
    final e = widget.expense;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send to Finance?'),
        content: Text(
          '${e.amount.toStringAsFixed(2)} for "${e.description}".\n\n'
          'Finance will see it immediately, and the Pocket In-Charge will no '
          'longer be able to edit it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(bazmNotifierProvider.notifier).approveExpense(e.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sent to Finance: ${e.description}')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not send that expense.'),
        backgroundColor: colorRed,
      ));
    }
  }
}
