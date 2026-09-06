import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/weekly_challenge.dart';

/// `WeeklyChallenge.fraction` drives a progress bar width and `remaining`
/// drives the line under it. Both are read straight into a layout, so a value
/// outside 0–1 does not throw — it renders a bar wider than its own track.
Map<String, dynamic> _row({
  int target = 3,
  int progress = 0,
  String? description,
}) =>
    {
      'id': 'c1',
      'title': 'Attend both gatherings',
      'description': description,
      'target': target,
      'week_start': '2026-09-01',
      'week_end': '2026-09-07',
      'progress': progress,
      'is_complete': false,
    };

void main() {
  test('a fresh challenge reads as nothing done', () {
    final c = WeeklyChallenge.fromJson(_row());
    expect(c.progress, 0);
    expect(c.fraction, 0);
    expect(c.remaining, 3);
    expect(c.isComplete, isFalse);
  });

  test('partway through', () {
    final c = WeeklyChallenge.fromJson(_row(progress: 1));
    expect(c.fraction, closeTo(1 / 3, 1e-9));
    expect(c.remaining, 2);
    expect(c.isComplete, isFalse);
  });

  test('exactly on target is complete', () {
    final c = WeeklyChallenge.fromJson(_row(progress: 3));
    expect(c.fraction, 1);
    expect(c.remaining, 0);
    expect(c.isComplete, isTrue);
  });

  test('overshooting does not overflow the bar or go negative', () {
    // Attending five against a target of three is allowed and good. The bar
    // is what clamps — a fraction of 1.67 would render past its own track,
    // and "-2 to go" is not a sentence.
    final c = WeeklyChallenge.fromJson(_row(progress: 5));
    expect(c.progress, 5, reason: 'the real count is not clamped');
    expect(c.fraction, 1);
    expect(c.remaining, 0);
    expect(c.isComplete, isTrue);
  });

  test('completion is recomputed from the numbers, not trusted', () {
    // ⚠️ THE ROW SAYS `is_complete: false` AND IT IS WRONG. If the RPC and the
    // figures ever disagree, the figures are what the reader can see — a card
    // showing "3 of 3 attended" beside "2 to go" is the worst of both.
    final c = WeeklyChallenge.fromJson({..._row(progress: 3), 'is_complete': false});
    expect(c.isComplete, isTrue);
  });

  test('a missing description stays null rather than becoming empty text', () {
    // The card branches on null to decide whether to render a paragraph at
    // all; an empty string would open a gap with nothing in it.
    expect(WeeklyChallenge.fromJson(_row()).description, isNull);
    expect(WeeklyChallenge.fromJson(_row(description: 'why')).description, 'why');
  });

  test('the week parses as dates, not as a timestamp a day out', () {
    final c = WeeklyChallenge.fromJson(_row());
    expect(c.weekStart, DateTime(2026, 9, 1));
    expect(c.weekEnd, DateTime(2026, 9, 7));
  });
}
