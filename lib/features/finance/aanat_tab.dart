import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import 'money_write_guard.dart';
import '../../core/money.dart';
import '../../providers/collection_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../core/plural.dart';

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
/// The roster grouped by circle — SUGGESTIONS 3D-3.
///
/// ⚠️ GROUPED IN DART, NOT IN SQL, AND THAT IS THE POINT OF THE SCREEN. The
/// roster must include every Muawein INCLUDING the ones with no row this month
/// — a name with a dash beside it is the reason this tab exists — and a join
/// against `aanat_collection` would drop exactly those people.
///
/// A plain function rather than the provider the section proposes: this is a
/// loop over a roster of tens, so the "stops recomputing on rebuild" argument
/// buys nothing measurable, while a family provider would add a generated file
/// and a layer of indirection. What the section actually wanted was for the
/// arithmetic to be testable, and a pure function is that without the
/// machinery.
Map<String, List<Muawein>> groupMuawineenByCircle(List<Muawein> people) {
  final byCircle = <String, List<Muawein>>{};
  for (final m in people) {
    (byCircle[m.circleName] ??= []).add(m);
  }
  return byCircle;
}

/// What was collected this month, across every circle.
///
/// Sums the ENTRIES, not the roster: somebody with no row contributes nothing,
/// and a zero row is a real record meaning "asked, nothing came in" rather than
/// an absence. Those are different facts and only one of them is money.
double aanatGrandTotal(Map<String, AanatEntry> entries) {
  var total = 0.0;
  for (final e in entries.values) {
    total += e.amount;
  }
  return total;
}

class AanatTab extends ConsumerStatefulWidget {
  /// Hides every write affordance. Used by the Nazim's read-only Finance
  /// overlay (BUILD_06), which reuses this tab rather than duplicating it —
  /// the Nazim reads the books, Finance keeps them.
  final bool readOnly;

  const AanatTab({this.readOnly = false, super.key});

  @override
  ConsumerState<AanatTab> createState() => _AanatTabState();
}

