import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/app_feedback.dart';
import '../../core/money.dart';
import '../../models/budget.dart';
import '../../providers/auth_provider.dart';
import '../../providers/budget_provider.dart';
import '../../widgets/budget_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';

/// An In-Charge's own budget, and the way to ask for more.
///
/// Step 1 of the Finance spec's extension flow lives here: "Circle/Pocket IC
/// goes over budget → notification sent to Nazim". The notification is sent by
/// `request_budget_extension()`, not by this screen — a notification the client
/// is responsible for sending is a notification that goes missing when the
/// client crashes between the two writes.
///
/// Shared by the Circle, Pocket and Bazm In-Charges: which budget they see is
/// decided by RLS and by `myBudgetProvider`, not by which screen they opened.
class MyBudgetScreen extends ConsumerStatefulWidget {
  const MyBudgetScreen({super.key});

  @override
  ConsumerState<MyBudgetScreen> createState() => _MyBudgetScreenState();
}

class _MyBudgetScreenState extends ConsumerState<MyBudgetScreen> {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return const Scaffold(body: ShimmerList());

    final async = ref.watch(myBudgetProvider(_year, _month));
    final mine = (ref.watch(budgetExtensionsProvider).valueOrNull ?? const [])
        .where((r) => r.requestedBy == profile.id)
        .toList();

    return Scaffold(
      appBar: const AppHeader(title: 'Budget'),
      body: Column(
        children: [
          MonthChips(
            selected: _month,
            onSelected: (m) => setState(() => _month = m),
          ),
          Expanded(
            child: async.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                  e, () => ref.invalidate(myBudgetProvider(_year, _month))),
              data: (budget) => ListView(
                padding: const EdgeInsets.only(bottom: spaceXL),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(spaceScreen),
                    child: budget == null
                        ? BudgetUnset(
                            scopeName: '${MonthChips.nameOf(_month)} $_year')
                        : BudgetBar(status: budget, showScopeName: false),
                  ),

                  if (budget != null) ...[
                    if (budget.isOver || budget.isTight)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: spaceScreen),
                        child: _Nudge(
                          over: budget.isOver,
                          onAsk: () => _request(budget),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(spaceScreen),
                      child: PrimaryButton(
                        label: 'Ask for a higher ceiling',
                        onPressed: () => _request(budget),
                      ),
                    ),
                  ],

                  if (mine.isNotEmpty) ...[
                    const SectionHeader(title: 'Your requests'),
                    for (final r in mine)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            spaceScreen, 0, spaceScreen, spaceMedium),
                        child: _RequestCard(request: r),
                      ),
                  ],

                  if (budget == null && mine.isEmpty)
                    const SizedBox(
                      height: 260,
                      child: EmptyState(
                        illustration: EmptyStateArt.donations,
                        title: 'No ceiling this month',
                        subtitle: 'The Nazim sets budgets per circle and pocket. '
                            'Without one, nothing here limits what you log.',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _request(BudgetStatus budget) async {
    final result = await showModalBottomSheet<({double amount, String reason})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _RequestSheet(budget: budget),
    );
    if (result == null || !mounted) return;

    try {
      await ref.read(budgetActionsProvider.notifier).requestExtension(
            scope: budget.scope,
            scopeId: budget.scopeId,
            year: _year,
            month: _month,
            amount: result.amount,
            reason: result.reason,
          );
      if (!mounted) return;
      AppFeedback.showSuccess(context,
          message: 'Sent to the Nazim. You will be notified either way.');
    } catch (e) {
      if (!mounted) return;
      // The one-pending-per-scope index is the usual reason, and saying so is
      // more use than "something went wrong".
      AppFeedback.showError(context,
          message: e.toString().contains('duplicate')
              ? 'You already have a request waiting for this month.'
              : 'Could not send that request.');
    }
  }
}

/// The amber/red prompt above the button when the ceiling is close or passed.
class _Nudge extends StatelessWidget {
  final bool over;
  final VoidCallback onAsk;

  const _Nudge({required this.over, required this.onAsk});

  @override
  Widget build(BuildContext context) {
    final colour = over ? colorRed : colorWarning;
    return Container(
      padding: const EdgeInsets.all(spaceMedium),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: context.isDark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: colour.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(over ? Icons.error_outline : Icons.warning_amber_rounded,
              color: colour),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Text(
              over
                  ? 'You are over this month\'s ceiling. Nothing is blocked — '
                      'but the Nazim and Finance can both see it.'
                  : 'You are close to this month\'s ceiling.',
              style:
                  AppTextStyles.bodyMedium.copyWith(color: context.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final BudgetExtensionRequest request;

  const _RequestCard({required this.request});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${pkr(request.currentAmount)} → '
                    '${pkr(request.requestedAmount)}',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.textPrimary),
                  ),
                ),
                StatusBadge(
                  status: switch (request.status) {
                    'approved' => BadgeStatus.approved,
                    'rejected' => BadgeStatus.rejected,
                    _ => BadgeStatus.pending,
                  },
                ),
              ],
            ),
            const SizedBox(height: spaceSmall),
            Text('${request.month}/${request.year}  ·  ${request.reason}',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: context.textSecondary)),
            if (request.decisionNote != null &&
                request.decisionNote!.isNotEmpty) ...[
              const SizedBox(height: spaceSmall),
              Text('Nazim: ${request.decisionNote}',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textPrimary)),
            ],
          ],
        ),
      );
}

class _RequestSheet extends StatefulWidget {
  final BudgetStatus budget;

  const _RequestSheet({required this.budget});

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.budget.budget;

    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.of(context).viewInsets.bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Ask for a higher ceiling',
                style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceSmall),
            Text(
              'Your ceiling is ${pkr(current)} and you have spent '
              '${pkr(widget.budget.spent)}. The Nazim decides, and both of you '
              'get a record of it.',
              style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'New ceiling (PKR)',
                prefixIcon: Icon(Icons.trending_up, size: 18),
              ),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null) return 'Enter an amount';
                // Mirrors the RPC's own check, so the refusal arrives before
                // the round trip rather than after it.
                if (n <= current) {
                  return 'Must be more than ${pkr(current)}';
                }
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _reason,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Why?',
                hintText: 'What the extra is for.',
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'A reason is required' : null,
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Send to the Nazim',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                Navigator.of(context).pop((
                  amount: double.parse(_amount.text.trim()),
                  reason: _reason.text.trim(),
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}
