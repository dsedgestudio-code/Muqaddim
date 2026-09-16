import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/app_feedback.dart';
import '../../core/csv_export.dart';
import '../../core/money.dart';
import '../../models/budget.dart';
import '../../providers/budget_provider.dart';
import '../../providers/circles_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/budget_bar.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// Budgets per circle, pocket and Bazm — the Nazim's side.
///
/// Implements the Finance spec's "Budget per Circle/Pocket": the Nazim sets a
/// ceiling here, and decides the extension requests that come back when an
/// In-Charge needs more.
///
/// Scoped to ONE MONTH at a time. A budget is a monthly thing, and showing a
/// year at once turns a decision into a spreadsheet.
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(budgetsForMonthProvider(_year, _month));
    final pending =
        ref.watch(pendingBudgetExtensionsProvider).valueOrNull ?? const [];
    final rows = async.valueOrNull ?? const <BudgetStatus>[];

    return Scaffold(
      appBar: AppHeader(
        title: 'Budgets',
        actions: [
          CsvExportButton(
            isLoading: _exporting,
            hasData: rows.isNotEmpty,
            onExport: () => _export(rows),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _setBudget,
        icon: const Icon(Icons.add),
        label: const Text('Set budget'),
      ),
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
                  e, () => ref.invalidate(budgetsForMonthProvider(_year, _month))),
              data: (budgets) => ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  if (pending.isNotEmpty) ...[
                    SectionHeader(
                      title: 'Extension requests  ·  ${pending.length}',
                      isAlert: true,
                    ),
                    for (final r in pending)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            spaceScreen, 0, spaceScreen, spaceMedium),
                        child: _ExtensionCard(
                          request: r,
                          onDecide: (approve) => _decide(r, approve),
                        ),
                      ),
                  ],

                  SectionHeader(
                      title: '${MonthChips.nameOf(_month)} $_year'
                          '  ·  ${budgets.length}'),

                  if (budgets.isEmpty)
                    const SizedBox(
                      height: 280,
                      child: EmptyState(
                        illustration: EmptyStateArt.donations,
                        title: 'No budgets set for this month',
                        subtitle: 'Set a ceiling per circle, per pocket, or for '
                            'the Bazm as a whole. Spending is never blocked — '
                            'going over just raises a flag.',
                      ),
                    )
                  else
                    for (final b in budgets)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            spaceScreen, 0, spaceScreen, spaceMedium),
                        child: BudgetBar(
                          status: b,
                          onTap: () => _setBudget(existing: b),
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

  Future<void> _setBudget({BudgetStatus? existing}) async {
    final circles = ref.read(circlesNotifierProvider).valueOrNull ?? const [];
    final pockets = ref.read(pocketsNotifierProvider).valueOrNull ?? const [];

    final result = await showModalBottomSheet<_BudgetDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _SetBudgetSheet(
        year: _year,
        month: _month,
        existing: existing,
        circles: [for (final c in circles) (id: c.id, name: c.name)],
        pockets: [for (final p in pockets) (id: p.id, name: p.name)],
      ),
    );
    if (result == null || !mounted) return;

    try {
      await ref.read(budgetActionsProvider.notifier).setBudget(
            scope: result.scope,
            scopeId: result.scopeId,
            year: _year,
            month: _month,
            amount: result.amount,
            note: result.note,
          );
      if (!mounted) return;
      AppFeedback.showSuccess(context, message: 'Budget set.');
    } catch (e) {
      if (!mounted) return;
      // ⚠️ Do NOT swallow this. It used to say only "Could not set that
      // budget", which is indistinguishable from the button not working —
      // and that is exactly how it was reported.
      //
      // `set_budget` raises specific, actionable messages ("Only the Nazim may
      // set a budget", a closed month, a missing scope). Throwing all of them
      // away left nobody — user or developer — able to tell a permission
      // problem from a validation one from a dead network.
      AppFeedback.showError(context, message: _budgetError(e));
    }
  }

  /// Turn the RPC's own exception into something the Nazim can act on.
  ///
  /// ⚠️ A `PostgrestException.message` IS the message the function raised.
  /// `set_budget` ends its guards with `RAISE EXCEPTION 'Only the Nazim may
  /// set a budget'` and `'A % budget needs a %_id'`, and Postgres hands those
  /// back verbatim — as an HTTP 400, which in a browser console prints only as
  /// "400 (Bad Request)" with the body collapsed.
  ///
  /// So the message is READ FIRST and shown as-is when it is one of the
  /// function's own. Pattern-matching `toString()` was throwing away the exact
  /// sentence the database had already written for this situation, which is
  /// how "could not set that budget" ended up being the only thing anyone —
  /// user or developer — could see.
  String _budgetError(Object e) {
    if (e is PostgrestException) {
      final m = e.message.trim();
      // P0001 is a hand-written RAISE EXCEPTION: the function is talking to the
      // user on purpose, so quote it rather than paraphrasing it.
      if (e.code == 'P0001' && m.isNotEmpty) return m;
      if (m.isNotEmpty) return '$m${e.hint == null ? '' : ' (${e.hint})'}';
    }

    final t = e.toString();
    if (t.contains('Only the Nazim')) {
      return 'Only the Nazim can set a budget.';
    }
    if (t.contains('closed')) {
      return 'That month is closed. Reopen it before setting a budget.';
    }
    if (t.contains('scope_id') || t.contains('null value')) {
      return 'Choose which circle or pocket this budget is for.';
    }
    if (t.contains('permission denied') || t.contains('42501')) {
      return 'You do not have permission to set budgets.';
    }
    if (t.contains('socket') ||
        t.contains('network') ||
        t.contains('Failed host lookup')) {
      return 'No connection. The budget was not saved.';
    }
    return 'Could not set that budget. Nothing was changed.';
  }

  Future<void> _decide(BudgetExtensionRequest r, bool approve) async {
    final decision = await showDialog<({String? note})>(
      context: context,
      builder: (ctx) => _DecisionDialog(request: r, approve: approve),
    );
    if (decision == null || !mounted) return;

    try {
      await ref
          .read(budgetActionsProvider.notifier)
          .decide(r.id, approve, note: decision.note);
      if (!mounted) return;
      AppFeedback.showSuccess(context,
          message: approve ? 'Extension approved.' : 'Extension declined.');
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context, message: 'Could not record that decision.');
    }
  }

  Future<void> _export(List<BudgetStatus> rows) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('budgets-$_year-$_month'),
        rows: [
          ['Scope', 'Name', 'Month', 'Budget', 'Spent', 'Remaining', 'Used %',
            'Over'],
          for (final b in rows)
            [
              b.scope.label,
              b.scopeName,
              '${b.month}/${b.year}',
              b.budget,
              b.spent,
              b.remaining,
              b.usedPct,
              b.isOver ? 'YES' : '',
            ],
        ],
        shareText: 'Muqaddim budgets — ${MonthChips.nameOf(_month)} $_year',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

