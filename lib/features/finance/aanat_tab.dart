import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/money.dart';
import '../../providers/collection_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// Aanat for one month, as a roster grouped by circle.
///
/// A roster, not a list of receipts. The whole point is seeing who has NOT
/// paid — a name with a dash beside it is the reason this screen exists, and an
/// append-only list of payments could never show one.
///
/// Long-press a name to log several months at once: someone clearing six
/// months in a single visit is normal, and doing it as six separate taps
/// through six month chips is the kind of thing that makes people keep using
/// the spreadsheet instead.
class AanatTab extends ConsumerStatefulWidget {
  /// Hides every write affordance. Used by the Nazim's read-only Finance
  /// overlay (BUILD_06), which reuses this tab rather than duplicating it —
  /// the Nazim reads the books, Finance keeps them.
  final bool readOnly;

  const AanatTab({this.readOnly = false, super.key});

  @override
  ConsumerState<AanatTab> createState() => _AanatTabState();
}

class _AanatTabState extends ConsumerState<AanatTab> {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final peopleAsync = ref.watch(muawineenProvider);
    final entriesAsync = ref.watch(aanatForMonthProvider(_year, _month));

    // ⚠️ THIS TAB IS RENDERED FOR TWO DIFFERENT ROLES.
    //
    // The Finance Roufka sees it at `/finance/collection`, where they own the
    // data. The Nazim sees the SAME widget embedded in their read-only overlay
    // at `/nazim/finance`. It used to offer "Manage Muawineen" to both, wired
    // to the absolute path `/finance/collection/muawineen` — a route the
    // router guard deliberately refuses to a Nazim (`router_guard_test`: the
    // department roots belong to the department holders).
    //
    // So for the Nazim the button was a trapdoor: tap it, get silently
    // redirected to the dashboard, lose your place. The guard was right; the
    // button should never have been there. An action the viewer cannot perform
    // is not shown at all — that is kinder than showing it and bouncing them,
    // and kinder than loosening a guard that is doing its job.
    //  is the signal the screen already had for exactly this — the
    // Nazim overlay constructs these tabs with . Using it here
    // rather than re-deriving the role keeps one source of truth.
    final canManage = !widget.readOnly;

    return Column(
      children: [
        MonthChips(
          selected: _month,
          onSelected: (m) => setState(() => _month = m),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
          child: Row(
            children: [
              Text('$_year', style: AppTextStyles.labelSmall),
              const Spacer(),
              if (canManage)
                TextButton.icon(
                  onPressed: () =>
                      context.go('${Routes.finance}/collection/muawineen'),
                  icon: const Icon(Icons.group_outlined, size: 18),
                  label: const Text('Manage Muawineen'),
                ),
            ],
          ),
        ),
        Expanded(
          child: peopleAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) =>
                ErrorState.fromError(e, () => ref.invalidate(muawineenProvider)),
            data: (all) {
              final people = all.where((m) => m.collectsAanat).toList();
              if (people.isEmpty) {
                return EmptyState(
                  illustration: EmptyStateArt.donations,
                  title: 'No Muawineen yet',
                  // The Nazim cannot add them, so telling them to is a dead
                  // end. Say who can instead.
                  subtitle: canManage
                      ? 'Add the people who collect Aanat, then log what each '
                          'brings in every month.'
                      : 'Finance has not added anyone who collects Aanat yet. '
                          'Entries appear here once they do.',
                  action: canManage
                      ? SizedBox(
                          width: 240,
                          child: PrimaryButton(
                            label: 'Manage Muawineen',
                            icon: Icons.group_outlined,
                            onPressed: () => context
                                .go('${Routes.finance}/collection/muawineen'),
                          ),
                        )
                      : null,
                );
              }

              final entries = entriesAsync.valueOrNull ?? const {};

              // Grouped by circle, circles in name order. Built here rather
              // than in SQL because the roster must include people with NO row
              // this month, and a join on collections would drop exactly them.
              final byCircle = <String, List<Muawein>>{};
              for (final m in people) {
                (byCircle[m.circleName] ??= []).add(m);
              }
              final circleNames = byCircle.keys.toList()..sort();

              var grand = 0.0;
              for (final e in entries.values) {
                grand += e.amount;
              }

              return ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  for (final circle in circleNames) ...[
                    _CircleHeader(
                      name: circle,
                      total: byCircle[circle]!
                          .fold<double>(0, (t, m) => t + (entries[m.id]?.amount ?? 0)),
                    ),
                    for (final m in byCircle[circle]!)
                      _MuaweinRow(
                        muawein: m,
                        amount: entries[m.id]?.amount,
                        // ⚠️ Nulled in readOnly, not just guarded inside the
                        // handler. `_logOne` early-returns for a Nazim, so the
                        // row rendered as tappable and then did nothing at all
                        // — the same dead-affordance fund_tab and
                        // special_causes_tab were already fixed for.
                        onTap: (_busy || widget.readOnly)
                            ? null
                            : () => _logOne(m),
                        onLongPress: (_busy || widget.readOnly)
                            ? null
                            : () => _logMany(m),
                        // The year view. Hidden for the Nazim: it lives at an
                        // absolute `/finance/...` path their router guard
                        // refuses, so the button would bounce them home.
                        onHistory: widget.readOnly
                            ? null
                            : () => context
                                .go('${Routes.finance}/muawein/${m.id}'),
                      ),
                  ],
                  const Divider(height: spaceLarge),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: spaceScreen, vertical: spaceSmall),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text('GRAND TOTAL',
                              style: AppTextStyles.labelSmall),
                        ),
                        Text(pkr(grand),
                            style: AppTextStyles.numberMedium
                                .copyWith(color: colorAccent)),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: Text(
                      'Long-press a name to log several months at once.',
                      style: AppTextStyles.labelSmall,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _logOne(Muawein m) async {
    if (widget.readOnly) return;
    final existing = (ref.read(aanatForMonthProvider(_year, _month)).valueOrNull
            ?? const {})[m.id];

    final result = await showModalBottomSheet<({double amount, DateTime on, String? notes})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LogAanatSheet(
        muawein: m,
        month: _month,
        year: _year,
        initialAmount: existing?.amount,
        initialNotes: existing?.notes,
      ),
    );
    if (result == null || !mounted) return;

    await _guarded(() => ref.read(collectionActionsProvider.notifier).logAanat(
          muaweinId: m.id,
          year: _year,
          month: _month,
          amount: result.amount,
          collectedOn: result.on,
          notes: result.notes,
        ));
  }

  Future<void> _logMany(Muawein m) async {
    if (widget.readOnly) return;
    final result = await showModalBottomSheet<({Map<int, double> months, DateTime on})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BulkMonthsSheet(muawein: m, year: _year),
    );
    if (result == null || !mounted) return;

    await _guarded(
      () => ref.read(collectionActionsProvider.notifier).logAanatMonths(
            muaweinId: m.id,
            year: _year,
            amountByMonth: result.months,
            collectedOn: result.on,
          ),
      success: '${result.months.length} months recorded for ${m.name}.',
    );
  }

