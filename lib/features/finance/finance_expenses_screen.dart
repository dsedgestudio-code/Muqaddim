import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import 'money_write_guard.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../core/money.dart';
import '../../models/expense.dart';
import '../../providers/expense_admin_provider.dart';
import '../../providers/finance_provider.dart' show isMonthClosedProvider;
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import 'expense_form_sheet.dart';

/// Every expense that reached Finance, for one month.
///
/// What arrives here is decided by `exp_select_finance`: everything EXCEPT
/// unsubmitted pocket rows, which are still with the Bazm In-Charge. The source
/// filter below is the user's convenience, not the rule — the rule is in SQL.
///
/// Flagging is the distinctive action. Finance does not reject an entry; it
/// raises a question on it for the Nazim and leaves the branch's figures
/// untouched. That is why flagged rows keep their amount and gain a red edge
/// rather than changing state.
class FinanceExpensesScreen extends ConsumerStatefulWidget {
  /// Rendered as a drill-down instead of a Finance tab.
  ///
  /// The Nazim reaches this screen from their own More tab (BUILD_06 — "full
  /// edit access for expenses, can fix what Finance missed"), where a Finance
  /// bottom nav would be wrong and every tab under it unreachable. Same
  /// screen, same filters, same CSV — a back button instead of a nav bar.
  final bool asOverlay;

  const FinanceExpensesScreen({this.asOverlay = false, super.key});

  @override
  ConsumerState<FinanceExpensesScreen> createState() =>
      _FinanceExpensesScreenState();
}

