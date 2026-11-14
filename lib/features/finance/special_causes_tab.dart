import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/csv_export.dart';
import '../../core/money.dart';
import '../../providers/auth_provider.dart';
import '../../providers/collection_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// One card per active cause, expandable to its own ledger.
///
/// ⚠️ RING-FENCED. A special cause is money held FOR someone — a Palestine
/// appeal is not the branch's income and must never move the branch's balance.
/// That is why these totals are absent from `carry_forward_balance` and from
/// the summary's inflow, appear on the dashboard only as greyed lines, and
/// export separately here.
///
/// Causes are created by the NAZIM (`special_causes_write` checks `is_nazim()`),
/// so the creation affordance is shown when the user is Nazim. Finance logs
/// donations against causes that already exist.
class SpecialCausesTab extends ConsumerStatefulWidget {
  /// Hides donation write affordance. Used by the Nazim's read-only Finance
  /// overlay (BUILD_06), which reuses this tab rather than duplicating it —
  /// the Nazim reads the books, Finance keeps them.
  final bool readOnly;

  const SpecialCausesTab({this.readOnly = false, super.key});

  @override
  ConsumerState<SpecialCausesTab> createState() => _SpecialCausesTabState();
}

class _SpecialCausesTabState extends ConsumerState<SpecialCausesTab> {
  String? _expandedId;

  Future<void> _openCreateCauseSheet() async {
    final result =
        await showModalBottomSheet<({String name, String? description})>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _CreateSpecialCauseSheet(),
    );
    if (result == null || !mounted) return;

