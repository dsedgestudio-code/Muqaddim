import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/rudad_report.dart';
import '../../providers/rudad_provider.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import 'rudad_canvas.dart';
import 'rudad_field.dart';

/// One filed report, as the Nazim reads it.
///
/// READ ONLY. The Nazim receives Rudad; they do not edit what someone filed.
/// `rudad_update_own` would technically permit it — the Nazim can write any
/// row — but silently correcting a report destroys the thing it is for, which
/// is a record of what the in-charge said at the time.
///
/// ── ANNOTATIONS ARE PRIVATE ───────────────────────────────────────────────
/// The note goes in `nazim_annotation` and is NEVER shown to the submitter.
/// It is the Nazim's own margin note — a question to raise, a figure to check
/// next month — not feedback delivered through the app.
class NazimRudadViewer extends ConsumerStatefulWidget {
  final RudadReport report;

  const NazimRudadViewer({required this.report, super.key});

  @override
  ConsumerState<NazimRudadViewer> createState() => _NazimRudadViewerState();
}

class _NazimRudadViewerState extends ConsumerState<NazimRudadViewer> {
  late String? _annotation = widget.report.nazimAnnotation;
  bool _busy = false;

  RudadTemplate get _template => rudadTemplates[widget.report.reportType]!;

  /// `canvas_data` is JSONB, so every value arrives as whatever it was stored
  /// as. The canvas draws strings.
  Map<String, String> get _values => {
        for (final e in (widget.report.canvasData ?? const {}).entries)
          e.key: e.value?.toString() ?? '',
      };

  @override
  Widget build(BuildContext context) {
    final r = widget.report;

    return Scaffold(
      appBar: AppHeader(
        title: r.isYearly
            ? 'Yearly ${r.year}'
            : '${MonthChips.nameOf(r.month)} ${r.year}',
        actions: [
          IconButton(
            icon: Icon(_annotation == null
                ? Icons.sticky_note_2_outlined
                : Icons.sticky_note_2),
            tooltip: 'Private note',
            onPressed: _busy ? null : _annotate,
          ),
        ],
      ),
      body: Column(
        children: [
          _Header(report: r),
          if (_annotation != null) _Annotation(text: _annotation!),
          Expanded(
            child: ColoredBox(
              color: context.pageSurface,
              child: Center(
                child: RudadCanvas(
                  template: _template,
                  values: _values,
                  // No onTapField: nothing here is editable.
                ),
              ),
            ),
          ),
          if (r.isYearly && !r.nazimAcknowledged)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(spaceScreen),
                child: Column(
                  children: [
                    Text(
                      'Acknowledging starts a 10-day countdown, after which '
                      'this year\'s monthly reports are deleted. Until you do, '
                      'they are kept.',
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                    ),
                    const SizedBox(height: spaceSmall),
                    PrimaryButton(
                      label: 'Acknowledge yearly report',
                      isLoading: _busy,
                      onPressed: _acknowledge,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _annotate() async {
    final note = await showModalBottomSheet<String>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _AnnotationSheet(initial: _annotation ?? ''),
    );
    if (note == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(rudadActionsProvider.notifier)
          .annotate(widget.report.id, note.isEmpty ? null : note);
      if (mounted) setState(() => _annotation = note.isEmpty ? null : note);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save the note.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _acknowledge() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Acknowledge this yearly report?'),
        content: const Text(
          'The twelve monthly reports behind it are deleted 10 days from now. '
          'The yearly report itself is kept.\n\n'
          'If you are not ready, leave it — nothing is deleted until you '
          'acknowledge.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Remind me later'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Acknowledge'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(rudadActionsProvider.notifier)
          .acknowledgeYearly(widget.report.id, widget.report.year);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Acknowledged. Monthly reports are kept for 10 days.'),
      ));
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not acknowledge the report.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _Header extends StatelessWidget {
  final RudadReport report;
  const _Header({required this.report});

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Container(
      width: double.infinity,
      color: Theme.of(context).cardTheme.color,
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            r.scopeName.isEmpty ? 'All pockets' : r.scopeName,
            style: AppTextStyles.bodyLarge.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          Text(
            [
              'Filed by ${r.submittedByName}',
              if (r.submittedAt != null)
                '${r.submittedAt!.day}/${r.submittedAt!.month}/'
                    '${r.submittedAt!.year}',
              '${r.completenessPct}% complete',
              // Worth surfacing: a rolled-up report started as arithmetic, and
              // the reviewer should read its totals knowing that.
              if (r.isAutoAggregated) 'rolled up from other reports',
            ].join('  ·  '),
            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Annotation extends StatelessWidget {
  final String text;
  const _Annotation({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: context.pillTint,
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline, size: 16, color: context.accent),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your private note',
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                  Text(text,
                      style:
                          AppTextStyles.bodyMedium.copyWith(color: context.textPrimary)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _AnnotationSheet extends StatefulWidget {
  final String initial;
  const _AnnotationSheet({required this.initial});

  @override
  State<_AnnotationSheet> createState() => _AnnotationSheetState();
}

class _AnnotationSheetState extends State<_AnnotationSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Private note', style: AppTextStyles.headlineLarge),
          const SizedBox(height: spaceMicro),
          Text(
            'Only you can see this. The in-charge who filed the report is '
            'never shown it.',
            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
          ),
          const SizedBox(height: spaceLarge),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 5,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Something to check, ask about, or remember',
            ),
          ),
          const SizedBox(height: spaceSmall),
          Row(
            children: [
              if (widget.initial.isNotEmpty)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(''),
                    child: const Text('Remove note'),
                  ),
                ),
              if (widget.initial.isNotEmpty) const SizedBox(width: spaceSmall),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: 'Save note',
                  onPressed: () =>
                      Navigator.of(context).pop(_controller.text.trim()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
