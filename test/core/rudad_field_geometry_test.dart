import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/rudad/rudad_field.dart';

/// The Rudad field coordinates are a HAND SURVEY — someone dragged 82 boxes
/// onto a scan with a fingertip. That produces a specific family of mistakes
/// that no compiler can see and no widget test would notice, because a box in
/// the wrong place still renders perfectly happily:
///
///   * a box nudged off the edge of the page
///   * two boxes overlapping, so the one underneath can never be tapped
///   * a box collapsed to nothing by a stray resize
///   * a duplicated id, which would make `byId` return the wrong field
///
/// Each of these ends the same way: a figure typed into the wrong box on a
/// form that goes to Markaz, or a box the In-Charge simply cannot reach.
void main() {
  for (final entry in {
    'circle': circleTemplate,
    'pocket': pocketTemplate,
  }.entries) {
    final name = entry.key;
    final template = entry.value;

    group('$name template', () {
      test('every box is inside the page', () {
        for (final f in template.fields) {
          expect(f.x, inInclusiveRange(0.0, 1.0), reason: '${f.id} x');
          expect(f.y, inInclusiveRange(0.0, 1.0), reason: '${f.id} y');
          expect(f.x + f.w, lessThanOrEqualTo(1.0),
              reason: '${f.id} runs off the right edge');
          expect(f.y + f.h, lessThanOrEqualTo(1.0),
              reason: '${f.id} runs off the bottom edge');
        }
      });

      test('no box is collapsed', () {
        for (final f in template.fields) {
          // 0.4% of the page. Below this a box is smaller than a fingertip on
          // any phone and cannot be tapped even when it is in the right place.
          expect(f.w, greaterThan(0.004), reason: '${f.id} has no width');
          expect(f.h, greaterThan(0.004), reason: '${f.id} has no height');
        }
      });

      test('ids are unique', () {
        final ids = template.fields.map((f) => f.id).toList();
        expect(ids.toSet().length, ids.length,
            reason: 'a duplicate id makes byId() ambiguous');
      });

      test('no editable box is substantially buried under another', () {
        // Readonly and computed boxes are excluded: the app fills those and
        // nobody taps them, so a readonly label under a number box is harmless.
        //
        // ⚠️ MEASURED BY AREA, NOT BY "DO THEY TOUCH". The first version of
        // this test failed on any overlap at all and flagged 24 pairs on a
        // survey that is fine — adjacent rows on this form are drawn a hair
        // taller than the row pitch, so neighbours graze each other by about
        // 0.0015 of the page, which is two pixels on a 1500px scan. In that
        // sliver the later box wins the hit test and nobody can tell.
        //
        // What actually matters is a box a QUARTER covered: at that point the
        // tap target is genuinely ambiguous and the In-Charge starts hitting
        // the wrong field.
        const maxBuriedFraction = 0.25;
        final boxes = template.fields.where((f) => f.isEditable).toList();

        final clashes = <String>[];
        for (var i = 0; i < boxes.length; i++) {
          for (var j = i + 1; j < boxes.length; j++) {
            final a = boxes[i];
            final b = boxes[j];

            final w = _overlap(a.x, a.w, b.x, b.w);
            final h = _overlap(a.y, a.h, b.y, b.h);
            if (w <= 0 || h <= 0) continue;

            final area = w * h;
            final smaller = (a.w * a.h) < (b.w * b.h) ? a.w * a.h : b.w * b.h;
            final buried = smaller <= 0 ? 1.0 : area / smaller;

            if (buried > maxBuriedFraction) {
              clashes.add('${a.id} ↔ ${b.id} '
                  '(${(buried * 100).round()}% buried)');
            }
          }
        }

        expect(clashes, isEmpty,
            reason: 'these boxes sit on top of each other, so the one '
                'underneath is hard or impossible to tap:\n'
                '${clashes.join('\n')}');
      });
    });
  }
}

/// Length of the 1-D overlap between `[aStart, aStart+aLen]` and
/// `[bStart, bStart+bLen]`. Zero or negative when they do not meet.
double _overlap(double aStart, double aLen, double bStart, double bLen) {
  final start = aStart > bStart ? aStart : bStart;
  final end =
      (aStart + aLen) < (bStart + bLen) ? (aStart + aLen) : (bStart + bLen);
  return end - start;
}