  /// Every write here can fail because the month is locked, which is not the
  /// user making a mistake — it deserves its own sentence.
  // AUDIT FIX [PASS 1]: Aanat is logged per person straight from the roster
  // row, with no confirm dialog between the tap and the write — the fastest
  // double-entry path in the app. Both _logOne and _logMany route through here.
  Future<void> _guarded(Future<void> Function() action, {String? success}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted || success == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isClosedMonthError(e)
            ? 'That month is closed. Ask the Nazim to reopen it.'
            : 'Could not save that entry.'),
        backgroundColor: colorRed,
      ));
    } finally {
      // Runs on the early `return` above too, so a successful silent write
      // does not leave the row disabled forever.
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _CircleHeader extends StatelessWidget {
  final String name;
  final double total;

  const _CircleHeader({required this.name, required this.total});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, spaceLarge, spaceScreen, spaceSmall),
        child: Row(
          children: [
            Expanded(
              child: Text(name.toUpperCase(),
                  style: AppTextStyles.labelSmall),
            ),
            Text(pkr(total), style: AppTextStyles.labelSmall),
          ],
        ),
      );
}

class _MuaweinRow extends StatelessWidget {
  final Muawein muawein;
  final double? amount;
  // AUDIT FIX [PASS 1]: nullable so the row goes inert while a write is in
  // flight — logging Aanat has no confirm step between tap and insert.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Their twelve-month record. Null hides the affordance entirely.
  final VoidCallback? onHistory;

  const _MuaweinRow({
    required this.muawein,
    required this.amount,
    required this.onTap,
    required this.onLongPress,
    this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    // Null means no row at all this month; 0 means someone explicitly recorded
    // nothing. Both read as unpaid, and neither is an error.
    final paid = (amount ?? 0) > 0;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          children: [
            Icon(
              paid ? Icons.check_circle : Icons.remove_circle_outline,
              size: 18,
              color: paid ? colorAccent : colorTextSecondary,
            ),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                muawein.name,
                style: AppTextStyles.bodyLarge.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            Text(
              paid ? pkr(amount) : '—',
              style: AppTextStyles.bodyLarge.copyWith(
                color: paid
                    ? Theme.of(context).colorScheme.onSurface
                    : colorTextSecondary,
              ),
            ),
            if (onHistory != null)
              IconButton(
                icon: const Icon(Icons.history_rounded, size: 18),
                tooltip: 'Payment history',
                visualDensity: VisualDensity.compact,
                // The row is already dense and this sits inside it, so the
                // 48pt default would push every muawein row taller and turn a
                // 28-name circle into two screenfuls.
                constraints:
                    const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                color: colorTextSecondary,
                onPressed: onHistory,
              ),
          ],
        ),
      ),
    );
  }
}

