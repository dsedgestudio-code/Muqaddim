import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../providers/rudad_provider.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';
import 'rudad_canvas.dart';
import 'rudad_field.dart';

/// Fill in a Rudad on the form itself.
///
/// ── THE APP FILLS IN A DRAFT; A PERSON FILES IT ───────────────────────────
/// Autofilled boxes are tinted so the in-charge can see at a glance what came
/// from the database rather than from them, and every one of them is editable.
/// A Rudad goes upward to the Nazim and to Markaz — a figure nobody checked is
/// worse than a blank box, because it arrives looking authoritative.
///
/// Autofill never overwrites an edit. Once a value is in `canvas_data` it is
/// the in-charge's, and reopening a draft brings back their corrections rather
/// than the app's original guess.
class RudadCanvasScreen extends ConsumerStatefulWidget {
  final String reportType; // 'circle' | 'pocket' | 'bazm_summary'
  final String? entityId;
  final int year;

  /// 1–12, or 0 for a yearly report.
  final int month;

  final bool isYearly;

  /// Values rolled up from other reports — a Bazm summary from its pockets, a
  /// yearly report from its twelve months.
  ///
  /// Treated exactly like autofill: tinted on the form, editable, and counted
  /// as unchecked until the in-charge has been through them. An aggregate that
  /// nobody read is the specific failure this screen exists to prevent.
  final Map<String, String>? seedValues;

  const RudadCanvasScreen({
    required this.reportType,
    required this.entityId,
    required this.year,
    required this.month,
    this.isYearly = false,
    this.seedValues,
    super.key,
  });

  @override
  ConsumerState<RudadCanvasScreen> createState() => _RudadCanvasScreenState();
}

class _RudadCanvasScreenState extends ConsumerState<RudadCanvasScreen> {
  /// Which sheet of a multi-page form is showing.
  ///
  /// ⚠️ NOT PERSISTED, AND DELIBERATELY SO. The page is where the reader
  /// happens to be looking, not part of the report — saving it would mean a
  /// draft reopened on whichever sheet it was closed on, which is surprising
  /// rather than helpful. `_values` holds every page's answers regardless of
  /// which one is drawn.
  int _page = 0;
  final _values = <String, String>{};

  /// Ids the app supplied and the person has not touched. Shrinks as they edit,
  /// which is the point — a box stops being "the app's number" the moment
  /// someone changes it.
  final _autofilled = <String>{};

  bool _seeded = false;
  bool _dirty = false;
  bool _busy = false;
  bool _done = false;

  RudadTemplate get _template => rudadTemplates[widget.reportType]!;

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(rudadForPeriodProvider(
      reportType: widget.reportType,
      entityId: widget.entityId,
      year: widget.year,
      month: widget.month,
    ));
    final autofillAsync = ref.watch(rudadAutofillProvider(
      reportType: widget.reportType,
      entityId: widget.entityId,
      year: widget.year,
      month: widget.month,
    ));

    // Seed once both have resolved: the saved draft wins over the autofill,
    // field by field, so a correction is never undone by a refresh.
    if (!_seeded &&
        !reportAsync.isLoading &&
        autofillAsync.hasValue) {
      _seed(reportAsync.valueOrNull?.canvasData, autofillAsync.requireValue);
    }

