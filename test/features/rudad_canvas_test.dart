import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/rudad/rudad_canvas.dart';
import 'package:muqaddim/features/rudad/rudad_field.dart';

/// The arithmetic that used to live in the template's `<script>` block.
///
/// Moving it to Dart is the main thing the no-WebView decision bought, and the
/// average-attendance rule is the piece worth pinning: it divides by the number
/// of PROGRAMS HELD, not the number of activity rows. A row recording three
/// meetings with sixty people between them averaged twenty, not sixty.

void main() {
  group('applyAutoCalc — circle', () {
    test('total strength sums the three membership rows', () {
      final out = applyAutoCalc(circleTemplate, {
        'rufaqa_count': '12',
        'karkunan_count': '30',
        'karkunan_circle_count': '8',
      });
      expect(out['total_afraadi'], '50');
    });

    test('a blank row counts as zero, not as a break', () {
      final out = applyAutoCalc(circleTemplate, {'rufaqa_count': '5'});
      expect(out['total_afraadi'], '5');
    });

    test('rubbish typed into a count does not crash the total', () {
      final out = applyAutoCalc(circleTemplate, {
        'rufaqa_count': 'abc',
        'karkunan_count': '4',
      });
      expect(out['total_afraadi'], '4');
    });
  });

  group('applyAutoCalc — pocket', () {
    test('total is Shaheen plus Members', () {
      final out = applyAutoCalc(pocketTemplate, {
        'shaheen_count': '14',
        'member_count': '21',
      });
      expect(out['total_count'], '35');
    });
  });

  group('applyAutoCalc — average attendance', () {
    test('divides by programmes held, not by rows', () {
      // One row, three meetings, sixty attendees total. The average attendance
      // at a meeting is twenty.
      final out = applyAutoCalc(circleTemplate, {
        'circle_meeting_ho_yein': '3',
        'circle_meeting_haazri_total': '60',
      });
      expect(out['ausat_haazri'], '20');
    });

    test('adds across rows before dividing', () {
      // 2 meetings + 2 dars = 4 held; 40 + 40 = 80 attendees; average 20.
      final out = applyAutoCalc(circleTemplate, {
        'circle_meeting_ho_yein': '2',
        'circle_meeting_haazri_total': '40',
        'dars_quran_ho_yein': '2',
        'dars_quran_haazri_total': '40',
      });
      expect(out['ausat_haazri'], '20');
    });

    test('a row planned but never held is left out of the average', () {
      // Otherwise a cancelled activity drags the average towards zero and
      // makes an honest report look worse than a dishonest one.
      final out = applyAutoCalc(circleTemplate, {
        'circle_meeting_ho_yein': '2',
        'circle_meeting_haazri_total': '40',
        'rawabit_party_tay_shuda': '4',
        'rawabit_party_ho_yein': '0',
      });
      expect(out['ausat_haazri'], '20');
    });

    test('nothing held at all averages zero rather than dividing by zero', () {
      final out = applyAutoCalc(circleTemplate, {'circle_meeting_ho_yein': '0'});
      expect(out['ausat_haazri'], '0');
    });

    test('the pocket form has no average box, so none is written', () {
      // ⚠️ NOT AN OVERSIGHT. The spec lists `ausat_haazri` for the pocket
      // template, but the vectorised single-page form supplied on 2026-08-26
      // has no box for it — it was page-2 content. applyAutoCalc must leave it
      // alone rather than inventing a value with nowhere to render.
      //
      // If page 2's fields are ever restored, add `ausat_haazri` to
      // pocketTemplate and this test flips to expecting '15'.
      final out = applyAutoCalc(pocketTemplate, {
        'shaheen_meeting_ho_yein': '2',
        'shaheen_meeting_haazri': '30',
      });
      expect(pocketTemplate.byId('ausat_haazri'), isNull);
      expect(out['ausat_haazri'], isNull);
    });

    test('the circle form reads the total attendance column', () {
      // Circle rows have three attendance columns and use `_haazri_total`;
      // the single-column form would use `_haazri`. Both paths exist in
      // applyAutoCalc so a restored pocket average needs no code change.
      final out = applyAutoCalc(circleTemplate, {
        'circle_meeting_ho_yein': '2',
        'circle_meeting_haazri_total': '30',
      });
      expect(out['ausat_haazri'], '15');
    });
  });

  group('completenessOf', () {
    test('an untouched form is zero', () {
      expect(completenessOf(circleTemplate, const {}), 0);
    });

    test('a typed zero counts as filled', () {
      // "No meetings were held" is an answer. Not counting it would leave an
      // honest report permanently short of 100%.
      final counted =
          circleTemplate.fields.where((f) => f.countsForProgress).toList();
      final all = {for (final f in counted) f.id: '0'};
      expect(completenessOf(circleTemplate, all), 100);
    });

    test('readonly and computed fields are excluded from the count', () {
      // The app fills those, so counting them would credit the user with work
      // they did not do — a form could read 30% before anyone touched it.
      final all = {
        for (final f in circleTemplate.fields) f.id: '1',
      };
      expect(completenessOf(circleTemplate, all), 100);

      // Filling ONLY the app-owned fields must still read zero.
      final appOnly = {
        for (final f in circleTemplate.fields)
          if (!f.countsForProgress) f.id: '1',
      };
      expect(completenessOf(circleTemplate, appOnly), 0);
    });

    test('whitespace is not a value', () {
      final counted =
          circleTemplate.fields.where((f) => f.countsForProgress).toList();
      expect(completenessOf(circleTemplate, {counted.first.id: '   '}), 0);
    });
  });

  group('template integrity', () {
    test('no duplicate field ids in either template', () {
      for (final t in [circleTemplate, pocketTemplate]) {
        final ids = t.fields.map((f) => f.id).toList();
        expect(ids.toSet().length, ids.length,
            reason: '${t.key} has a duplicate field id');
      }
    });

    test('every coordinate is inside the page', () {
      // A field placed off the scan is invisible and untappable, and nothing
      // else would catch it until someone opened the form.
      for (final t in [circleTemplate, pocketTemplate]) {
        for (final f in t.fields) {
          expect(f.x >= 0 && f.x + f.w <= 1.0, isTrue,
              reason: '${t.key}.${f.id} runs off the page horizontally');
          expect(f.y >= 0 && f.y + f.h <= 1.0, isTrue,
              reason: '${t.key}.${f.id} runs off the page vertically');
        }
      }
    });

    test('a Bazm summary uses the pocket form', () {
      // It is the same paper form, pre-filled by aggregation — so it must be
      // the same coordinates, not a copy that can drift.
      expect(rudadTemplates['bazm_summary'], same(pocketTemplate));
    });

    test('both computed fields exist on the template that calculates them', () {
      expect(circleTemplate.byId('total_afraadi'), isNotNull);
      expect(circleTemplate.byId('ausat_haazri'), isNotNull);
      expect(pocketTemplate.byId('total_count'), isNotNull);
    });
  });
}