class _AanatTabState extends ConsumerState<AanatTab>
    with MoneyWriteGuard {
  final int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final peopleAsync = ref.watch(muawineenProvider);
    final entriesAsync = ref.watch(aanatForMonthProvider(_year, _month));

    // ⚠️ THIS TAB IS RENDERED FOR TWO DIFFERENT ROLES.
    //
    // The Finance Rufqa sees it at `/finance/collection`, where they own the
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
    // `readOnly` is the signal the screen already had for exactly this — the
    // Nazim overlay constructs these tabs with `readOnly: true`. Using it here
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
              Text('$_year', style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
              const Spacer(),
              if (canManage)
                TextButton.icon(
                  onPressed: () =>
                      context.push('${Routes.finance}/collection/muawineen'),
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
                                .push('${Routes.finance}/collection/muawineen'),
                          ),
                        )
                      : null,
                );
              }

              final filteredPeople = _search.isEmpty
                  ? people
                  : people.where((m) {
                      final q = _search.toLowerCase();
                      return m.name.toLowerCase().contains(q) ||
                          m.circleName.toLowerCase().contains(q);
                    }).toList();

              final entries = entriesAsync.valueOrNull ?? const {};
              final byCircle = groupMuawineenByCircle(filteredPeople);
              final circleNames = byCircle.keys.toList()..sort();
              final grand = aanatGrandTotal(entries);

              return ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  if (people.length > 5)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          spaceScreen, 0, spaceScreen, spaceSmall),
                      child: TextField(
                        onChanged: (v) => setState(() => _search = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'Search muawineen (${people.length})...',
                          prefixIcon:
                              const Icon(Icons.search_rounded, size: 20),
                          isDense: true,
                          filled: true,
                          fillColor: context.cardSurface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: context.hairline),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: context.hairline),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: context.accent),
                          ),
                        ),
                      ),
                    ),
                  // ⚠️ ONLY WHEN THE ACTION EXISTS, AND BEFORE THE LIST, NOT
                  // AFTER IT. BUILD_18 item 24.
                  //
                  // This hint used to render unconditionally at the BOTTOM of
                  // the list, past every circle group and the grand total. Two
                  // things went wrong with that. The Nazim reads Finance in
                  // `readOnly`, where `onLongPress` is deliberately null — so
                  // they were told to long-press something switched off for
                  // them, and nothing happened. And for Finance, who can use
                  // it, an instruction below the fold is an instruction nobody
                  // reads.
                  //
                  // The same dead-affordance class was already fixed twice in
                  // this file's siblings by nulling the callback (see the note
                  // on `onTap` below) — the hint was simply left advertising
                  // it.
                  if (!widget.readOnly)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          spaceScreen, spaceSmall, spaceScreen, spaceSmall),
                      child: Text(
                        'Tap a name to log this month. Long-press to log '
                        'several months at once.',
                        style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                      ),
                    ),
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
                        onTap: (isBusy || widget.readOnly)
                            ? null
                            : () => _logOne(m),
                        onLongPress: (isBusy || widget.readOnly)
                            ? null
                            : () => _logMany(m),
                        // The year view. Hidden for the Nazim: it lives at an
                        // absolute `/finance/...` path their router guard
                        // refuses, so the button would bounce them home.
                        onHistory: widget.readOnly
                            ? null
                            : () => context
                                .push('${Routes.finance}/muawein/${m.id}'),
                      ),
                  ],
                  const Divider(height: spaceLarge),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: spaceScreen, vertical: spaceSmall),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('GRAND TOTAL',
                              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                        ),
                        Text(pkr(grand),
                            style: AppTextStyles.numberMedium
                                .copyWith(color: context.highlight)),
                      ],
                    ),
                  ),
                  // The hint used to live here, at the very bottom of the
                  // whole scrolling list, and it rendered for EVERYONE — see
                  // the note where it now sits, above the first circle.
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

    final result = await showModalBottomSheet<
        ({
          double amount,
          DateTime on,
          String? notes,
          _Destination dest,
          String? causeId
        })>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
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

    final actions = ref.read(collectionActionsProvider.notifier);

    // ⚠️ ONLY AANAT IS AN UPSERT. `aanat_collection` is one row per person per
    // month, so a second entry is a correction. Fund and cause donations are
    // events — the same person may give twice in a month, and collapsing those
    // onto one row would erase a gift.
    await guardedWrite(
      () => switch (result.dest) {
        _Destination.aanat => actions.logAanat(
            muaweinId: m.id,
            year: _year,
            month: _month,
            amount: result.amount,
            collectedOn: result.on,
            notes: result.notes,
          ),
        _Destination.fund => actions.logFund(
            donorName: m.name,
            year: _year,
            month: _month,
            amount: result.amount,
            collectedOn: result.on,
            notes: result.notes,
          ),
        _Destination.cause => actions.logCauseDonation(
            causeId: result.causeId!,
            donorName: m.name,
            amount: result.amount,
            collectedOn: result.on,
            notes: result.notes,
          ),
      },
      success: switch (result.dest) {
        _Destination.aanat => null,
        _Destination.fund => 'Filed to the Fund under ${m.name}.',
        _Destination.cause => 'Filed to the cause under ${m.name}.',
      },
    );

    if (mounted && result.dest == _Destination.aanat) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Recorded PKR ${result.amount.toStringAsFixed(0)} for ${m.name}.'),
          action: SnackBarAction(
            label: 'Share Receipt',
            onPressed: () {
              final text = Uri.encodeComponent(
                  'Receipt: Received PKR ${result.amount.toStringAsFixed(0)} from ${m.name} for $_month/$_year Aanat. Thank you.');
              final url = 'https://wa.me/?text=$text';
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            },
          ),
        ),
      );
    }
  }

  Future<void> _logMany(Muawein m) async {
    if (widget.readOnly) return;
    final result = await showModalBottomSheet<({Map<int, double> months, DateTime on})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BulkMonthsSheet(muawein: m, year: _year),
    );
    if (result == null || !mounted) return;

    await guardedWrite(
      () => ref.read(collectionActionsProvider.notifier).logAanatMonths(
            muaweinId: m.id,
            year: _year,
            amountByMonth: result.months,
            collectedOn: result.on,
          ),
      success:
          '${plural(result.months.length, 'month')} recorded for ${m.name}.',
    );
  }

  /// Every write here can fail because the month is locked, which is not the
  /// user making a mistake — it deserves its own sentence.
  // AUDIT FIX [PASS 1]: Aanat is logged per person straight from the roster
  // row, with no confirm dialog between the tap and the write — the fastest
  // double-entry path in the app. Both _logOne and _logMany route through here.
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
                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
            ),
            Text(pkr(total), style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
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
              color: paid ? context.highlight : context.textSecondary,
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
                    : context.textSecondary,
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
                color: context.textSecondary,
                onPressed: onHistory,
              ),
          ],
        ),
      ),
    );
  }
}

