import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../models/expense.dart';
import '../../providers/pocket_ic_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/success_animation.dart';

/// Expenses this pocket has logged, split by where each one has got to.
///
/// A Pocket In-Charge cannot send anything to Finance (CLAUDE.md rule 19).
/// Everything logged here inserts with `submitted_to_finance = FALSE` and waits
/// for the Bazm In-Charge to review it — so the two sections are the whole
/// story of an expense from this seat, and there is no button to skip the
/// middle step.
class PocketExpensesScreen extends ConsumerStatefulWidget {
  const PocketExpensesScreen({super.key});

  @override
  ConsumerState<PocketExpensesScreen> createState() =>
      _PocketExpensesScreenState();
}

class _PocketExpensesScreenState extends ConsumerState<PocketExpensesScreen> {
  bool _showSuccess = false;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(myPocketExpensesProvider);
    final all = expensesAsync.valueOrNull ?? const <Expense>[];

    return Stack(
      children: [
        Scaffold(
          appBar: AppHeader(
            title: 'Expenses',
            actions: [
              CsvExportButton(
                hasData: all.isNotEmpty,
                isLoading: _exporting,
                onExport: () => _export(all),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openForm,
            icon: const Icon(Icons.add),
            label: const Text('Log Expense'),
          ),
          body: expensesAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(
                e, () => ref.invalidate(myPocketExpensesProvider)),
            data: (expenses) {
              if (expenses.isEmpty) {
                return EmptyState(
                  illustration: EmptyStateArt.donations,
                  title: 'Nothing logged',
                  subtitle:
                      'Log what the pocket spends. The Bazm In-Charge reviews '
                      'each one before Finance sees it.',
                  action: SizedBox(
                    width: 220,
                    child: PrimaryButton(
                      label: 'Log Expense',
                      icon: Icons.add,
                      onPressed: _openForm,
                    ),
                  ),
                );
              }

              final waiting =
                  expenses.where((e) => !e.submittedToFinance).toList();
              final forwarded =
                  expenses.where((e) => e.submittedToFinance).toList();

              return ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  SectionHeader(
                    title: 'With the Bazm In-Charge  ·  ${waiting.length}',
                  ),
                  if (waiting.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                      child: Text('Nothing waiting on review.',
                          style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                    )
                  else
                    for (final e in waiting)
                      AppCard(
                        title: e.description,
                        subtitle: _line(e),
                        trailingText: e.amount.toStringAsFixed(0),
                      ),

                  if (forwarded.isNotEmpty) ...[
                    const SectionHeader(title: 'Sent to Finance'),
                    for (final e in forwarded)
                      AppCard(
                        title: e.description,
                        subtitle: _line(e),
                        trailing: const StatusBadge(status: BadgeStatus.approved),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
        if (_showSuccess)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Expense logged',
              onComplete: () {
                if (mounted) setState(() => _showSuccess = false);
              },
            ),
          ),
      ],
    );
  }

  static String _line(Expense e) => [
        '${e.expenseDate.day}/${e.expenseDate.month}/${e.expenseDate.year}',
        if (e.category?.isNotEmpty == true) e.category!,
      ].join('  ·  ');

  Future<void> _openForm() async {
    final draft = await showModalBottomSheet<_ExpenseDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _ExpenseForm(),
    );
    if (draft == null || !mounted) return;

    try {
      await ref.read(pocketIcActionsProvider.notifier).logExpense(
            amount: draft.amount,
            description: draft.description,
            category: draft.category,
            date: draft.date,
            notes: draft.notes,
          );
      if (mounted) setState(() => _showSuccess = true);
    } catch (e) {
      if (!mounted) return;
      final denied = e.toString().contains('row-level security');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(denied
            ? 'You can only log expenses for your own pocket.'
            : 'Could not log the expense.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _export(List<Expense> expenses) async {
    setState(() => _exporting = true);
    try {
      final pocket = ref.read(myPocketProvider).valueOrNull;
      await exportCsv(
        fileName: csvFileName('pocket-expenses'),
        shareText: pocket == null ? null : '${pocket.name} — expenses',
        rows: [
          const [
            'Date',
            'Description',
            'Category',
            'Amount',
            'Status',
            'Logged by',
            'Notes',
          ],
          for (final e in expenses)
            [
              e.expenseDate.toIso8601String().split('T').first,
              e.description,
              e.category ?? '',
              e.amount,
              e.submittedToFinance ? 'Sent to Finance' : 'Awaiting Bazm review',
              e.loggedByName,
              e.notes ?? '',
            ],
        ],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not build the export.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

class _ExpenseDraft {
  final double amount;
  final String description;
  final String? category;
  final DateTime date;
  final String? notes;

  const _ExpenseDraft({
    required this.amount,
    required this.description,
    this.category,
    required this.date,
    this.notes,
  });
}

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm();

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  static const _categories = [
    'Refreshments',
    'Stationery',
    'Travel',
    'Venue',
    'Printing',
    'Other',
  ];

  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _notes = TextEditingController();
  String _category = _categories.first;
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Log an expense', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceSmall),
            Text(
              'Goes to the Bazm In-Charge for review. Finance sees it only '
              'after they forward it.',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),

            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount'),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                // The column is CHECK (amount > 0) — catching it here beats
                // letting the whole insert bounce off the database.
                if (n == null || n <= 0) return 'Enter an amount above zero';
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _description,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'What was it for'),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Say what it was for' : null,
            ),
            const SizedBox(height: spaceStandard),

            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final c in _categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: spaceStandard),

            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date',
                  prefixIcon: Icon(Icons.calendar_today, size: 18),
                ),
                child: Text('${_date.day}/${_date.month}/${_date.year}'),
              ),
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _notes,
              maxLines: 2,
              // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: spaceLarge),

            PrimaryButton(label: 'Submit', onPressed: _submit),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_ExpenseDraft(
      amount: double.parse(_amount.text.trim()),
      description: _description.text.trim(),
      category: _category,
      date: _date,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    ));
  }
}
