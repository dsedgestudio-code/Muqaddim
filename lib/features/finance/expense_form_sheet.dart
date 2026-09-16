import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../models/expense.dart';
import '../../providers/collection_provider.dart' show isClosedMonthError;
import '../../providers/expense_admin_provider.dart';
import '../../providers/month_close_provider.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';

/// What the form hands back.
class ExpenseFormResult {
  final double amount;
  final String description;
  final String category;
  final int month;
  final DateTime date;
  final String? linkedProgramId;
  final List<SplitDraft> splits;
  final bool flagged;
  final String? flagNote;
  final String? notes;

  const ExpenseFormResult({
    required this.amount,
    required this.description,
    required this.category,
    required this.month,
    required this.date,
    this.linkedProgramId,
    this.splits = const [],
    this.flagged = false,
    this.flagNote,
    this.notes,
  });
}

/// Open the form and persist whatever comes back.
///
/// Lives here, next to the result it maps, because TWO screens now reach the
/// form: the expenses list and the expense detail drill-in. The mapping from
/// [ExpenseFormResult] to a `patch` map is the kind of thing that gets copied
/// once and then edited in only one of the two copies — and a field dropped
/// from one path writes a silently incomplete expense.
///
/// Returns true when something was saved, so a caller can refresh.
Future<bool> openExpenseForm(
  BuildContext context,
  WidgetRef ref, {
  required int year,
  required int month,
  Expense? existing,
}) async {
  final result = await showModalBottomSheet<ExpenseFormResult>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => ExpenseFormSheet(
      year: year,
      month: month,
      existing: existing,
    ),
  );
  if (result == null || !context.mounted) return false;

  final actions = ref.read(expenseAdminActionsProvider.notifier);
  try {
    if (existing == null) {
      await actions.logDirectExpense(
        amount: result.amount,
        description: result.description,
        category: result.category,
        year: year,
        month: result.month,
        date: result.date,
        linkedProgramId: result.linkedProgramId,
        splits: result.splits,
        flagForNazim: result.flagged,
        flagNote: result.flagNote,
        notes: result.notes,
      );
    } else {
      await actions.updateExpense(
        expense: existing,
        patch: {
          'amount': result.amount,
          'description': result.description,
          'category': result.category,
          'month': result.month,
          'expense_date': result.date.toIso8601String().split('T').first,
          'linked_program_id': result.linkedProgramId,
          'flagged_for_nazim': result.flagged,
          'flagged_note': result.flagged ? result.flagNote : null,
          'notes': result.notes,
        },
        splits: result.splits,
      );
    }
    return true;
  } catch (e) {
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isClosedMonthError(e)
          ? 'That month is closed. Ask the Nazim to reopen it.'
          : 'Could not save that entry.'),
      backgroundColor: colorRed,
    ));
    return false;
  }
}

/// Log or correct an expense, with splits, a program link and the Nazim flag.
///
/// ⚠️ A SPLIT MUST RECONCILE. The parent `amount` is what hits the balance and
/// the split lines are what the category breakdown is built from. If they
/// disagree, the monthly report's categories silently stop adding up to its own
/// total — so the form refuses to save rather than storing a hole.
///
/// Month and date are separate fields on purpose. An expense incurred in
/// December but recorded in January belongs to December's books; the date
/// records when it happened, the month records which books it lands in.
class ExpenseFormSheet extends ConsumerStatefulWidget {
  final int year;
  final int month;
  final Expense? existing;

  const ExpenseFormSheet({
    required this.year,
    required this.month,
    this.existing,
    super.key,
  });