/// Log one month for one Muawein.
/// Where one Muawein's money is filed — BUILD_18 item 16.
///
/// The owner's point: a Muawein is a PERSON, and the same person may give
/// their monthly Aanat, drop something into the Fund, or give towards a
/// specific cause. The app had one path per stream and a Muawein roster on
/// only one of them, so the Fund and a cause were logged by typing the donor's
/// name again on a different tab — a second spelling of somebody the app
/// already knows, which is what makes a donor's history impossible to total.
enum _Destination { aanat, fund, cause }

class _LogAanatSheet extends ConsumerStatefulWidget {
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
  ConsumerState<_LogAanatSheet> createState() => _LogAanatSheetState();
}

class _LogAanatSheetState extends ConsumerState<_LogAanatSheet> {
  _Destination _dest = _Destination.aanat;
  String? _causeId;
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: moneyFieldText(widget.initialAmount));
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
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceStandard),

            // Aanat stays the default and the first option: it is what this
            // screen is for, and the other two are the exception. Switching is
            // a deliberate act, not a question asked before the amount.
            SegmentedButton<_Destination>(
              segments: const [
                ButtonSegment(value: _Destination.aanat, label: Text('Aanat')),
                ButtonSegment(value: _Destination.fund, label: Text('Fund')),
                ButtonSegment(value: _Destination.cause, label: Text('Cause')),
              ],
              selected: {_dest},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() {
                _dest = s.first;
                if (_dest != _Destination.cause) _causeId = null;
              }),
            ),

            if (_dest == _Destination.cause) ...[
              const SizedBox(height: spaceStandard),
              _CausePicker(
                value: _causeId,
                onChanged: (v) => setState(() => _causeId = v),
              ),
            ],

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
              // Disabled rather than refused: "Cause" with no cause chosen has
              // nowhere to file the money, and a Save that fails after the tap
              // is worse than one that says beforehand it is not ready.
              onPressed: _dest == _Destination.cause && _causeId == null
                  ? null
                  : () {
                      if (!(_formKey.currentState?.validate() ?? false)) return;
                      final notes = _notes.text.trim();
                      Navigator.of(context).pop((
                        amount: double.parse(_amount.text.trim()),
                        on: _on,
                        notes: notes.isEmpty ? null : notes,
                        dest: _dest,
                        causeId: _causeId,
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
            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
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
              '${plural(_selected.length, 'month')} × ${pkr(each)} = '
              '${pkr(each * _selected.length)}',
              style: AppTextStyles.bodyLarge.copyWith(color: context.highlight),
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
          Text(
            'A month already recorded will be overwritten with this amount.',
            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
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

/// Which cause the money is for.
///
/// Reads `specialCauseTotals`, which is the list the Special Causes tab is
/// already built from — a second query for "the causes" would be a second
/// answer to the same question, and the two would drift.
class _CausePicker extends ConsumerWidget {
  final String? value;
  final ValueChanged<String?> onChanged;

  const _CausePicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final causes = ref.watch(specialCauseTotalsProvider).valueOrNull;

    if (causes == null) {
      return const LinearProgressIndicator(minHeight: 2);
    }
    if (causes.isEmpty) {
      // An honest dead end rather than an empty dropdown. Causes are created
      // on their own tab, and saying so is more use than a control with
      // nothing in it.
      return Text(
        'No special causes yet. Start one on the Causes tab first.',
        style: AppTextStyles.bodyMedium.copyWith(color: colorRed),
      );
    }

    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Which cause'),
      items: [
        for (final c in causes)
          DropdownMenuItem(value: c.id, child: Text(c.name)),
      ],
      onChanged: onChanged,
    );
  }
}
