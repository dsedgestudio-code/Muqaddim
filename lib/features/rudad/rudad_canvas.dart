import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'rudad_field.dart';

/// The form scan with its values drawn on top.
///
/// ── WHY THE TAP ZONES LIVE INSIDE THE InteractiveViewer ───────────────────
/// They are `Positioned` children of the same `Stack` the image is in, so
/// Flutter's own hit testing carries taps back through the zoom and pan
/// transform. There is no matrix arithmetic here and there must not be: doing
/// it by hand is where this kind of screen normally goes wrong, and the
/// framework already does it correctly.
///
/// ── WHY AN AspectRatio ────────────────────────────────────────────────────
/// Fractional coordinates only mean anything against the scan's own shape. The
/// AspectRatio pins the canvas to it, so a field sits in the same place on a
/// tall phone, a tablet and a browser window.
class RudadCanvas extends StatelessWidget {
  final RudadTemplate template;

  /// Field id to current value.
  final Map<String, String> values;

  /// Boxes the app filled in that nobody has checked yet.
  ///
  /// Tinted so the in-charge can see at a glance which figures came from the
  /// database rather than from them — the whole point of requiring a human
  /// pass before a Rudad is filed.
  final Set<String> autofilledIds;

  /// Null in read-only mode — a submitted report anyone can look at but nobody
  /// can change.
  final void Function(RudadField field)? onTapField;

  /// Which sheet to draw, zero-based.
  ///
  /// ⚠️ ONLY THE NAZIM REPORT HAS MORE THAN ONE. Everything else passes 0
  /// and behaves exactly as it did before two-page forms existed.
  final int page;

  const RudadCanvas({
    required this.template,
    required this.values,
    this.autofilledIds = const {},
    this.onTapField,
    this.page = 0,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // Clamped rather than asserted: a caller that remembers a page number
    // across a template change should show sheet one, not crash.
    final sheet = template.pages[page.clamp(0, template.pages.length - 1)];

    return InteractiveViewer(
      minScale: 1,
      // Five is enough to read a dense table cell on a small phone without the
      // JPEG turning to mush. Raise it once the scans are SVG.
      maxScale: 5,
      child: AspectRatio(
        // Each sheet has its OWN ratio — the two Nazim scans differ by more
        // than a percent, and using the template's first page for both would
        // put every coordinate on page two slightly out.
        aspectRatio: sheet.aspectRatio,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;

            return Stack(
              fit: StackFit.expand,
              children: [
                // The form itself. Nothing is drawn over the Urdu — every value
                // sits in a box the paper form left blank.
                Image.asset(sheet.asset, fit: BoxFit.fill),

                // ⚠️ THIS SHEET'S FIELDS ONLY. Drawing every field on every
                // page would stack page two's boxes on top of page one at
                // the same fractional coordinates — which renders as a form
                // covered in duplicate values rather than as an error.
                for (final f in template.fieldsOn(page))
                  Positioned(
                    left: f.x * w,
                    top: f.y * h,
                    width: f.w * w,
                    height: f.h * h,
                    child: _Zone(
                      field: f,
                      value: values[f.id] ?? '',
                      autofilled: autofilledIds.contains(f.id),
                      onTap: onTapField == null ? null : () => onTapField!(f),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Zone extends StatelessWidget {
  final RudadField field;
  final String value;
  final bool autofilled;
  final VoidCallback? onTap;

  const _Zone({
    required this.field,
    required this.value,
    required this.autofilled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final empty = value.trim().isEmpty;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          // Three states, and the middle one is the point of the screen:
          //   unchecked  — the app put a figure here and nobody has confirmed it
          //   empty      — still to fill, faintly tinted so blanks are findable
          //   done       — typed by a person, or printed on the form
          color: autofilled
              ? context.accentSoft.withValues(alpha: 0.55)
              : (empty && field.isEditable && onTap != null
                  ? context.pillTint.withValues(alpha: 0.35)
                  : null),
          border: autofilled
              ? Border.all(color: context.highlight, width: 0.8)
              : null,
        ),
        child: value.isEmpty
            ? null
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    maxLines: field.type == RudadFieldType.multiline ? 4 : 1,
                    style: TextStyle(
                      // Navy, not black: it reads as filled-in rather than
                      // printed, which is exactly the distinction a reviewer
                      // needs when the scan behind it is black.
                      color: field.type == RudadFieldType.readonly ||
                              field.type == RudadFieldType.computed
                          ? context.textSecondary
                          : context.deep,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Derived values
// ═══════════════════════════════════════════════════════════════════════════

/// Recompute every [RudadFieldType.computed] field from what has been typed.
///
/// Dart, not JavaScript. The spec put this in the template's `<script>`; with
/// no WebView it lives here, which is less machinery and testable without a
/// browser.
Map<String, String> applyAutoCalc(
  RudadTemplate template,
  Map<String, String> values,
) {
  final out = Map<String, String>.from(values);
  int n(String id) => int.tryParse((out[id] ?? '').trim()) ?? 0;

  // Circle: total strength is the three membership rows.
  if (template.byId('total_afraadi') != null) {
    out['total_afraadi'] =
        '${n('rufaqa_count') + n('karkunan_count') + n('karkunan_circle_count')}';
  }

  // Pocket: Shaheen plus Members.
  if (template.byId('total_count') != null) {
    out['total_count'] = '${n('shaheen_count') + n('member_count')}';
  }

  // Average attendance across every activity row that actually happened.
  //
  // Divided by the number of PROGRAMS held, not the number of rows — a row
  // with three meetings and 60 attendees averaged 20, and dividing by rows
  // would call it 60.
  var attendance = 0;
  var held = 0;
  for (final f in template.fields) {
    if (!f.id.endsWith('_ho_yein')) continue;
    final key = f.id.substring(0, f.id.length - '_ho_yein'.length);
    final times = n(f.id);
    if (times <= 0) continue;

    held += times;
    attendance += out.containsKey('${key}_haazri_total')
        ? n('${key}_haazri_total')
        : n('${key}_haazri');
  }
  if (template.byId('ausat_haazri') != null) {
    out['ausat_haazri'] = held > 0 ? '${(attendance / held).round()}' : '0';
  }

  return out;
}

/// How much of the form has been filled, 0–100.
///
/// Counts number fields only, and treats a typed 0 as filled — "no meetings
/// were held" is an answer, and refusing to count it would leave an honest
/// report stuck below 100%.
int completenessOf(RudadTemplate template, Map<String, String> values) {
  final counted = template.fields.where((f) => f.countsForProgress).toList();
  if (counted.isEmpty) return 0;

  final filled = counted
      .where((f) => (values[f.id] ?? '').trim().isNotEmpty)
      .length;
  return ((filled / counted.length) * 100).round();
}
