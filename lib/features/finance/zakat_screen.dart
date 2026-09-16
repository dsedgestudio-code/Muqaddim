import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import 'money_write_guard.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../core/money.dart';
import '../../providers/zakat_provider.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// Zakat in and Zakat out.
///
/// ⚠️ THIS IS THE ONE LEDGER THAT MUST REACH ZERO. Zakat received is held on
/// behalf of its recipients; every rupee has to reach Markaz. So "outstanding"
/// here is a DEBT, not a surplus, and the warning card cannot be dismissed
/// while it stands. A branch reading its Zakat balance as available money is
/// exactly the failure this screen exists to prevent.
class ZakatScreen extends ConsumerStatefulWidget {
  const ZakatScreen({super.key});

  @override
  ConsumerState<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends ConsumerState<ZakatScreen>
    with MoneyWriteGuard {
  late int _year = DateTime.now().year;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(zakatForYearProvider(_year));
    final balance = ref.watch(zakatBalanceProvider(_year)).valueOrNull;
    final entries = entriesAsync.valueOrNull ?? const <ZakatEntry>[];

    return Scaffold(
      appBar: AppHeader(
        title: 'Zakat',
        actions: [
          CsvExportButton(
            hasData: entries.isNotEmpty,
            isLoading: _exporting,
            onExport: () => _export(entries),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isBusy ? null : _log,
        icon: const Icon(Icons.add),
        label: const Text('Log Zakat'),
      ),
      body: entriesAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(zakatForYearProvider(_year))),
        data: (entries) {
          final received = entries.where((e) => e.isReceived).toList();
          final submitted = entries.where((e) => !e.isReceived).toList();

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              YearStepper(year: _year, onChanged: (y) => setState(() => _year = y)),

              if (balance != null) _BalanceCard(balance: balance),

              SectionHeader(title: 'Received  ·  ${received.length}'),
              if (received.isEmpty)
                const _Empty('No Zakat received this year.')
              else
                for (final e in received)
                  _ZakatRow(
                    entry: e,
                    year: _year,
                    onDelete: () => _delete(e),
                  ),

              SectionHeader(title: 'Submitted to Markaz  ·  ${submitted.length}'),
              if (submitted.isEmpty)
                const _Empty('Nothing sent on yet.')
              else
                for (final e in submitted)
                  _ZakatRow(
                    entry: e,
                    year: _year,
                    onDelete: () => _delete(e),
                  ),

              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(spaceScreen),
                  child: EmptyState(
                    illustration: EmptyStateArt.donations,
                    title: 'No Zakat recorded',
                    subtitle:
                        'Log what comes in and what goes on to Markaz. The two '
                        'have to match by the end of the year.',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _log() async {
    final result =
        await showModalBottomSheet<({String type, String who, double amount, DateTime on, String? notes})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      // BUILD_18 item 18 — the names already on this year's ledger, so a
      // regular donor is picked rather than retyped (and spelled the same way
      // twice, which is what makes the ledger groupable at all).
      builder: (_) => _ZakatSheet(knownNames: _knownNames()),
    );
    if (result == null || !mounted) return;

    await guardedWrite(() => ref.read(zakatActionsProvider.notifier).logZakat(
          type: result.type,
          donorOrPayee: result.who,
          amount: result.amount,
          date: result.on,
          notes: result.notes,
        ));
  }

  /// Names already on this year's ledger, newest first and de-duplicated.
  ///
  /// Newest first because the person most likely to be logged again is the one
  /// logged most recently, and the suggestion list is short by design.
  List<String> _knownNames() {
    final entries =
        ref.read(zakatForYearProvider(_year)).valueOrNull ?? const [];
    final seen = <String>{};
    return [
      for (final e in entries)
        if (e.donorOrPayee.trim().isNotEmpty &&
            seen.add(e.donorOrPayee.trim().toLowerCase()))
          e.donorOrPayee.trim(),
    ];
  }

  Future<void> _delete(ZakatEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text(
          '${pkr(e.amount)} ${e.isReceived ? "from" : "to"} ${e.donorOrPayee}.\n\n'
          'Deleting a received entry changes what the branch owes to Markaz.',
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
    if (ok != true || !mounted) return;

    await guardedWrite(
        () => ref.read(zakatActionsProvider.notifier).deleteZakat(e.id, _year));
  }

  // AUDIT FIX [PASS 1]: the sheet pops before the write starts, so the FAB was
  // live again while the row was still in flight and nothing on screen said so
  // — a second tap logged a second Zakat entry. Every money write on this
  // screen routes through here.

  Future<void> _export(List<ZakatEntry> entries) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('zakat-$_year'),
        shareText: 'Zakat — $_year',
        rows: [
          const ['Type', 'Donor/Payee', 'Amount', 'Date', 'Notes'],
          for (final e in entries)
            [
              e.isReceived ? 'Received' : 'Submitted',
              e.donorOrPayee,
              e.amount,
              csvDate(e.transactionDate),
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

class _BalanceCard extends StatelessWidget {
  final ZakatBalance balance;
  const _BalanceCard({required this.balance});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final settled = !balance.hasOutstanding;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceSmall, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: settled ? Theme.of(context).cardTheme.color : colorRed,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: settled ? Theme.of(context).dividerColor : colorRed),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _row(context, 'Zakat received', pkr(balance.received),
                settled ? onSurface : context.onHeader),
            _row(context, 'Zakat submitted', pkr(balance.submitted),
                settled ? onSurface : context.onHeader),
            const Divider(height: spaceLarge),
            _row(
              context,
              'Outstanding',
              settled ? '${pkr(0)}  ✓' : pkr(balance.outstanding),
              settled ? context.highlight : context.onHeader,
              bold: true,
            ),
            if (!settled) ...[
              const SizedBox(height: spaceSmall),
              Text(
                '${pkr(balance.outstanding)} of Zakat has been received and not '
                'yet sent to Markaz. This is money held for others — it is not '
                'part of the branch balance.',
                style: AppTextStyles.bodyMedium.copyWith(color: context.onHeader),
              ),
            ],
            if (balance.isOverSubmitted) ...[
              const SizedBox(height: spaceSmall),
              Text(
                '${pkr(balance.overSubmitted)} more was sent than received — '
                'branch funds went to Markaz as Zakat.',
                style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value, Color colour,
          {bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: spaceMicro),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: AppTextStyles.bodyMedium.copyWith(
                      color: colour == context.onHeader ? context.onHeader : null)),
            ),
            Text(value,
                style: (bold
                        ? AppTextStyles.numberMedium
                        : AppTextStyles.bodyLarge)
                    .copyWith(color: colour)),
          ],
        ),
      );
}

class _ZakatRow extends StatelessWidget {
  final ZakatEntry entry;
  final int year;
  final VoidCallback onDelete;

  const _ZakatRow({
    required this.entry,
    required this.year,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        color: colorRed,
        padding: const EdgeInsets.only(right: spaceScreen),
        child: Icon(Icons.delete, color: context.onHeader),
      ),
      confirmDismiss: (_) async {
        onDelete();
        // Never dismissed optimistically: the confirm dialog and the write both
        // live in onDelete, and the list rebuilds from the provider.
        return false;
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.donorOrPayee,
                      style: AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                  Text(
                    '${entry.transactionDate.day}/${entry.transactionDate.month}/'
                    '${entry.transactionDate.year}',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
                ],
              ),
            ),
            Text(
              pkr(entry.amount),
              style: AppTextStyles.bodyLarge.copyWith(
                color: entry.isReceived ? colorInflow : colorOutflow,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
        child: Text(text, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
      );
}

class _ZakatSheet extends StatefulWidget {
  /// Every name already used this year, newest first.
  final List<String> knownNames;

  const _ZakatSheet({required this.knownNames});

  @override
  State<_ZakatSheet> createState() => _ZakatSheetState();
}

class _ZakatSheetState extends State<_ZakatSheet> {
  final _formKey = GlobalKey<FormState>();
  final _who = TextEditingController();
  final _whoFocus = FocusNode();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  String _type = 'received';
  DateTime _on = DateTime.now();

  @override
  void dispose() {
    _who.dispose();
    _whoFocus.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final received = _type == 'received';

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
            const Text('Log Zakat', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceLarge),

            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'received', label: Text('Received')),
                ButtonSegment(value: 'submitted', label: Text('Submitted')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: spaceStandard),

            // ⚠️ SUGGESTS, NEVER CONSTRAINS. BUILD_18 item 18.
            //
            // Zakat arrives from people who are not on any roster — a
            // neighbour, a visitor, somebody's employer — so this cannot be a
            // picker. It is a free-text field that offers what has been typed
            // before, and a name that matches nothing is simply added, which is
            // the ordinary case and must stay frictionless.
            //
            // What it buys: the same donor spelled the same way twice. A ledger
            // holding "Abdul Rahman" and "Abdul Rehman" cannot be grouped or
            // searched, and nothing in the app would ever flag it.
            //
            // `RawAutocomplete` rather than `Autocomplete` so the existing
            // controller and validator survive — `Autocomplete` builds its own
            // field and would take both away.
            RawAutocomplete<String>(
              textEditingController: _who,
              focusNode: _whoFocus,
              optionsBuilder: (value) {
                final q = value.text.trim().toLowerCase();
                if (q.isEmpty) return const Iterable<String>.empty();
                return widget.knownNames.where(
                  (n) => n.toLowerCase().contains(q) && n.toLowerCase() != q,
                );
              },
              fieldViewBuilder: (context, controller, focusNode, onSubmit) =>
                  TextFormField(
                controller: controller,
                focusNode: focusNode,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                // The label changes with the direction — "Donor" for money in,
                // "Payee" for money out. One field, two meanings, said plainly.
                decoration: InputDecoration(
                  labelText: received ? 'Donor name' : 'Paid to',
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? (received ? 'Who gave it?' : 'Who was it paid to?')
                    : null,
              ),
              optionsViewBuilder: (context, onSelected, options) => Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(radiusSmall),
                  color: context.cardSurface,
                  child: ConstrainedBox(
                    // Bounded, or a long history covers the amount field it is
                    // meant to help somebody reach.
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final o in options)
                          ListTile(
                            dense: true,
                            title: Text(o,
                                style: AppTextStyles.bodyMedium
                                    .copyWith(color: context.textPrimary)),
                            onTap: () => onSelected(o),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount'),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null || n <= 0) return 'Enter an amount above zero';
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),

            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _on,
                  firstDate: DateTime(DateTime.now().year - 2),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _on = picked);
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date',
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
                  type: _type,
                  who: _who.text.trim(),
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
}