class _FinanceExpensesScreenState
    extends ConsumerState<FinanceExpensesScreen> {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  String? _category;
  String _source = 'all';
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final async = ref.watch(expensesForPeriodProvider(_year, _month));
    // A closed month is read-only. Unknown counts as open: the list must render
    // while this resolves, and the database refuses the write either way.
    final isClosed =
        ref.watch(isMonthClosedProvider(_year, _month)).valueOrNull ?? false;
    final categories =
        ref.watch(expenseCategoriesProvider).valueOrNull ?? const <String>[];

    final all = async.valueOrNull ?? const <Expense>[];
    final shown = all.where(_matches).toList();
    final total = shown.fold<double>(0, (t, e) => t + e.amount);

    final appBar = AppHeader(
      title: 'Expenses',
      actions: [
        CsvExportButton(
          hasData: shown.isNotEmpty,
          isLoading: _exporting,
          onExport: () => _export(shown),
        ),
      ],
    );

    final fab = FloatingActionButton.extended(
      heroTag: null,
      onPressed: () => _openForm(),
      icon: const Icon(Icons.add),
      label: const Text('Log Expense'),
    );

    final body = Column(
        children: [
          MonthChips(
            selected: _month,
            onSelected: (m) => setState(() => _month = m),
          ),
          _Filters(
            categories: categories,
            category: _category,
            source: _source,
            onCategory: (c) => setState(() => _category = c),
            onSource: (s) => setState(() => _source = s),
          ),
          Expanded(
            child: async.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(e,
                  () => ref.invalidate(expensesForPeriodProvider(_year, _month))),
              data: (_) {
                if (shown.isEmpty) {
                  return EmptyState(
                    illustration: EmptyStateArt.donations,
                    title: all.isEmpty
                        ? 'Nothing for ${MonthChips.nameOf(_month)}'
                        : 'No expense matches these filters',
                    subtitle: all.isEmpty
                        ? 'Branch expenses appear here as they are logged. '
                            'Pocket expenses arrive once the Bazm In-Charge '
                            'sends them on.'
                        : 'Clear a filter to see the rest of the month.',
                  );
                }

                // Grouped by DAY, with that day's subtotal on the right.
                //
                // A flat list of forty cards and one month total at the bottom
                // is the shape you get when nobody has had to tie the books to
                // anything. Reconciling against a bank line or a cash count is
                // done a day at a time, and the day subtotal is the number the
                // Finance Rufqa is actually comparing — without it they were
                // adding up cards on their fingers.
                //
                // Built as a flat item list rather than nested builders so the
                // whole thing stays lazily built: a heavy month is still one
                // ListView, not a Column of Columns that lays out every row.
                final rows = groupExpensesByDay(shown);

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final row = rows[i];
                    if (row is DayHeader) {
                      return _DayHeaderTile(header: row);
                    }
                    final e = (row as DayEntry).expense;

                    // ⚠️ NO SWIPE-TO-DELETE ON A CLOSED MONTH. BUILD_18 item 36.
                    //
                    // `guard_closed_month` refuses the write, so the gesture
                    // ended in "That month is closed. Ask the Nazim to reopen
                    // it." — after the row had already animated away and come
                    // back. Offering a destructive action that the database is
                    // certain to refuse is the dead-affordance pattern this
                    // codebase has now fixed three times.
                    //
                    // Removing the affordance rather than guarding inside the
                    // handler, which is what `aanat_tab` learned to do: a row
                    // that cannot be deleted should not swipe at all.
                    if (isClosed) {
                      return _ExpenseCard(
                        expense: e,
                        onTap: () => context
                            .push('${Routes.finance}/expenses/${e.id}'),
                        // Flagging is refused on a closed month for the same
                        // reason, so the control is absent rather than dead.
                        onFlag: null,
                      );
                    }

                    return Dismissible(
                      key: ValueKey(e.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        color: colorRed,
                        padding: const EdgeInsets.only(right: spaceScreen),
                        child: Icon(Icons.delete, color: context.onHeader),
                      ),
                      confirmDismiss: (_) => _confirmDelete(e),
                      onDismissed: (_) => _delete(e),
                      child: _ExpenseCard(
                        expense: e,
                        // Tap opens the RECORD, not the editor. Finance's job
                        // here is reviewing, and an editor is a poor reader —
                        // it never showed the split lines, who reviewed the
                        // entry, or whether the month was locked. Edit is one
                        // tap further in, where the reader already knows what
                        // they are changing.
                        //
                        // ⚠️ EXCEPT in the Nazim's overlay. `/finance/...` is
                        // an absolute path the router guard correctly refuses a
                        // Nazim, so navigating there would bounce them to their
                        // dashboard — the exact trapdoor the read-only Finance
                        // tabs already shipped once. The Nazim's stated job on
                        // this screen is "fix what Finance missed", so for them
                        // the tap stays on the editor.
                        onTap: widget.asOverlay
                            ? () => _openForm(existing: e)
                            : () =>
                                context.push('${Routes.finance}/expenses/${e.id}'),
                        onFlag: () => _toggleFlag(e),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (shown.isNotEmpty)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: spaceScreen, vertical: spaceMedium),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  border: Border(
                      top: BorderSide(color: Theme.of(context).dividerColor)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total — ${MonthChips.nameOf(_month)}',
                        style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                      ),
                    ),
                    Text(pkr(total),
                        style: AppTextStyles.numberMedium
                            .copyWith(color: colorOutflow)),
                  ],
                ),
              ),
            ),
        ],
    );

    // A Finance Rufqa gets their tab bar; the Nazim gets a back button.
    if (widget.asOverlay) {
      return Scaffold(appBar: appBar, body: body, floatingActionButton: fab);
    }

    return Scaffold(
      appBar: appBar,
      body: body,
      floatingActionButtonLocation: aboveNavCapsule,
      floatingActionButton: fab,
    );
  }


  bool _matches(Expense e) {
    if (_category != null && e.category != _category) return false;
    if (_source == 'all') return true;
    return e.expenseSource == _source;
  }

  /// One shared save path with the expense detail screen — see
  /// `openExpenseForm`, which owns the result-to-patch mapping so the two
  /// callers cannot drift.
  Future<void> _openForm({Expense? existing}) => openExpenseForm(
        context,
        ref,
        year: _year,
        month: _month,
        existing: existing,
      );

  Future<void> _toggleFlag(Expense e) async {
    if (e.flaggedForNazim) {
      await _guarded(() => ref
          .read(expenseAdminActionsProvider.notifier)
          .setFlag(expense: e, flagged: false));
      return;
    }

    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => _FlagDialog(expense: e),
    );
    if (note == null || !mounted) return;

    await _guarded(() => ref
        .read(expenseAdminActionsProvider.notifier)
        .setFlag(expense: e, flagged: true, note: note));
  }

  Future<bool> _confirmDelete(Expense e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this expense?'),
        content: Text(
          '${pkr(e.amount)} — ${e.description}.\n\n'
          'This removes it from the month\'s books entirely. If something looks '
          'wrong, flagging it for the Nazim keeps the record.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _delete(Expense e) => _guarded(
      () => ref.read(expenseAdminActionsProvider.notifier).deleteExpense(e));

  /// ⚠️ NO RE-ENTRANCY GATE HERE, AND THAT IS DELIBERATE.
  ///
  /// The other four money screens use `MoneyWriteGuard`, which refuses a second
  /// write while one is in flight. This screen deletes from a `Dismissible`:
  /// by the time the write starts, the row has already animated off the list.
  /// A guard that silently early-returned would leave the list showing one
  /// thing and the database holding another — so the control flow stays as it
  /// is and only the SENTENCE is shared, which is the part that was drifting.
  Future<void> _guarded(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      showMoneyWriteError(context, e);
    }
  }

  Future<void> _export(List<Expense> expenses) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('expenses'),
        shareText: 'Expenses — ${MonthChips.nameOf(_month)} $_year',
        rows: [
          const [
            'Date', 'Month', 'Source', 'Category', 'Description',
            'Amount', 'Split', 'Flagged', 'Programme', 'Logged by',
          ],
          for (final e in expenses)
            [
              csvDate(e.expenseDate),
              MonthChips.nameOf(e.month),
              e.sourceLabel,
              e.category ?? '',
              e.description,
              e.amount,
              e.isSplit ? 'Yes' : 'No',
              e.flaggedForNazim ? (e.flaggedNote ?? 'Yes') : 'No',
              e.linkedProgramName ?? '',
              e.loggedByName,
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

class _Filters extends StatelessWidget {
  final List<String> categories;
  final String? category;
  final String source;
  final ValueChanged<String?> onCategory;
  final ValueChanged<String> onSource;

  const _Filters({
    required this.categories,
    required this.category,
    required this.source,
    required this.onCategory,
    required this.onSource,
  });

  static const _sources = [
    ('all', 'All'),
    ('circle', 'Circle'),
    ('pocket', 'Pocket'),
    ('bazm', 'Bazm'),
    ('nazim', 'Nazim'),
    ('finance_direct', 'Direct'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            itemCount: _sources.length,
            separatorBuilder: (_, __) => const SizedBox(width: spaceSmall),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(_sources[i].$2),
              selected: source == _sources[i].$1,
              onSelected: (_) => onSource(_sources[i].$1),
            ),
          ),
        ),
        if (categories.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceSmall, spaceScreen, spaceSmall),
            child: DropdownButtonFormField<String?>(
              initialValue: category,
              isDense: true,
              decoration: const InputDecoration(
                labelText: 'Category',
                isDense: true,
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('All categories')),
                for (final c in categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: onCategory,
            ),
          ),
      ],
    );
  }
}