  @override
  ConsumerState<ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends ConsumerState<ExpenseFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final _amount = TextEditingController(
      text: moneyFieldText(widget.existing?.amount));
  late final _description =
      TextEditingController(text: widget.existing?.description ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late final _flagNote =
      TextEditingController(text: widget.existing?.flaggedNote ?? '');

  String? _category;
  late int _month = widget.existing?.month ?? widget.month;
  late DateTime _date = widget.existing?.expenseDate ?? DateTime.now();
  late String? _programId = widget.existing?.linkedProgramId;
  late bool _linkProgram = widget.existing?.linkedProgramId != null;
  late bool _flag = widget.existing?.flaggedForNazim ?? false;
  bool _split = false;
  final _splits = <_SplitRow>[];
  String? _splitError;
  bool _loadedSplits = false;

  @override
  void initState() {
    super.initState();
    _category = widget.existing?.category;
    _split = widget.existing?.isSplit ?? false;
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _notes.dispose();
    _flagNote.dispose();
    for (final s in _splits) {
      s.dispose();
    }
    super.dispose();
  }

  /// Months of THIS year that are closed, so the picker can refuse them.
  ///
  /// Scoped to `widget.year` because the picker only offers months — the year
  /// is fixed by the screen that opened this sheet. An empty set while the
  /// query is in flight leaves every month selectable for a moment, which is
  /// the safe direction: the database still refuses the write, so the worst
  /// case is the old behaviour rather than a month wrongly greyed out.
  Set<int> get _closedMonths => {
        for (final m
            in ref.watch(closedMonthsProvider).valueOrNull ?? const [])
          if (m.year == widget.year) m.month,
      };

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(expenseCategoriesProvider).valueOrNull ?? const <String>[];
    final programs = _linkProgram
        ? ref.watch(programsInMonthProvider(widget.year, _month)).valueOrNull ??
            const []
        : const [];

    // Seed the split rows from what is stored, once, when editing.
    if (widget.existing != null && _split && !_loadedSplits) {
      final stored =
          ref.watch(expenseSplitsProvider(widget.existing!.id)).valueOrNull;
      if (stored != null) {
        _loadedSplits = true;
        for (final s in stored) {
          _splits.add(_SplitRow(category: s.category, amount: s.amount));
        }
      }
    }

    if (_category == null && categories.isNotEmpty) {
      _category = categories.first;
    }

    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.existing == null ? 'Log Expense' : 'Edit expense',
                style: AppTextStyles.headlineLarge,
              ),
              if (widget.existing != null) ...[
                const SizedBox(height: spaceMicro),
                Text(
                  'Filed by ${widget.existing!.loggedByName} as '
                  '${widget.existing!.sourceLabel}',
                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                ),
              ],
              const SizedBox(height: spaceLarge),

