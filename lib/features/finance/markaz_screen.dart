import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../core/money.dart';
import '../../providers/collection_provider.dart' show isClosedMonthError;
import '../../providers/zakat_provider.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// Everything ever sent to Markaz.
///
/// The whole history, not just this year. "Permanent, never deleted. One tap
/// proof of any submission" — the value of this screen is that it is complete,
/// so it loads complete and groups by year for reading rather than filtering
/// the past away.
class MarkazScreen extends ConsumerStatefulWidget {
  const MarkazScreen({super.key});

  @override
  ConsumerState<MarkazScreen> createState() => _MarkazScreenState();
}

class _MarkazScreenState extends ConsumerState<MarkazScreen> {
  bool _exporting = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(markazSubmissionsProvider);
    final all = async.valueOrNull ?? const <MarkazEntry>[];

    final thisYear = DateTime.now().year;
    final yearTotal = all
        .where((e) => e.year == thisYear)
        .fold<double>(0, (t, e) => t + e.amount);
    final allTime = all.fold<double>(0, (t, e) => t + e.amount);

    // Grouped by year, newest first — the query already orders by year then
    // month descending, so insertion order is the display order.
    final byYear = <int, List<MarkazEntry>>{};
    for (final e in all) {
      (byYear[e.year] ??= []).add(e);
    }

    return Scaffold(
      appBar: AppHeader(
        title: 'Markaz',
        actions: [
          CsvExportButton(
            hasData: all.isNotEmpty,
            isLoading: _exporting,
            onExport: () => _export(all),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _log,
        icon: const Icon(Icons.add),
        label: const Text('Log Submission'),
      ),
      body: async.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(markazSubmissionsProvider)),
        data: (all) {
          if (all.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.donations,
              title: 'Nothing sent yet',
              subtitle:
                  'Log each Markaz submission as it is made. This list is the '
                  'branch\'s permanent record of them.',
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceScreen, spaceStandard, spaceScreen, 0),
                child: Container(
                  padding: const EdgeInsets.all(spaceStandard),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('Submitted in $thisYear',
                                style: AppTextStyles.bodyMedium),
                          ),
                          Text(pkr(yearTotal),
                              style: AppTextStyles.numberMedium
                                  .copyWith(color: colorPrimary)),
                        ],
                      ),
                      const Divider(height: spaceLarge),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Total ever submitted',
                                style: AppTextStyles.bodyMedium),
                          ),
                          Text(pkr(allTime),
                              style: AppTextStyles.bodyLarge
                                  .copyWith(color: colorAccent)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              for (final year in byYear.keys) ...[
                SectionHeader(title: '$year'),
                for (final e in byYear[year]!)
                  Dismissible(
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
                    child: _MarkazRow(entry: e),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<bool> _confirmDelete(MarkazEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this submission?'),
        content: Text(
          '${pkr(e.amount)} for ${MonthChips.nameOf(e.month)} ${e.year}.\n\n'
          'This list is the branch\'s proof that the submission was made. '
          'Delete only if it was recorded in error.',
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

  Future<void> _delete(MarkazEntry e) =>
      _guarded(() => ref.read(zakatActionsProvider.notifier).deleteMarkaz(e.id));

  Future<void> _log() async {
    final result =
        await showModalBottomSheet<({int year, int month, double amount, DateTime on, String? description})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _MarkazSheet(),
    );
    if (result == null || !mounted) return;

    await _guarded(() => ref.read(zakatActionsProvider.notifier).logMarkaz(
          year: result.year,
          month: result.month,
          amount: result.amount,
          date: result.on,
          description: result.description,
        ));
  }

  // AUDIT FIX [PASS 1]: the sheet pops before the write starts, so the FAB was
  // live again while the submission was still in flight — a second tap sent a
  // second Markaz submission.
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

  Future<void> _export(List<MarkazEntry> entries) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('markaz'),
        shareText: 'Markaz submissions',
        rows: [
          const ['Year', 'Month', 'Amount', 'Date', 'Description'],
          for (final e in entries)
            [
              e.year,
              MonthChips.nameOf(e.month),
              e.amount,
              csvDate(e.submittedOn),
              e.description ?? '',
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

class _MarkazRow extends StatelessWidget {
  final MarkazEntry entry;
  const _MarkazRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMedium),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(MonthChips.nameOf(entry.month),
                    style: AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                Text(
                  [
                    'Sent ${entry.submittedOn.day}/${entry.submittedOn.month}/'
                        '${entry.submittedOn.year}',
                    if (entry.description?.isNotEmpty == true)
                      entry.description!,
                  ].join('  ·  '),
                  style: AppTextStyles.labelSmall,
                ),
              ],
            ),
          ),
          Text(pkr(entry.amount),
              style: AppTextStyles.bodyLarge.copyWith(
                  color: colorOutflow, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _MarkazSheet extends StatefulWidget {
  const _MarkazSheet();

  @override
  State<_MarkazSheet> createState() => _MarkazSheetState();
}

class _MarkazSheetState extends State<_MarkazSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  late int _month = DateTime.now().month;
  late int _year = DateTime.now().year;
  DateTime _on = DateTime.now();

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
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
            const Text('Log submission', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceLarge),

            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount'),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null || n <= 0) return 'Enter an amount above zero';
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _month,
                    decoration: const InputDecoration(labelText: 'For month'),
                    items: [
                      for (var m = 1; m <= 12; m++)
                        DropdownMenuItem(
                            value: m, child: Text(MonthChips.nameOf(m))),
                    ],
                    onChanged: (v) => setState(() => _month = v ?? _month),
                  ),
                ),
                const SizedBox(width: spaceStandard),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _year,
                    decoration: const InputDecoration(labelText: 'Year'),
                    items: [
                      for (var y = DateTime.now().year - 2;
                          y <= DateTime.now().year;
                          y++)
                        DropdownMenuItem(value: y, child: Text('$y')),
                    ],
                    onChanged: (v) => setState(() => _year = v ?? _year),
                  ),
                ),
              ],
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
                  labelText: 'Sent on',
                  prefixIcon: Icon(Icons.calendar_today, size: 18),
                ),
                child: Text('${_on.day}/${_on.month}/${_on.year}'),
              ),
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _description,
              // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
              maxLength: 500,
              decoration:
                  const InputDecoration(labelText: 'Description (optional)'),
            ),
            const SizedBox(height: spaceLarge),

            PrimaryButton(
              label: 'Save',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                final d = _description.text.trim();
                Navigator.of(context).pop((
                  year: _year,
                  month: _month,
                  amount: double.parse(_amount.text.trim()),
                  on: _on,
                  description: d.isEmpty ? null : d,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}
