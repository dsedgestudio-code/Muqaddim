import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/rudad/rudad_field.dart';
import 'package:muqaddim/models/rudad_report.dart';
import 'package:muqaddim/providers/rudad_provider.dart';

/// Rolling several pocket reports into one Bazm summary.
///
/// Not every figure adds up, and getting that wrong produces a report that
/// looks right and is not: summing an average reports attendance larger than
/// the number of people who exist, and concatenating ten pockets' remarks
/// produces something nobody wrote.
///
/// The result is a DRAFT either way — the Bazm In-Charge reviews and edits it
/// before filing. These tests pin what they are handed to review.

RudadReport _report(Map<String, dynamic> data) => RudadReport(
      id: 'r-${data.hashCode}',
      reportType: 'pocket',
      submittedBy: 'p-1',
      submittedByName: 'IC',
      pocketId: 'pk-1',
      month: 8,
      year: 2026,
      canvasData: data,
      status: 'submitted',
      isAutoAggregated: false,
      createdAt: DateTime(2026, 8, 26),
    );

void main() {
  group('aggregateReports', () {
    test('counts sum across pockets', () {
      final out = aggregateReports(pocketTemplate, [
        _report({'shaheen_count': '4', 'member_count': '10'}),
        _report({'shaheen_count': '6', 'member_count': '12'}),
        _report({'shaheen_count': '2', 'member_count': '8'}),
      ]);

      expect(out['shaheen_count'], '12');
      expect(out['member_count'], '30');
    });

    test('computed totals are recalculated, not summed', () {
      // Each pocket's own `total_count` is already shaheen + member. Summing
      // those AND summing the parts would be consistent by luck; recomputing
      // from the summed parts is consistent by construction.
      final out = aggregateReports(pocketTemplate, [
        _report({'shaheen_count': '4', 'member_count': '10', 'total_count': '14'}),
        _report({'shaheen_count': '6', 'member_count': '12', 'total_count': '18'}),
      ]);

      expect(out['shaheen_count'], '10');
      expect(out['member_count'], '22');
      expect(out['total_count'], '32');
    });

    test('free text is left empty rather than concatenated', () {
      // Ten pockets' remarks glued together is not a remark. The Bazm
      // In-Charge writes their own view of the month.
      final out = aggregateReports(pocketTemplate, [
        _report({'shaheen_details': 'two joined', 'shaheen_count': '4'}),
        _report({'shaheen_details': 'one left', 'shaheen_count': '2'}),
      ]);

      expect(out['shaheen_details'], isNull);
      expect(out['shaheen_count'], '6');
    });

    test('readonly header fields do not roll up', () {
      // A Bazm summary covers every pocket, so one pocket's area name on it
      // would be actively misleading.
      final out = aggregateReports(pocketTemplate, [
        _report({'rihaishi_ilaqa': 'Gulshan', 'shaheen_count': '4'}),
        _report({'rihaishi_ilaqa': 'Korangi', 'shaheen_count': '4'}),
      ]);

      expect(out['rihaishi_ilaqa'], isNull);
    });

    test('a pocket that left a box blank does not drag the total to zero', () {
      // Missing is not zero. Only the reports that answered are counted.
      final out = aggregateReports(pocketTemplate, [
        _report({'shaheen_meeting_ho_yein': '3'}),
        _report({}),
        _report({'shaheen_meeting_ho_yein': '2'}),
      ]);

      expect(out['shaheen_meeting_ho_yein'], '5');
    });

    test('rubbish in one report does not break the rollup', () {
      final out = aggregateReports(pocketTemplate, [
        _report({'shaheen_count': 'n/a'}),
        _report({'shaheen_count': '7'}),
      ]);

      expect(out['shaheen_count'], '7');
    });

    test('no reports yields nothing to review', () {
      expect(aggregateReports(pocketTemplate, const []), isEmpty);
    });
  });

  group('matchProgramToRow', () {
    test('matches English and Urdu names to the same row', () {
      expect(matchProgramToRow('Weekly Dars'), 'dars_quran');
      expect(matchProgramToRow('درس قرآن'), 'dars_quran');
      expect(matchProgramToRow('Rawabit Party'), 'rawabit_party');
      expect(matchProgramToRow('روابط پارٹی'), 'rawabit_party');
    });

    test('Shaheen is tested before the generic meeting rows', () {
      // 'Shaheen Meeting' contains 'meeting'; without ordering it would fall
      // into member_meeting and the figure would land on the wrong line.
      expect(matchProgramToRow('Shaheen Meeting'), 'shaheen_meeting');
      expect(matchProgramToRow('شاہین میٹنگ'), 'shaheen_meeting');
    });

    test('an unrecognised name matches nothing, deliberately', () {
      // THE IMPORTANT ONE. A wrong pre-fill is worse than none: a reviewer may
      // not question a number that is already sitting in the box. Unmatched
      // programmes go in the blank custom rows by hand, which is why those
      // rows exist on the form.
      expect(matchProgramToRow('Eid Milan Party'), isNull);
      expect(matchProgramToRow('Cricket match'), isNull);
      expect(matchProgramToRow(''), isNull);
    });

    test('matching ignores case', () {
      expect(matchProgramToRow('DARS-E-QURAN'), 'dars_quran');
      expect(matchProgramToRow('circle MEETING'), 'circle_meeting');
    });
  });
}