/// One pending request, with both decisions on it.
class _ExtensionCard extends StatelessWidget {
  final BudgetExtensionRequest request;
  final ValueChanged<bool> onDecide;

  const _ExtensionCard({required this.request, required this.onDecide});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: colorWarning.withValues(alpha: 0.4)),
          boxShadow: context.shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${request.scopeName}  ·  ${request.month}/${request.year}',
                style: AppTextStyles.headlineMedium
                    .copyWith(color: context.textPrimary)),
            const SizedBox(height: 2),
            Text('Asked by ${request.requestedByName}',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: context.textSecondary)),
            const SizedBox(height: spaceMedium),
            Row(
              children: [
                Text(pkr(request.currentAmount),
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: context.textSecondary)),
                const SizedBox(width: spaceSmall),
                Icon(Icons.arrow_forward, size: 16, color: context.textSecondary),
                const SizedBox(width: spaceSmall),
                Text(pkr(request.requestedAmount),
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.textPrimary)),
                const Spacer(),
                // ⚠️ NOT `colorWarning` — audit A48 / SUGGESTIONS S7.2.
                //
                // `#F59E0B` measures **2.15:1** on white, failing both the
                // 4.5:1 body-text threshold and the 3:1 large-text one. It is
                // a fine fill and a fine icon; as TEXT it is the least legible
                // thing on the row, and this is the figure the Nazim is being
                // asked to approve — the amount by which somebody wants their
                // ceiling raised.
                //
                // The warning is carried by the amber card this sits in and by
                // the `+`, neither of which depends on the text colour.
                Text('+${pkr(request.increase)}',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: context.textPrimary)),
              ],
            ),
            const SizedBox(height: spaceMedium),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(spaceMedium),
              decoration: BoxDecoration(
                color: context.insetSurface,
                borderRadius: BorderRadius.circular(radiusSmall),
              ),
              child: Text(request.reason,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textPrimary)),
            ),
            const SizedBox(height: spaceMedium),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onDecide(false),
                    style: OutlinedButton.styleFrom(foregroundColor: colorRed),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: FilledButton(
                    onPressed: () => onDecide(true),
                    child: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

/// Pops `null` when dismissed, or a record carrying the note.
///
/// A record rather than a bare `String?`: an EMPTY note is a real decision,
/// and returning `null` for both "no note" and "changed my mind" would make
/// dismissing the dialog silently approve the request.
class _DecisionDialog extends StatefulWidget {
  final BudgetExtensionRequest request;
  final bool approve;

  const _DecisionDialog({required this.request, required this.approve});

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    return AlertDialog(
      title: Text(widget.approve ? 'Approve extension?' : 'Decline extension?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.approve
                ? '${r.scopeName}\'s ceiling for ${r.month}/${r.year} becomes '
                    '${pkr(r.requestedAmount)}. This is written to the audit log '
                    'and ${r.requestedByName} is notified.'
                : '${r.requestedByName} is told the request was not approved. '
                    'The ceiling stays at ${pkr(r.currentAmount)}.',
            style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
          ),
          const SizedBox(height: spaceStandard),
          TextField(
            controller: _note,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final text = _note.text.trim();
            Navigator.of(context).pop((note: text.isEmpty ? null : text));
          },
          child: Text(
            widget.approve ? 'Approve' : 'Decline',
            style: TextStyle(color: widget.approve ? context.accent : colorRed),
          ),
        ),
      ],
    );
  }
}

