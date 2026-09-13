import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../widgets/app_header.dart';
import '../../core/plural.dart';
import 'rudad_field.dart';

/// Survey where every Rudad box sits on its form scan, and export the result.
///
/// ── WHY THIS EXISTS AGAIN ─────────────────────────────────────────────────
/// `rudad_field.dart` says the coordinates were "exported from the in-app
/// tool, which has since been removed", and points at git history to find it.
/// This project has no git repository, so that tool was simply gone — and the
/// numbers it produced are the only thing standing between a Rudad and a
/// mis-placed figure on a form that goes to Markaz. A survey instrument you
/// cannot re-run is a survey you cannot correct.
///
/// ── THE COORDINATE MODEL ──────────────────────────────────────────────────
/// x, y, w, h are FRACTIONS of the scan's own width and height, 0.0–1.0, never
/// pixels — so one calibration holds at every screen size, every zoom level,
/// and survives the scan being re-exported at another resolution. Everything
/// here reads and writes in that space; the pixels on screen are only ever a
/// viewport onto it.
///
/// ── HOW IT IS MEANT TO BE USED ────────────────────────────────────────────
/// Pinch to zoom in on a box, tap it to select, then NUDGE. Dragging is for
/// getting close; the nudge pad is for landing it, because a fingertip is
/// about 40px wide and the smallest boxes on this form are thinner than that.
/// The step control is the whole point of the tool: 0.02 to cross the page,
/// 0.001 to settle on a hairline.
///
/// Then "Copy Dart" puts the entire field list on the clipboard in exactly the
/// source format `rudad_field.dart` already uses, so it pastes back over the
/// old list with no hand-editing — which is where transcription errors would
/// otherwise creep into a set of numbers nobody can eyeball for correctness.
class RudadCalibrationScreen extends StatefulWidget {
  const RudadCalibrationScreen({super.key});

  @override
  State<RudadCalibrationScreen> createState() => _RudadCalibrationScreenState();
}

class _RudadCalibrationScreenState extends State<RudadCalibrationScreen> {
  String _templateKey = 'circle';

  /// Which sheet of a multi-page form is being surveyed.
  ///
  /// ⚠️ RESET WHENEVER THE TEMPLATE CHANGES. Page 1 exists on every form;
  /// page 2 does not, and holding a stale index across a switch would index
  /// past the end of a single-sheet template.
  int _page = 0;

  /// The working copy. Never mutate the const template — these are the
  /// shipped coordinates, and an accidental in-place edit would silently
  /// change what every other screen renders.
  late List<RudadField> _fields = List.of(circleTemplate.fields);

  int? _selected;

  /// Fraction of the image moved per nudge. Three steps rather than a slider:
  /// a slider invites a value nobody can reproduce, and a survey has to be
  /// repeatable.
  double _step = 0.005;

  final _view = TransformationController();

  RudadTemplate get _template => rudadTemplates[_templateKey]!;

  /// Select a box, following it to whichever sheet it lives on.
  ///
  /// ⚠️ WITHOUT THE PAGE HOP, PREV/NEXT WALKS OFF THE SCREEN. The buttons
  /// step through `_fields`, which spans every sheet — so on a two-page form
  /// they would happily select a box the canvas is not drawing, and the panel
  /// would edit something invisible.
  void _select(int i) {
    setState(() {
      _selected = i;
      _page = _fields[i].page;
    });
  }

  /// The sheet being surveyed. Clamped so a stale index cannot throw.
  RudadPage get _sheet =>
      _template.pages[_page.clamp(0, _template.pages.length - 1)];

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _switchTemplate(String key) {
    setState(() {
      _templateKey = key;
      _page = 0;
      _fields = List.of(rudadTemplates[key]!.fields);
      _selected = null;
      _view.value = Matrix4.identity();
    });
  }

  /// Replace the selected field with a moved/resized copy.
  ///
  /// Clamped so a box can never leave the page or invert. A negative width is
  /// not a smaller box — it is a box that renders inside-out and then reads as
  /// a rendering bug rather than as bad input.
  void _adjust({double dx = 0, double dy = 0, double dw = 0, double dh = 0}) {
    final i = _selected;
    if (i == null) return;
    final f = _fields[i];

    setState(() {
      _fields[i] = f.copyWith(
        x: (f.x + dx).clamp(0.0, 1.0),
        y: (f.y + dy).clamp(0.0, 1.0),
        w: (f.w + dw).clamp(0.004, 1.0),
        h: (f.h + dh).clamp(0.004, 1.0),
      );
    });
  }