    try {
      await ref.read(collectionActionsProvider.notifier).createSpecialCause(
            name: result.name,
            description: result.description,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Special cause "${result.name}" created.'),
      ));
    } catch (e) {
      if (!mounted) return;
      final isDuplicate = e.toString().contains('23505') ||
          e.toString().toLowerCase().contains('unique');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isDuplicate
            ? 'A special cause with this name already exists.'
            : 'Could not create special cause.'),
        backgroundColor: colorRed,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final causesAsync = ref.watch(specialCauseTotalsProvider);
    final isNazim = ref.watch(currentProfileProvider).valueOrNull?.isNazim ?? false;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isNazim
          ? FloatingActionButton.extended(
              onPressed: _openCreateCauseSheet,
              icon: const Icon(Icons.add),
              label: const Text('New Cause'),
            )
          : null,
      body: causesAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(specialCauseTotalsProvider)),
        data: (causes) {
          if (causes.isEmpty) {
            return EmptyState(
              illustration: EmptyStateArt.donations,
              title: 'No special causes',
              subtitle:
                  'The Nazim creates a cause — a Palestine appeal, a relief '
                  'fund — and donations against it are logged here.',
              action: isNazim
                  ? PrimaryButton(
                      label: 'Create Special Cause',
                      icon: Icons.add,
                      onPressed: _openCreateCauseSheet,
                    )
                  : null,
            );
          }

          return ListView(
            padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceScreen, 0, spaceScreen, spaceSmall),
                child: Text(
                  'Held separately. These totals are not part of the branch '
                  'balance.',
                  style:
                      AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                ),
              ),
              for (final c in causes)
                _CauseCard(
                  cause: c,
                  readOnly: widget.readOnly,
                  expanded: _expandedId == c.id,
                  onToggle: () => setState(
                      () => _expandedId = _expandedId == c.id ? null : c.id),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CauseCard extends ConsumerStatefulWidget {
  final SpecialCauseTotal cause;
  final bool expanded;
  final VoidCallback onToggle;
  final bool readOnly;

  const _CauseCard({
    required this.cause,
    required this.expanded,
    required this.onToggle,
    this.readOnly = false,
  });

  @override
  ConsumerState<_CauseCard> createState() => _CauseCardState();
}

class _CauseCardState extends ConsumerState<_CauseCard> {
  bool _exporting = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.cause;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    // Only fetched once the card is open — a dozen causes would otherwise be a
    // dozen queries for lists nobody has looked at.
    final entries = widget.expanded
        ? (ref.watch(causeEntriesProvider(c.id)).valueOrNull ?? const [])
        : const <CauseEntry>[];

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: widget.onToggle,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(spaceStandard),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name,
                              style: AppTextStyles.headlineMedium
                                  .copyWith(color: context.textPrimary)),
                          const SizedBox(height: spaceMicro),
                          Text(pkr(c.total),
                              style: AppTextStyles.numberMedium
                                  .copyWith(color: context.highlight)),
                        ],
                      ),
                    ),
                    Icon(widget.expanded ? Icons.expand_less : Icons.expand_more,
                        color: context.textSecondary),
                  ],
                ),
              ),
            ),

            if (widget.expanded) ...[
              const Divider(height: 1),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(spaceStandard),
                  child: Text('Nothing collected for this cause yet.',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                )
              else
                for (final e in entries)
                  // ⚠️ NOT swipeable in readOnly. `_deleteDismissed` guards
                  // with an early return — but `Dismissible` has ALREADY taken
                  // the row off screen by the time that runs, and returning
                  // without re-fetching left the Nazim looking at a ledger with
                  // a donation missing from it that was still in the database.
                  // The guard has to be on the gesture, not after it.
                  _MaybeDismissible(
                    enabled: !widget.readOnly,
                    entryKey: ValueKey(e.id),
                    confirmDismiss: (_) => _confirmDelete(e),
                    onDismissed: (_) => _deleteDismissed(e, c.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: spaceStandard, vertical: spaceMedium),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.donorName,
                                    style: AppTextStyles.bodyLarge
                                        .copyWith(color: onSurface)),
                                Text(
                                  '${e.collectedOn.day}/${e.collectedOn.month}/'
                                  '${e.collectedOn.year}',
                                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Text(pkr(e.amount),
                              style: AppTextStyles.bodyLarge
                                  .copyWith(color: colorInflow)),
                        ],
                      ),
                    ),
                  ),

              Padding(
                padding: const EdgeInsets.all(spaceStandard),
                child: Row(
                  children: [
                    // Same fix as fund_tab: `_log` early-returns on readOnly,
                    // so in the Nazim's overlay this was a full-width button
                    // that did nothing when tapped. Export stays — reading the
                    // books is exactly what the read-only view is for.
                    if (!widget.readOnly)
                      Expanded(
                        child: PrimaryButton(
                          label: 'Log Donation',
                          icon: Icons.add,
                          onPressed: _busy ? null : _log,
                        ),
                      ),
                    if (!widget.readOnly) const SizedBox(width: spaceSmall),
                    IconButton(
                      icon: _exporting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_outlined),
                      tooltip: entries.isEmpty
                          ? 'Nothing to export'
                          : 'Export this cause',
                      onPressed:
                          entries.isEmpty || _exporting ? null : () => _export(entries),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(CauseEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this donation?'),
        content: Text('${pkr(e.amount)} from ${e.donorName}.'),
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

  /// AUDIT FIX [PASS 4]: this was fire-and-forget — the row was swiped off the
  /// list and the delete was launched with nothing awaiting it. A failure
  /// (closed month, no signal, RLS) threw into the void: the donation stayed in
  /// the database while the screen showed it gone, and the totals silently
  /// disagreed with the ledger until the next refresh put the row back.
  Future<void> _deleteDismissed(CauseEntry e, String causeId) async {
    if (widget.readOnly) return;
    try {
      await ref
          .read(collectionActionsProvider.notifier)
          .deleteCauseDonation(e.id, causeId);
    } catch (_) {
      if (!mounted) return;
      // Put the row back on screen — Dismissible has already removed it, and
      // leaving it gone would be the lie this fix exists to stop telling.
      ref.invalidate(causeEntriesProvider(causeId));
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not delete that donation. It is still recorded.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _log() async {
    if (widget.readOnly) return;
    final result =
        await showModalBottomSheet<({String donor, double amount, DateTime on, String? notes})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _CauseDonationSheet(causeName: widget.cause.name),
    );
    if (result == null || !mounted) return;

    // AUDIT FIX [PASS 1]: the sheet pops before the write starts, so the Log
    // button was live again while the donation was still in flight — a second
    // tap logged the same donation twice against the cause.
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(collectionActionsProvider.notifier).logCauseDonation(
            causeId: widget.cause.id,
            donorName: result.donor,
            amount: result.amount,
            collectedOn: result.on,
            notes: result.notes,
          );
      ref.invalidate(specialCauseTotalsProvider);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not log that donation.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(List<CauseEntry> entries) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('cause-${widget.cause.name}'),
        shareText: '${widget.cause.name} — donations',
        rows: [
          const ['Cause', 'Donor', 'Amount', 'Date', 'Notes'],
          for (final e in entries)
            [
              widget.cause.name,
              e.donorName,
              e.amount,
              csvDate(e.collectedOn),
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

class _CauseDonationSheet extends StatefulWidget {
  final String causeName;
  const _CauseDonationSheet({required this.causeName});

  @override
  State<_CauseDonationSheet> createState() => _CauseDonationSheetState();
}

class _CauseDonationSheetState extends State<_CauseDonationSheet> {
  final _formKey = GlobalKey<FormState>();
  final _donor = TextEditingController();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  DateTime _on = DateTime.now();

  @override
  void dispose() {
    _donor.dispose();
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
            Text(widget.causeName, style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceMicro),
            Text('Held separately from the branch balance.',
                style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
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
                  donor: _donor.text.trim(),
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

/// A row that is swipe-to-delete only when the viewer may delete.
///
/// Wrapping in `Dismissible` unconditionally and guarding in the callback does
/// not work: the widget removes the row from the list before the callback runs,
/// so a guard that returns early leaves the screen showing a ledger that no
/// longer matches the database. The gesture itself has to be absent.
class _MaybeDismissible extends StatelessWidget {
  final bool enabled;
  final Key entryKey;
  final ConfirmDismissCallback confirmDismiss;
  final DismissDirectionCallback onDismissed;
  final Widget child;

  const _MaybeDismissible({
    required this.enabled,
    required this.entryKey,
    required this.confirmDismiss,
    required this.onDismissed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    return Dismissible(
      key: entryKey,
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        color: colorRed,
        padding: const EdgeInsets.only(right: spaceStandard),
        child: Icon(Icons.delete, color: context.onHeader),
      ),
      confirmDismiss: confirmDismiss,
      onDismissed: onDismissed,
      child: child,
    );
  }
}

class _CreateSpecialCauseSheet extends StatefulWidget {
  const _CreateSpecialCauseSheet();

  @override
  State<_CreateSpecialCauseSheet> createState() => _CreateSpecialCauseSheetState();
}

class _CreateSpecialCauseSheetState extends State<_CreateSpecialCauseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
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
            const Text('New Special Cause', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceMicro),
            Text(
              'Created by the Nazim. Ring-fenced and tracked separately from branch funds.',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Cause name',
                hintText: 'e.g. Palestine Relief Fund',
              ),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Enter a cause name' : null,
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _description,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 300,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'Brief note on what this collection is for',
              ),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Create Cause',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                final desc = _description.text.trim();
                Navigator.of(context).pop((
                  name: _name.text.trim(),
                  description: desc.isEmpty ? null : desc,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}