    final report = reportAsync.valueOrNull;
    final submitted = report != null && !report.isEditable;
    final completeness = completenessOf(_template, _values);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        await _confirmLeave();
      },
      child: Stack(
        children: [
          Scaffold(
            appBar: AppHeader(
              // Month 0 is the yearly row, and MonthChips would clamp it to
              // 'Jan' — which would be a quietly wrong title on a report
              // covering the whole year.
              title: widget.isYearly
                  ? 'Yearly ${widget.year}'
                  : '${MonthChips.nameOf(widget.month)} ${widget.year}',
              actions: [
                if (!submitted)
                  TextButton(
                    onPressed: _busy ? null : _saveDraft,
                    child: const Text('Save draft'),
                  ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: LinearProgressIndicator(
                  value: completeness / 100,
                  minHeight: 4,
                  backgroundColor: context.hairline,
                ),
              ),
            ),
            body: reportAsync.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                e,
                () => ref.invalidate(rudadForPeriodProvider(
                  reportType: widget.reportType,
                  entityId: widget.entityId,
                  year: widget.year,
                  month: widget.month,
                )),
              ),
              data: (_) => Column(
                children: [
                  if (!submitted && _autofilled.isNotEmpty)
                    _ReviewBanner(count: _autofilled.length),
                  if (submitted) const _SubmittedBanner(),
                  Expanded(
                    child: ColoredBox(
                      color: context.pageSurface,
                      child: Center(
                        child: RudadCanvas(
                          template: _template,
                          values: _values,
                          autofilledIds: _autofilled,
                          onTapField: submitted ? null : _edit,
                          page: _page,
                        ),
                      ),
                    ),
                  ),
                  // ⚠️ ONLY WHEN THERE IS SOMETHING TO SWITCH BETWEEN. A page
                  // control over a single-sheet form is a dead affordance,
                  // and every other report in this app is one sheet.
                  if (_template.pages.length > 1)
                    _PageSwitcher(
                      page: _page,
                      count: _template.pages.length,
                      onChanged: (i) => setState(() => _page = i),
                    ),
                  if (!submitted)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(spaceScreen),
                        child: PrimaryButton(
                          label: 'Submit Rudad',
                          isLoading: _busy,
                          onPressed: _submit,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_done)
            Positioned.fill(
              child: SuccessAnimation(
                kind: SuccessKind.rudad,
                message: 'Rudad submitted',
                onComplete: () {
                  if (mounted) Navigator.of(context).pop(true);
                },
              ),
            ),
        ],
      ),
    );
  }

  void _seed(Map<String, dynamic>? saved, RudadAutofill autofill) {
    _seeded = true;

    // Autofill first, then the saved draft over the top. A value the person
    // edited therefore wins, and only untouched boxes keep the app's number.
    _values.addAll(autofill.values);
    _autofilled.addAll(autofill.filledIds);

    // A roll-up sits between the two: it beats plain autofill (its figures are
    // the point of the screen) but loses to anything already saved.
    final rolled = widget.seedValues;
    if (rolled != null) {
      for (final entry in rolled.entries) {
        if (entry.value.isEmpty) continue;
        _values[entry.key] = entry.value;
        _autofilled.add(entry.key);
      }
    }

    if (saved != null) {
      for (final entry in saved.entries) {
        final v = entry.value?.toString() ?? '';
        if (v.isEmpty) continue;
        _values[entry.key] = v;
        // Saved means a human has already been through this box.
        _autofilled.remove(entry.key);
      }
    }

    _values.addAll(applyAutoCalc(_template, _values));
  }

  Future<void> _edit(RudadField field) async {
    if (!field.isEditable) {
      // Computed and readonly boxes are worth explaining rather than silently
      // ignoring — a tap that does nothing reads as a bug.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(field.type == RudadFieldType.computed
            ? '${field.label} is worked out from the other boxes.'
            : '${field.label} is filled in from your profile.'),
      ));
      return;
    }

    final result = await showModalBottomSheet<String>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _EntrySheet(
        field: field,
        value: _values[field.id] ?? '',
        wasAutofilled: _autofilled.contains(field.id),
      ),
    );
    if (result == null || !mounted) return;

    setState(() {
      _values[field.id] = result;
      _autofilled.remove(field.id);
      _values.addAll(applyAutoCalc(_template, _values));
      _dirty = true;
    });
  }

  Future<void> _saveDraft() async {
    setState(() => _busy = true);
    try {
      await ref.read(rudadActionsProvider.notifier).saveDraft(
            reportType: widget.reportType,
            entityId: widget.entityId,
            year: widget.year,
            month: widget.month,
            values: _values,
            completeness: completenessOf(_template, _values),
            isYearly: widget.isYearly,
            isAutoAggregated: widget.seedValues != null,
          );
      if (!mounted) return;
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft saved.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save the draft.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final completeness = completenessOf(_template, _values);
    final remaining = _autofilled.length;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit this Rudad?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$completeness% of the form is filled in.',
                style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
            if (remaining > 0) ...[
              const SizedBox(height: spaceSmall),
              Text(
                '$remaining box${remaining == 1 ? '' : 'es'} still hold the '
                'figure the app worked out and have not been checked. They are '
                'tinted on the form.',
                style: AppTextStyles.bodyMedium.copyWith(color: colorRed),
              ),
            ],
            const SizedBox(height: spaceSmall),
            Text(
              'Once submitted it cannot be edited — it goes on as the record '
              'for this month.',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(rudadActionsProvider.notifier).submit(
            reportType: widget.reportType,
            entityId: widget.entityId,
            year: widget.year,
            month: widget.month,
            values: _values,
            completeness: completeness,
            isYearly: widget.isYearly,
            isAutoAggregated: widget.seedValues != null,
          );
      if (mounted) {
        setState(() {
          _dirty = false;
          _done = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final denied = e.toString().contains('row-level security');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(denied
            ? 'You can only file a Rudad for your own scope.'
            : 'Could not submit the Rudad.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _confirmLeave() async {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: const Text('Your changes to this Rudad have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('stay'),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('save'),
            child: const Text('Save draft'),
          ),
        ],
      ),
    );
    if (!mounted || action == null || action == 'stay') return;

    if (action == 'save') {
      await _saveDraft();
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}

class _ReviewBanner extends StatelessWidget {
  final int count;
  const _ReviewBanner({required this.count});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: context.pillTint,
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 18, color: context.accent),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(
                '$count box${count == 1 ? '' : 'es'} filled in from your '
                'records — tinted below. Check each one before submitting.',
                style: AppTextStyles.bodyMedium.copyWith(color: context.textPrimary),
              ),
            ),
          ],
        ),
      );
}

