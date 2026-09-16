import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../providers/circle_ic_provider.dart';
import '../../widgets/primary_button.dart';

/// Log a circle expense.
///
/// ⚠️ REWRITTEN. This form used to warn that a circle expense was FINAL the
/// moment it was saved, because it inserted `submitted_to_finance = true`.
///
/// `06_SCREENS_FINANCE.md` says it is inserted FALSE and "sits in a pending
/// state until Bazm IC or Finance reviews". Finance still sees it at once —
/// `exp_select_finance` hides only unsubmitted POCKET expenses, which is what
/// CLAUDE.md rule 19 actually restricts. So nothing is delayed, and
/// `exp_update_scoped` now lets the author fix their own row while it is still
/// pending. A typo is no longer permanent.
///
/// Contrast with pocket expenses, which sit unsubmitted until the Bazm
/// In-Charge forwards them, and stay editable until then.
class CircleExpenseForm extends ConsumerStatefulWidget {
  const CircleExpenseForm({super.key});

  /// Opens the sheet. Returns true when an expense was saved.
  static Future<bool> show(BuildContext context) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const CircleExpenseForm(),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<CircleExpenseForm> createState() => _CircleExpenseFormState();
}

class _CircleExpenseFormState extends ConsumerState<CircleExpenseForm> {
  static const _categories = [
    'Program',
    'Refreshments',
    'Travel',
    'Printing',
    'Books',
    'Other',
  ];

  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _notes = TextEditingController();

  String? _category;
  DateTime _date = DateTime.now();
  bool _busy = false;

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
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Log an expense', style: AppTextStyles.headlineLarge),
              const SizedBox(height: spaceLarge),

              TextFormField(
                controller: _amount,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  // The column is CHECK (amount > 0) — reject it here rather
                  // than letting the insert fail.
                  if (n == null || n <= 0) return 'Enter an amount above zero';
                  return null;
                },
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'What was it for?'),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Add a short description' : null,
              ),
              const SizedBox(height: spaceStandard),

              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final c in _categories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _category = v),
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

              // ── The warning ────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(spaceStandard),
                decoration: BoxDecoration(
                  color: colorRed.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorRed.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: context.accent, size: 20),
                    const SizedBox(width: spaceMedium),
                    Expanded(
                      child: Text(
                        'Finance sees this straight away. You can still edit or '
                        'delete it until they review it.',
                        style:
                            AppTextStyles.bodyMedium.copyWith(color: context.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: spaceLarge),

              PrimaryButton(
                label: 'Log Expense',
                isLoading: _busy,
                onPressed: _confirmAndSave,
              ),
            ],
          ),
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

  Future<void> _confirmAndSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = double.parse(_amount.text.trim());

    // Still confirmed, still repeating the amount back — a mistyped figure is
    // now correctable rather than permanent, but it is far cheaper to catch
    // here than to find during a month close.
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log this expense?'),
        content: Text(
          '${amount.toStringAsFixed(2)} for "${_description.text.trim()}".\n\n'
          'Finance sees it straight away. You can edit it until they review it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log expense'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(circleIcActionsProvider.notifier).logExpense(
            amount: amount,
            description: _description.text.trim(),
            category: _category,
            date: _date,
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save the expense.'),
        backgroundColor: colorRed,
      ));
    }
  }
}