  Future<void> _copyDart() async {
    final b = StringBuffer()
      ..writeln('// ${_template.key} — surveyed '
          '${DateTime.now().toIso8601String().split('T').first}')
      ..writeln('// Paste over the `fields:` list of '
          '${_template.key}Template in rudad_field.dart.')
      ..writeln('fields: [');

    for (final f in _fields) {
      b
        ..writeln('  RudadField(')
        ..writeln("    id: '${f.id}', label: '${f.label.replaceAll("'", r"\'")}',")
        ..writeln('    x: ${_f(f.x)}, y: ${_f(f.y)}, '
            'w: ${_f(f.w)}, h: ${_f(f.h)},');
      if (f.type != RudadFieldType.number) {
        b.writeln('    type: RudadFieldType.${f.type.name},');
      }
      if (f.options.isNotEmpty) {
        b.writeln('    options: [${f.options.map((o) => "'$o'").join(', ')}],');
      }
      b.writeln('  ),');
    }
    b.writeln(']');

    await Clipboard.setData(ClipboardData(text: b.toString()));
    if (!mounted) return;
    AppFeedback.showSuccess(context,
        message: '${plural(_fields.length, 'field')} copied. Paste them into '
            'rudad_field.dart, or send them over.');
  }

  /// Four decimals — the precision the shipped coordinates already carry, and
  /// about a third of a pixel on a 1050px-wide scan. More digits would imply
  /// an accuracy a fingertip survey does not have.
  static String _f(double v) => v.toStringAsFixed(4);

  @override
  Widget build(BuildContext context) {
    final sel = _selected == null ? null : _fields[_selected!];

    return Scaffold(
      appBar: AppHeader(
        title: 'Rudad calibration',
        subtitle: '${plural(_fields.length, 'box', 'boxes')} · ${_template.key}',
        actions: [
          IconButton(
            icon: const Icon(Icons.content_copy_rounded),
            tooltip: 'Copy Dart',
            onPressed: _copyDart,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceMedium, spaceScreen, spaceSmall),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'circle', label: Text('Circle')),
                ButtonSegment(value: 'pocket', label: Text('Pocket')),
                // The Nazim form ships with ESTIMATED coordinates rather
                // than a survey — this tool is how they become real.
                ButtonSegment(value: 'nazim', label: Text('Nazim')),
              ],
              selected: {_templateKey},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _switchTemplate(s.first),
            ),
          ),

          // Only for a form that has more than one sheet.
          if (_template.pages.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, 0, spaceScreen, spaceSmall),
              child: SegmentedButton<int>(
                segments: [
                  for (var i = 0; i < _template.pages.length; i++)
                    ButtonSegment(value: i, label: Text('Page ${i + 1}')),
                ],
                selected: {_page},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _page = s.first;
                  // Jump to a box that is actually on the new sheet — index
                  // 0 is almost always on page one.
                  final first = _fields.indexWhere((f) => f.page == _page);
                  _selected = first < 0 ? null : first;
                }),
              ),
            ),

          Expanded(
            child: InteractiveViewer(
              transformationController: _view,
              maxScale: 8,
              child: Center(
                child: AspectRatio(
                  aspectRatio: _sheet.aspectRatio,
                  child: LayoutBuilder(
                    builder: (context, box) => Stack(
                      children: [
                        Positioned.fill(
                          child: Image.asset(_sheet.asset, fit: BoxFit.fill),
                        ),
                        // ⚠️ THIS SHEET ONLY — but the index is still the
                        // one into `_fields`, because `_selected`, `_adjust`
                        // and the export all address the full list. Filtering
                        // the LIST instead would renumber every box the
                        // moment the page changed.
                        for (final (i, f) in _fields.indexed)
                          if (f.page == _page)
                            Positioned(
                              left: f.x * box.maxWidth,
                              top: f.y * box.maxHeight,
                              width: f.w * box.maxWidth,
                              height: f.h * box.maxHeight,
                              child: _Box(
                                field: f,
                                selected: i == _selected,
                                onTap: () {
                                  AppFeedback.tap();
                                  setState(() => _selected = i);
                                },
                                // Drag moves in FRACTIONS, converted from the
                                // laid-out box — so a drag means the same
                                // distance whether the user is zoomed out to
                                // the whole page or in on one row.
                                onDrag: (d) {
                                  setState(() => _selected = i);
                                  _adjust(
                                    dx: d.dx / box.maxWidth,
                                    dy: d.dy / box.maxHeight,
                                  );
                                },
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          _Panel(
            field: sel,
            step: _step,
            onStep: (s) => setState(() => _step = s),
            onNudge: (dx, dy) => _adjust(dx: dx * _step, dy: dy * _step),
            onSize: (dw, dh) => _adjust(dw: dw * _step, dh: dh * _step),
            onPrev: _fields.isEmpty
                ? null
                : () => _select(((_selected ?? 0) - 1) % _fields.length),
            onNext: _fields.isEmpty
                ? null
                : () => _select(((_selected ?? -1) + 1) % _fields.length),
          ),
        ],
      ),
    );
  }
}

/// One field's box on the scan.
///
/// Deliberately not filled: this sits ON the form image, and a solid fill
/// would hide the printed box the survey is trying to line up with. Outline
/// plus a faint wash is enough to see, and still lets the paper show through.
class _Box extends StatelessWidget {
  final RudadField field;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<Offset> onDrag;

  const _Box({
    required this.field,
    required this.selected,
    required this.onTap,
    required this.onDrag,
  });

  @override
  Widget build(BuildContext context) {
    // Editable and non-editable are told apart by hue, because a readonly box
    // being a pixel out matters far less than a typed one, and the surveyor
    // should be able to skip them at a glance.
    final tint = selected
        ? context.highlight
        : field.isEditable
            ? context.accent
            : context.textMuted;

    return GestureDetector(
      onTap: onTap,
      onPanUpdate: (d) => onDrag(d.delta),
      child: Container(
        decoration: BoxDecoration(
          color: tint.withValues(alpha: selected ? 0.28 : 0.10),
          border: Border.all(
            color: tint,
            width: selected ? 2 : 1,
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final RudadField? field;
  final double step;
  final ValueChanged<double> onStep;
  final void Function(double dx, double dy) onNudge;
  final void Function(double dw, double dh) onSize;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  const _Panel({
    required this.field,
    required this.step,
    required this.onStep,
    required this.onNudge,
    required this.onSize,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final f = field;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.all(spaceMedium),
        decoration: BoxDecoration(
          color: context.cardSurface,
          border: Border(top: BorderSide(color: context.hairline)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: onPrev,
                  tooltip: 'Previous box',
                ),
                Expanded(
                  child: f == null
                      ? Text('Tap a box to select it',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: context.textSecondary))
                      : Column(
                          children: [
                            Text(f.label,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.bodyLarge
                                    .copyWith(color: context.textPrimary)),
                            Text(
                              'x ${f.x.toStringAsFixed(4)}   '
                              'y ${f.y.toStringAsFixed(4)}   '
                              'w ${f.w.toStringAsFixed(4)}   '
                              'h ${f.h.toStringAsFixed(4)}',
                              style: AppTextStyles.numberInline.copyWith(
                                  fontSize: 11, color: context.textSecondary),
                            ),
                          ],
                        ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: onNext,
                  tooltip: 'Next box',
                ),
              ],
            ),

            const SizedBox(height: spaceSmall),
            SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 0.02, label: Text('Coarse')),
                ButtonSegment(value: 0.005, label: Text('Fine')),
                ButtonSegment(value: 0.001, label: Text('Hair')),
              ],
              selected: {step},
              showSelectedIcon: false,
              onSelectionChanged: (s) => onStep(s.first),
            ),
            const SizedBox(height: spaceMedium),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _Pad(
                  label: 'Move',
                  onUp: () => onNudge(0, -1),
                  onDown: () => onNudge(0, 1),
                  onLeft: () => onNudge(-1, 0),
                  onRight: () => onNudge(1, 0),
                  enabled: f != null,
                ),
                _Pad(
                  label: 'Size',
                  icon: true,
                  onUp: () => onSize(0, -1),
                  onDown: () => onSize(0, 1),
                  onLeft: () => onSize(-1, 0),
                  onRight: () => onSize(1, 0),
                  enabled: f != null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pad extends StatelessWidget {
  final String label;
  final bool icon;
  final VoidCallback onUp, onDown, onLeft, onRight;
  final bool enabled;

  const _Pad({
    required this.label,
    this.icon = false,
    required this.onUp,
    required this.onDown,
    required this.onLeft,
    required this.onRight,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, VoidCallback on) => IconButton(
          icon: Icon(i, size: 20),
          visualDensity: VisualDensity.compact,
          onPressed: enabled ? on : null,
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style:
                AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
        btn(icon ? Icons.unfold_less_rounded : Icons.keyboard_arrow_up_rounded,
            onUp),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            btn(
                icon
                    ? Icons.unfold_less_rounded
                    : Icons.keyboard_arrow_left_rounded,
                onLeft),
            const SizedBox(width: spaceLarge),
            btn(
                icon
                    ? Icons.unfold_more_rounded
                    : Icons.keyboard_arrow_right_rounded,
                onRight),
          ],
        ),
        btn(
            icon ? Icons.unfold_more_rounded : Icons.keyboard_arrow_down_rounded,
            onDown),
      ],
    );
  }
}