typedef _Named = ({String id, String name});

class _BudgetDraft {
  final BudgetScope scope;
  final String? scopeId;
  final double amount;
  final String? note;

  const _BudgetDraft({
    required this.scope,
    required this.scopeId,
    required this.amount,
    this.note,
  });
}

class _SetBudgetSheet extends StatefulWidget {
  final int year;
  final int month;
  final BudgetStatus? existing;
  final List<_Named> circles;
  final List<_Named> pockets;

  const _SetBudgetSheet({
    required this.year,
    required this.month,
    required this.circles,
    required this.pockets,
    this.existing,
  });

  @override
  State<_SetBudgetSheet> createState() => _SetBudgetSheetState();
}

class _SetBudgetSheetState extends State<_SetBudgetSheet> {
  final _formKey = GlobalKey<FormState>();
  late BudgetScope _scope = widget.existing?.scope ?? BudgetScope.circle;
  late String? _scopeId = widget.existing?.scopeId;
  late final _amount = TextEditingController(
      text: widget.existing == null
          ? ''
          : widget.existing!.budget.toStringAsFixed(0));
  late final _note = TextEditingController(text: widget.existing?.note ?? '');

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  List<_Named> get _options => switch (_scope) {
        BudgetScope.circle => widget.circles,
        BudgetScope.pocket => widget.pockets,
        BudgetScope.bazm => const [],
      };

  @override
  Widget build(BuildContext context) {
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
            Text(
              widget.existing == null ? 'Set a budget' : 'Change this budget',
              style: AppTextStyles.headlineLarge,
            ),
            const SizedBox(height: spaceSmall),
            Text(
              'For ${MonthChips.nameOf(widget.month)} ${widget.year}. A budget '
              'never blocks an expense — going over raises a flag and lets the '
              'In-Charge ask for more.',
              style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),

            // Scope is fixed when editing: changing it would silently create a
            // second budget rather than move this one.
            if (widget.existing == null) ...[
              SegmentedButton<BudgetScope>(
                segments: const [
                  ButtonSegment(
                      value: BudgetScope.circle, label: Text('Circle')),
                  ButtonSegment(
                      value: BudgetScope.pocket, label: Text('Pocket')),
                  ButtonSegment(value: BudgetScope.bazm, label: Text('Bazm')),
                ],
                selected: {_scope},
                onSelectionChanged: (s) => setState(() {
                  _scope = s.first;
                  _scopeId = null;
                }),
              ),
              const SizedBox(height: spaceStandard),
              if (_scope != BudgetScope.bazm)
                DropdownButtonFormField<String>(
                  initialValue: _scopeId,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: _scope == BudgetScope.circle
                          ? 'Circle'
                          : 'Pocket'),
                  items: [
                    for (final o in _options)
                      DropdownMenuItem(value: o.id, child: Text(o.name)),
                  ],
                  onChanged: (v) => setState(() => _scopeId = v),
                  validator: (v) => v == null ? 'Pick one' : null,
                ),
            ] else
              Text('${widget.existing!.scopeName}  ·  ${_scope.label}',
                  style: AppTextStyles.headlineMedium),

            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Monthly ceiling (PKR)',
                prefixIcon: Icon(Icons.savings_outlined, size: 18),
              ),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null || n < 0) return 'Enter an amount, 0 or more';
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _note,
              maxLength: 300,
              decoration:
                  const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Save budget',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                if (_scope != BudgetScope.bazm && _scopeId == null) return;
                final note = _note.text.trim();
                Navigator.of(context).pop(_BudgetDraft(
                  scope: _scope,
                  scopeId: _scope == BudgetScope.bazm ? null : _scopeId,
                  amount: double.parse(_amount.text.trim()),
                  note: note.isEmpty ? null : note,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}