class _ExpenseCard extends StatelessWidget {
  final Expense expense;
  final VoidCallback onTap;
  /// Null on a closed month — the write is refused, so the control is absent
  /// rather than dead.
  final VoidCallback? onFlag;

  const _ExpenseCard({
    required this.expense,
    required this.onTap,
    this.onFlag,
  });

  @override
  Widget build(BuildContext context) {
    final e = expense;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Material(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(spaceStandard),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              // A flagged entry keeps its figures and gains a red edge — it is
              // a question raised, not a value changed.
              border: Border.all(
                color: e.flaggedForNazim
                    ? colorRed
                    : Theme.of(context).dividerColor,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (e.flaggedForNazim)
                  Container(
                    width: 3,
                    height: 44,
                    margin: const EdgeInsets.only(right: spaceMedium),
                    decoration: BoxDecoration(
                      color: colorRed,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.description,
                          style:
                              AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                      const SizedBox(height: spaceMicro),
                      Wrap(
                        spacing: spaceSmall,
                        runSpacing: spaceMicro,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _Pill(text: e.sourceLabel, color: context.accent),
                          if (e.category?.isNotEmpty == true)
                            _Pill(text: e.category!, color: context.highlight),
                          if (e.isSplit)
                            _Pill(text: 'Split', color: context.textSecondary),
                          Text(
                            '${e.expenseDate.day}/${e.expenseDate.month}/'
                            '${e.expenseDate.year}',
                            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                          ),
                        ],
                      ),
                      if (e.linkedProgramName != null)
                        Padding(
                          padding: const EdgeInsets.only(top: spaceMicro),
                          child: Text('For ${e.linkedProgramName}',
                              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                        ),
                      if (e.flaggedForNazim && e.flaggedNote != null)
                        Padding(
                          padding: const EdgeInsets.only(top: spaceMicro),
                          child: Text(
                            'Flagged: ${e.flaggedNote}',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: colorRed),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: spaceMedium),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(pkr(e.amount),
                        style: AppTextStyles.bodyLarge.copyWith(
                            color: colorOutflow, fontWeight: FontWeight.w600)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        e.flaggedForNazim ? Icons.flag : Icons.outlined_flag,
                        size: 18,
                        color: e.flaggedForNazim ? colorRed : context.textSecondary,
                      ),
                      tooltip: e.flaggedForNazim
                          ? 'Clear flag'
                          : 'Flag for the Nazim',
                      onPressed: onFlag,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;

  const _Pill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceSmall, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text,
            style: AppTextStyles.labelSmall.copyWith(color: color)),
      );
}

class _FlagDialog extends StatefulWidget {
  final Expense expense;
  const _FlagDialog({required this.expense});

  @override
  State<_FlagDialog> createState() => _FlagDialogState();
}

class _FlagDialogState extends State<_FlagDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Flag for the Nazim'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${pkr(widget.expense.amount)} — ${widget.expense.description}',
            style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
          ),
          const SizedBox(height: spaceMedium),
          TextField(
            controller: _note,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'What should the Nazim look at?',
            ),
          ),
          const SizedBox(height: spaceSmall),
          Text(
            'The entry is left exactly as filed. Flagging asks a question, it '
            'does not change the figures.',
            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final note = _note.text.trim();
            if (note.isEmpty) return;
            Navigator.of(context).pop(note);
          },
          child: const Text('Flag'),
        ),
      ],
    );
  }
}