/// Log one month for one Muawein.
class _LogAanatSheet extends StatefulWidget {
  final Muawein muawein;
  final int month;
  final int year;
  final double? initialAmount;
  final String? initialNotes;

  const _LogAanatSheet({
    required this.muawein,
    required this.month,
    required this.year,
    this.initialAmount,
    this.initialNotes,
  });

  @override
  State<_LogAanatSheet> createState() => _LogAanatSheetState();
}

class _LogAanatSheetState extends State<_LogAanatSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: widget.initialAmount == null || widget.initialAmount == 0
          ? ''
          : widget.initialAmount!.toStringAsFixed(0));
  late final _notes = TextEditingController(text: widget.initialNotes ?? '');
  DateTime _on = DateTime.now();

  @override
  void dispose() {
    _amount.dispose();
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
            Text(widget.muawein.name, style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceMicro),
            Text(
              '${widget.muawein.circleName}  ·  '
              '${MonthChips.nameOf(widget.month)} ${widget.year}',
              style: AppTextStyles.labelSmall,
            ),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount'),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                // Zero is allowed and meaningful: it records that this month
                // was asked about and nothing came in, which is different from
                // never having been asked.
                if (n == null || n < 0) return 'Enter an amount, 0 or more';
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Collected on',
                  prefixIcon: Icon(Icons.calendar_today, size: 18),
                ),
                child: Text('${_on.day}/${_on.month}/${_on.year}'),
              ),
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _notes,
              // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Save',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                final notes = _notes.text.trim();
                Navigator.of(context).pop((
                  amount: double.parse(_amount.text.trim()),
                  on: _on,
                  notes: notes.isEmpty ? null : notes,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _on,
      firstDate: DateTime(widget.year - 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _on = picked);
  }
}

/// Log several months in one go — six months cleared in a single visit.
class _BulkMonthsSheet extends StatefulWidget {
  final Muawein muawein;
  final int year;

  const _BulkMonthsSheet({required this.muawein, required this.year});

  @override
  State<_BulkMonthsSheet> createState() => _BulkMonthsSheetState();
}

class _BulkMonthsSheetState extends State<_BulkMonthsSheet> {
  final _selected = <int>{};
  final _amount = TextEditingController();
  DateTime _on = DateTime.now();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final each = double.tryParse(_amount.text.trim()) ?? 0;

    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${widget.muawein.name} — multiple months',
              style: AppTextStyles.headlineLarge),
          const SizedBox(height: spaceMicro),
          Text(
            'Same amount for each month selected, in ${widget.year}.',
            style: AppTextStyles.labelSmall,
          ),
          const SizedBox(height: spaceLarge),

          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount per month'),
            onChanged: (_) => setState(() => _error = null),
          ),
          const SizedBox(height: spaceStandard),

          Wrap(
            spacing: spaceSmall,
            runSpacing: spaceSmall,
            children: [
              for (var m = 1; m <= 12; m++)
                FilterChip(
                  label: Text(MonthChips.nameOf(m)),
                  selected: _selected.contains(m),
                  onSelected: (on) => setState(() {
                    on ? _selected.add(m) : _selected.remove(m);
                    _error = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: spaceStandard),

          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Collected on',
                prefixIcon: Icon(Icons.calendar_today, size: 18),
              ),
              child: Text('${_on.day}/${_on.month}/${_on.year}'),
            ),
          ),

          if (_selected.isNotEmpty && each > 0) ...[
            const SizedBox(height: spaceStandard),
            Text(
              '${_selected.length} months × ${pkr(each)} = '
              '${pkr(each * _selected.length)}',
              style: AppTextStyles.bodyLarge.copyWith(color: colorAccent),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: spaceSmall),
            Text(_error!,
                style: AppTextStyles.bodyMedium.copyWith(color: colorRed)),
          ],

          const SizedBox(height: spaceLarge),
          PrimaryButton(
            label: 'Save months',
            onPressed: () {
              final amount = double.tryParse(_amount.text.trim());
              if (amount == null || amount <= 0) {
                setState(() => _error = 'Enter an amount above zero.');
                return;
              }
              if (_selected.isEmpty) {
                setState(() => _error = 'Pick at least one month.');
                return;
              }
              Navigator.of(context).pop((
                months: {for (final m in _selected) m: amount},
                on: _on,
              ));
            },
          ),
          const SizedBox(height: spaceSmall),
          const Text(
            'A month already recorded will be overwritten with this amount.',
            style: AppTextStyles.labelSmall,
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _on,
      firstDate: DateTime(widget.year - 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _on = picked);
  }
}