              TextFormField(
                controller: _description,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  helperText: 'What the money was spent on',
                ),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Say what it was for' : null,
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount'),
                onChanged: (_) => setState(() => _splitError = null),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'Enter an amount above zero';
                  return null;
                },
              ),
              const SizedBox(height: spaceStandard),

              DropdownButtonFormField<String>(
                initialValue:
                    categories.contains(_category) ? _category : null,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _category = v),
                validator: (v) => v == null ? 'Pick a category' : null,
              ),

              // ⚠️ SAY WHERE THE MONEY IS ABOUT TO GO. `105` redirects a
              // Markaz-category expense into `markaz_submissions` at the
              // database, because a payment to the centre has its own table,
              // its own line on the statement and its own pre-close check —
              // and because a row in BOTH tables is money subtracted twice
              // from the carry-forward.
              //
              // The redirect is right, but it means this row will not appear
              // in the expense list afterwards. Unexplained, that reads as a
              // save that failed.
              if (_isMarkaz(_category))
                Padding(
                  padding: const EdgeInsets.only(top: spaceSmall),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 16, color: context.accent),
                      const SizedBox(width: spaceSmall),
                      Expanded(
                        child: Text(
                          'This is recorded as a Markaz submission, not a '
                          'general expense — it appears under Markaz and on '
                          'the statement\'s Markaz line.',
                          style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: spaceStandard),

              Row(
                children: [
                  Expanded(
                    // ⚠️ A CLOSED MONTH IS NOT SELECTABLE — SUGGESTIONS S4.1.
                    //
                    // This listed all twelve regardless. Picking a closed one
                    // filled the whole form, tapped Save, and got "That month
                    // is closed. Ask the Nazim to reopen it." from
                    // `guard_closed_month` — after the typing. It is the same
                    // dead-affordance pattern already removed from the expense
                    // list's swipe-to-delete and the Aanat long-press: an
                    // option the database is certain to refuse should not be
                    // offered.
                    child: DropdownButtonFormField<int>(
                      initialValue: _month,
                      decoration: const InputDecoration(labelText: 'Month'),
                      items: [
                        for (var m = 1; m <= 12; m++)
                          DropdownMenuItem(
                            value: m,
                            // Disabled rather than hidden: a month vanishing
                            // from the list looks like a bug, while a greyed
                            // "December — closed" explains itself and tells
                            // the reader what to ask the Nazim for.
                            enabled: !_closedMonths.contains(m),
                            child: Text(
                              _closedMonths.contains(m)
                                  ? '${MonthChips.nameOf(m)} — closed'
                                  : MonthChips.nameOf(m),
                              style: _closedMonths.contains(m)
                                  ? TextStyle(color: context.textMuted)
                                  : null,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        _month = v ?? _month;
                        // A different month has different programs.
                        _programId = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: spaceStandard),
                  Expanded(
                    child: InkWell(
                      onTap: _pickDate,
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Date'),
                        child:
                            Text('${_date.day}/${_date.month}/${_date.year}'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: spaceSmall),

              // ── Programme link ─────────────────────────────────────────
              SwitchListTile(
                value: _linkProgram,
                contentPadding: EdgeInsets.zero,
                title: const Text('Linked to a programme'),
                subtitle: const Text(
                    'Ties the spend to an event, for the monthly report.'),
                onChanged: (v) => setState(() {
                  _linkProgram = v;
                  if (!v) _programId = null;
                }),
              ),
              if (_linkProgram)
                if (programs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: spaceSmall),
                    child: Text(
                      'No programmes were logged in this month.',
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _programId,
                    decoration: const InputDecoration(labelText: 'Programme'),
                    items: [
                      for (final p in programs)
                        DropdownMenuItem(value: p.id, child: Text(p.name)),
                    ],
                    onChanged: (v) => setState(() => _programId = v),
                  ),
              const SizedBox(height: spaceSmall),

              // ── Split ──────────────────────────────────────────────────
              //
              // ⚠️ NOT AVAILABLE FOR MARKAZ. `105` redirects that category
              // into `markaz_submissions`, which has no split lines and no
              // room for them — a payment to the centre is one payment, not
              // a spend divided across categories. Left enabled, the split
              // rows would be silently dropped on save.
              SwitchListTile(
                value: _split && !_isMarkaz(_category),
                contentPadding: EdgeInsets.zero,
                title: const Text('Split across categories'),
                subtitle: Text(_isMarkaz(_category)
                    ? 'A Markaz submission is a single payment.'
                    : 'The parts must add up to the amount.'),
                onChanged: _isMarkaz(_category)
                    ? null
                    : (v) => setState(() {
                  _split = v;
                  _splitError = null;
                  if (v && _splits.isEmpty) {
                    _splits.add(_SplitRow(category: _category ?? ''));
                  }
                }),
              ),
              if (_split) ...[
                for (var i = 0; i < _splits.length; i++)
                  _SplitEditor(
                    row: _splits[i],
                    categories: categories,
                    onChanged: () => setState(() => _splitError = null),
                    onRemove: _splits.length == 1
                        ? null
                        : () => setState(() {
                              _splits.removeAt(i).dispose();
                              _splitError = null;
                            }),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      _splits.add(_SplitRow(category: _category ?? ''));
                      _splitError = null;
                    }),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add line'),
                  ),
                ),
                _SplitTally(
                  total: double.tryParse(_amount.text.trim()) ?? 0,
                  splitTotal:
                      _splits.fold<double>(0, (t, s) => t + s.value),
                ),
                if (_splitError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: spaceSmall),
                    child: Text(_splitError!,
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: colorRed)),
                  ),
              ],
              const SizedBox(height: spaceSmall),

              // ── Flag ───────────────────────────────────────────────────
              SwitchListTile(
                value: _flag,
                contentPadding: EdgeInsets.zero,
                title: const Text('Flag for the Nazim'),
                subtitle: const Text(
                    'Raises a question without changing the entry.'),
                onChanged: (v) => setState(() => _flag = v),
              ),
              if (_flag)
                TextFormField(
                  controller: _flagNote,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'What should the Nazim look at?',
                  ),
                  validator: (v) => _flag && (v?.trim().isEmpty ?? true)
                      ? 'A flag needs a reason'
                      : null,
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

              PrimaryButton(label: 'Save', onPressed: _submit),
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
      firstDate: DateTime(widget.year - 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = double.parse(_amount.text.trim());
    final drafts = <SplitDraft>[
      if (_split)
        for (final s in _splits)
          if (s.value > 0)
            SplitDraft(category: s.category, amount: s.value),
    ];

    if (_split) {
      if (drafts.isEmpty) {
        setState(() => _splitError = 'Add at least one line with an amount.');
        return;
      }
      if (!splitsReconcile(amount, drafts)) {
        final sum = drafts.fold<double>(0, (t, s) => t + s.amount);
        setState(() => _splitError =
            'The lines add up to ${pkr(sum)}, not ${pkr(amount)}.');
        return;
      }
    }

    final notes = _notes.text.trim();
    Navigator.of(context).pop(ExpenseFormResult(
      amount: amount,
      description: _description.text.trim(),
      category: _category!,
      month: _month,
      date: _date,
      linkedProgramId: _linkProgram ? _programId : null,
      splits: drafts,
      flagged: _flag,
      flagNote: _flag ? _flagNote.text.trim() : null,
      notes: notes.isEmpty ? null : notes,
    ));
  }
}

/// One editable split line. Owns its controller so the sheet can add and remove
/// lines without the text jumping between rows.
class _SplitRow {
  String category;
  final TextEditingController controller;

  _SplitRow({required this.category, double? amount})
      : controller = TextEditingController(
            text: moneyFieldText(amount));

  double get value => double.tryParse(controller.text.trim()) ?? 0;

  void dispose() => controller.dispose();
}

class _SplitEditor extends StatelessWidget {
  final _SplitRow row;
  final List<String> categories;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  const _SplitEditor({
    required this.row,
    required this.categories,
    required this.onChanged,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: spaceSmall),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<String>(
              initialValue:
                  categories.contains(row.category) ? row.category : null,
              isDense: true,
              decoration: const InputDecoration(isDense: true),
              items: [
                for (final c in categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) {
                row.category = v ?? row.category;
                onChanged();
              },
            ),
          ),
          const SizedBox(width: spaceSmall),
          Expanded(
            flex: 2,
            child: TextField(
              controller: row.controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(isDense: true, hintText: '0'),
              onChanged: (_) => onChanged(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: onRemove,
            tooltip: onRemove == null ? null : 'Remove line',
          ),
        ],
      ),
    );
  }
}

/// Live running total, so a mismatch is visible while typing rather than only
/// on save.
class _SplitTally extends StatelessWidget {
  final double total;
  final double splitTotal;

  const _SplitTally({required this.total, required this.splitTotal});

  @override
  Widget build(BuildContext context) {
    final diff = total - splitTotal;
    final balanced = diff.abs() < 0.005;

    return Padding(
      padding: const EdgeInsets.only(top: spaceMicro),
      child: Row(
        children: [
          Expanded(
            child: Text('Lines total ${pkr(splitTotal)}',
                style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
          ),
          Text(
            balanced
                ? 'Balanced'
                : (diff > 0
                    ? '${pkr(diff)} unallocated'
                    : '${pkr(-diff)} over'),
            style: AppTextStyles.labelSmall.copyWith(
              color: balanced ? context.highlight : colorRed,
            ),
          ),
        ],
      ),
    );
  }
}

/// True for the category `105` redirects into `markaz_submissions`.
///
/// Matches the SQL trigger's predicate exactly — case-folded and trimmed —
/// because `expenses.category` is free text and the two must agree about what
/// counts as Markaz. If they ever disagree, the form promises one destination
/// and the database picks another.
bool _isMarkaz(String? category) =>
    (category ?? '').trim().toLowerCase() == 'markaz';