/// One day's heading in the grouped ledger, carrying that day's subtotal.
///
/// Mutable `total` on purpose: the header is appended BEFORE its entries are
/// known, and filling it in afterwards is cheaper than walking the month twice
/// to pre-compute every group.
class DayHeader {
  final DateTime date;
  double total = 0;

  DayHeader({required this.date});
}

class DayEntry {
  final Expense expense;
  const DayEntry(this.expense);
}

class _DayHeaderTile extends StatelessWidget {
  final DayHeader header;

  const _DayHeaderTile({required this.header});

  @override
  Widget build(BuildContext context) {
    final d = header.date;
    final today = DateUtils.dateOnly(DateTime.now());
    final label = d == today
        ? 'Today'
        : d == today.subtract(const Duration(days: 1))
            ? 'Yesterday'
            : '${d.day} ${MonthChips.nameOf(d.month)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, spaceSmall),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: AppTextStyles.overline
                    .copyWith(color: context.textSecondary)),
          ),
          const SizedBox(width: spaceSmall),
          Text(
            // Signed, because every row under it is money leaving. An unsigned
            // subtotal beside an unsigned month total reads as income.
            '−${pkr(header.total)}',
            style: AppTextStyles.numberInline.copyWith(color: colorOutflow),
          ),
        ],
      ),
    );
  }
}

/// Flatten a month into `[header, entry, entry, header, entry, …]`.
///
/// Top-level and public so it can be tested: the day subtotals it computes are
/// money a Finance Rufqa reconciles against a cash count, and a grouping bug
/// would show a wrong figure that still looked plausible. See
/// `test/core/expense_grouping_test.dart`.
///
/// The list arrives already sorted by `expense_date` descending from
/// `expensesForPeriod`, so this is one pass and never a sort — re-sorting here
/// would be a second opinion about ordering that could disagree with the
/// query's.
List<Object> groupExpensesByDay(List<Expense> expenses) {
  final out = <Object>[];
  DateTime? day;
  var runningStart = 0;

  void closeDay() {
    if (day == null) return;
    // The subtotal is written back into the header that was appended BEFORE
    // its entries, which is why the header is mutable rather than const.
    (out[runningStart] as DayHeader).total = out
        .skip(runningStart + 1)
        .whereType<DayEntry>()
        .fold<double>(0, (t, e) => t + e.expense.amount);
  }

  for (final e in expenses) {
    // dateOnly, because expense_date can carry a time component and two
    // entries on the same day would otherwise open two groups.
    final d = DateUtils.dateOnly(e.expenseDate);
    if (day == null || d != day) {
      closeDay();
      day = d;
      runningStart = out.length;
      out.add(DayHeader(date: d));
    }
    out.add(DayEntry(e));
  }
  closeDay();
  return out;
}