class _SubmittedBanner extends StatelessWidget {
  const _SubmittedBanner();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: context.pageSurface,
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          children: [
            Icon(Icons.lock_outline, size: 18, color: context.textSecondary),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text('Submitted. This Rudad is now the record for the '
                  'month and cannot be changed.',
                  style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
            ),
          ],
        ),
      );
}

/// One box, entered in a sheet rather than inline.
///
/// A proper field with a real keyboard beats poking a 20px cell on a zoomed-out
/// A4 page — which is the main reason this form is a canvas and not a WebView.
class _EntrySheet extends StatefulWidget {
  final RudadField field;
  final String value;
  final bool wasAutofilled;

  const _EntrySheet({
    required this.field,
    required this.value,
    required this.wasAutofilled,
  });

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late final _controller = TextEditingController(text: widget.value);
  late String? _choice = widget.value.isEmpty ? null : widget.value;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;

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
          Text(f.label, style: AppTextStyles.headlineLarge),
          if (widget.wasAutofilled) ...[
            const SizedBox(height: spaceMicro),
            Text(
              'This figure came from your records. Change it if it is wrong.',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
          ],
          const SizedBox(height: spaceLarge),

          // A plain tappable list rather than RadioListTile: the radio widgets
          // were deprecated in favour of a RadioGroup ancestor, and for two
          // mutually exclusive Urdu options a ticked row says the same thing
          // with less machinery.
          if (f.type == RudadFieldType.choice)
            for (final option in f.options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => setState(() => _choice = option),
                title: Text(option, style: const TextStyle(fontSize: 18)),
                trailing: Icon(
                  _choice == option
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: _choice == option ? context.accent : context.textSecondary,
                ),
              )
          else
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: f.type == RudadFieldType.number
                  ? TextInputType.number
                  : TextInputType.text,
              textCapitalization: f.type == RudadFieldType.number
                  ? TextCapitalization.none
                  : TextCapitalization.sentences,
              maxLines: f.type == RudadFieldType.multiline ? 5 : 1,
              decoration: InputDecoration(
                labelText:
                    f.type == RudadFieldType.number ? 'Number' : 'Text',
              ),
              onSubmitted: f.type == RudadFieldType.multiline
                  ? null
                  : (_) => _save(),
            ),
          const SizedBox(height: spaceLarge),

          Row(
            children: [
              if (widget.value.isNotEmpty)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(''),
                    child: const Text('Clear'),
                  ),
                ),
              if (widget.value.isNotEmpty) const SizedBox(width: spaceSmall),
              Expanded(
                flex: 2,
                child: PrimaryButton(label: 'Done', onPressed: _save),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _save() {
    final f = widget.field;
    if (f.type == RudadFieldType.choice) {
      Navigator.of(context).pop(_choice ?? '');
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }
}

/// Which sheet of a multi-page report is showing.
///
/// Rendered only for a form that HAS more than one page — see its call site.
class _PageSwitcher extends StatelessWidget {
  final int page;
  final int count;
  final ValueChanged<int> onChanged;

  const _PageSwitcher({
    required this.page,
    required this.count,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceSmall),
        child: Row(
          children: [
            for (var i = 0; i < count; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == count - 1 ? 0 : spaceSmall),
                  child: OutlinedButton(
                    onPressed: () => onChanged(i),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: i == page
                          ? context.accent.withValues(alpha: 0.12)
                          : null,
                      side: BorderSide(
                        color: i == page ? context.accent : context.hairline,
                      ),
                    ),
                    child: Text('Page ${i + 1}'),
                  ),
                ),
              ),
          ],
        ),
      );
}