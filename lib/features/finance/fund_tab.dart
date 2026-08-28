import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../providers/collection_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// Fund entries for one month.
///
/// A list, not a roster — unlike Aanat there is no fixed set of people to chase.
/// Whoever gives, gives, so there is nobody who can be "missing" and no dash to
/// show them with.
///
/// Description is prominent because it is what the entry is FOR: a fund line
/// with an amount and no reason is unauditable a year later.
class FundTab extends ConsumerStatefulWidget {
  /// Hides every write affordance. Used by the Nazim's read-only Finance
  /// overlay (BUILD_06), which reuses this tab rather than duplicating it —
  /// the Nazim reads the books, Finance keeps them.
  final bool readOnly;

  const FundTab({this.readOnly = false, super.key});

  @override
  ConsumerState<FundTab> createState() => _FundTabState();
}

class _FundTabState extends ConsumerState<FundTab> {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(fundForMonthProvider(_year, _month));
    final entries = entriesAsync.valueOrNull ?? const <FundEntry>[];
    final total = entries.fold<double>(0, (t, e) => t + e.amount);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: widget.readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: _busy ? null : () => _log(),
              icon: const Icon(Icons.add),
              label: const Text('Log Fund'),
            ),
      body: Column(
        children: [
          MonthChips(
            selected: _month,
            onSelected: (m) => setState(() => _month = m),
          ),
          if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: spaceScreen, vertical: spaceSmall),
              child: Row(
                children: [
                  Text('$_year', style: AppTextStyles.labelSmall),
                  const Spacer(),
                  Text('${MonthChips.nameOf(_month)} total: ${pkr(total)}',
                      style: AppTextStyles.labelSmall),
                ],
              ),
            ),
          Expanded(
            child: entriesAsync.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                  e, () => ref.invalidate(fundForMonthProvider(_year, _month))),
              data: (entries) {
                if (entries.isEmpty) {
                  // ⚠️ The FAB above is correctly hidden in readOnly, but this
                  // button was not — so the Nazim's read-only Fund tab showed a
                  // big "Log Fund" button whose handler early-returns on
                  // `readOnly`. Tapping it did nothing at all, which is the
                  // literal definition of a placeholder and exactly how it was
                  // reported. A disabled-looking control that silently no-ops is
                  // worse than no control: it reads as the app being broken
                  // rather than as the screen being read-only.
                  return EmptyState(
                    illustration: EmptyStateArt.donations,
                    title: 'Nothing logged for '
                        '${MonthChips.nameOf(_month)}',
                    subtitle: widget.readOnly
                        ? 'Finance has not recorded any Fund giving for this '
                            'month yet.'
                        : 'Fund is one-off giving — log each gift as it comes in.',
                    action: widget.readOnly
                        ? null
                        : SizedBox(
                            width: 220,
                            child: PrimaryButton(
                              label: 'Log Fund',
                              icon: Icons.add,
                              onPressed: _busy ? null : _log,
                            ),
                          ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return Dismissible(
                      key: ValueKey(e.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        color: colorRed,
                        padding: const EdgeInsets.only(right: spaceScreen),
                        child: const Icon(Icons.delete, color: colorWhite),
                      ),
                      confirmDismiss: (_) => _confirmDelete(e),
                      onDismissed: (_) => _delete(e),
                      child: _FundRow(entry: e, onTap: () => _log(existing: e)),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(FundEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text(
          '${pkr(e.amount)} from ${e.donorName}. This cannot be undone.',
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

  Future<void> _delete(FundEntry e) => _guarded(() => ref
      .read(collectionActionsProvider.notifier)
      .deleteFund(e.id, e.year, e.month));

  Future<void> _log({FundEntry? existing}) async {
    if (widget.readOnly) return;
    final result = await showModalBottomSheet<_FundDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FundSheet(
        year: _year,
        month: _month,
        existing: existing,
      ),
    );
    if (result == null || !mounted) return;

    final actions = ref.read(collectionActionsProvider.notifier);
    await _guarded(() async {
      if (existing == null) {
        await actions.logFund(
          donorName: result.donorName,
          year: _year,
          month: result.month,
          amount: result.amount,
          description: result.description,
          collectedOn: result.on,
          notes: result.notes,
        );
      } else {
        await actions.updateFund(existing.id, _year, existing.month, {
          'donor_name': result.donorName,
          'month': result.month,
          'amount': result.amount,
          'description': result.description,
          'collected_on': result.on.toIso8601String().split('T').first,
          'notes': result.notes,
        });
        // Moving an entry to a different month empties the old one too.
        if (result.month != existing.month) {
          ref.invalidate(fundForMonthProvider(_year, result.month));
        }
      }
    });
  }

  // AUDIT FIX [PASS 1]: the sheet pops before the write starts, so the Log
  // button was live again while the row was still in flight — a second tap
  // logged a second fund entry. Delete routes through here too.
  Future<void> _guarded(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isClosedMonthError(e)
            ? 'That month is closed. Ask the Nazim to reopen it.'
            : 'Could not save that entry.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _FundRow extends StatelessWidget {
  final FundEntry entry;
  final VoidCallback onTap;

  const _FundRow({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Description leads, not the donor: what the money was for is
                  // the line someone reads back a year later.
                  Text(
                    entry.description?.isNotEmpty == true
                        ? entry.description!
                        : entry.donorName,
                    style: AppTextStyles.bodyLarge.copyWith(color: onSurface),
                  ),
                  Text(
                    '${entry.donorName}  ·  ${entry.collectedOn.day}/'
                    '${entry.collectedOn.month}/${entry.collectedOn.year}',
                    style: AppTextStyles.labelSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: spaceMedium),
            Text(pkr(entry.amount),
                style: AppTextStyles.bodyLarge
                    .copyWith(color: colorInflow, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _FundDraft {
  final String donorName;
  final int month;
  final double amount;
  final String? description;
  final DateTime on;
  final String? notes;

  const _FundDraft({
    required this.donorName,
    required this.month,
    required this.amount,
    this.description,
    required this.on,
    this.notes,
  });
}

class _FundSheet extends StatefulWidget {
  final int year;
  final int month;
  final FundEntry? existing;

  const _FundSheet({required this.year, required this.month, this.existing});

  @override
  State<_FundSheet> createState() => _FundSheetState();
}

class _FundSheetState extends State<_FundSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _donor =
      TextEditingController(text: widget.existing?.donorName ?? '');
  late final _amount = TextEditingController(
      text: widget.existing?.amount.toStringAsFixed(0) ?? '');
  late final _description =
      TextEditingController(text: widget.existing?.description ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late int _month = widget.existing?.month ?? widget.month;
  late DateTime _on = widget.existing?.collectedOn ?? DateTime.now();

  @override
  void dispose() {
    _donor.dispose();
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.existing == null ? 'Log Fund' : 'Edit entry',
                  style: AppTextStyles.headlineLarge),
              const SizedBox(height: spaceLarge),

              TextFormField(
                controller: _donor,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Donor name'),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Who gave it?' : null,
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount'),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'Enter an amount above zero';
                  return null;
                },
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  helperText: 'What the money is for',
                ),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Say what it is for' : null,
              ),
              const SizedBox(height: spaceStandard),

              DropdownButtonFormField<int>(
                initialValue: _month,
                decoration: const InputDecoration(labelText: 'Month'),
                items: [
                  for (var m = 1; m <= 12; m++)
                    DropdownMenuItem(value: m, child: Text(MonthChips.nameOf(m))),
                ],
                onChanged: (v) => setState(() => _month = v ?? _month),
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
                  Navigator.of(context).pop(_FundDraft(
                    donorName: _donor.text.trim(),
                    month: _month,
                    amount: double.parse(_amount.text.trim()),
                    description: _description.text.trim(),
                    on: _on,
                    notes: notes.isEmpty ? null : notes,
                  ));
                },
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
      initialDate: _on,
      firstDate: DateTime(widget.year - 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _on = picked);
  }
}
