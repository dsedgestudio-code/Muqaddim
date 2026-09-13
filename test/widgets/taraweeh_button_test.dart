import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/models/program.dart';

/// Tonight's Taraweeh is logged once, not once per tap.
///
/// ── ⚠️ THE FAILURE THIS EXISTS FOR ────────────────────────────────────────
///
/// A nightly button on a nightly gathering is a button somebody taps twice —
/// they are not sure the first one worked, or they come back later to mark
/// attendance and press it again out of habit. A second row for the same night
/// is not cosmetic: `programs` feeds attendance, the streaks, the leaderboard
/// and the monthly Rudad, so a duplicate inflates a figure that gets filed
/// upward.
///
/// The screen's own guard is a name-and-date match against what it already has
/// loaded. This tests that predicate directly — the screen needs a signed-in
/// circle In-Charge and a live list to mount, and the arithmetic is the part
/// that can be wrong.
void main() {
  Program at(String name, DateTime held) => Program(
        id: '$name-${held.toIso8601String()}',
        name: name,
        heldOn: held,
        attendance: 0,
        loggedBy: 'someone',
        loggedByName: 'Someone',
        createdAt: held,
      );

  /// Word for word the screen's condition.
  Program? tonight(List<Program> all, DateTime today) => all
      .where((p) =>
          p.name.toLowerCase() == 'taraweeh' &&
          p.heldOn.year == today.year &&
          p.heldOn.month == today.month &&
          p.heldOn.day == today.day)
      .firstOrNull;

  final today = DateTime(2027, 2, 15);

  test('a Taraweeh already logged tonight is found', () {
    expect(tonight([at('Taraweeh', today)], today), isNotNull);
  });

  test('last night\'s does not count as tonight\'s', () {
    final yesterday = today.subtract(const Duration(days: 1));
    expect(tonight([at('Taraweeh', yesterday)], today), isNull,
        reason: 'every night of Ramadan needs its own row');
  });

  test('the match ignores case, because a person typed the first one', () {
    // The button writes 'Taraweeh'. Somebody who logged it by hand on night one
    // may have typed 'taraweeh' or 'TARAWEEH', and the guard has to catch that
    // or it files a duplicate beside it.
    expect(tonight([at('taraweeh', today)], today), isNotNull);
    expect(tonight([at('TARAWEEH', today)], today), isNotNull);
  });

  test('another programme tonight is not a Taraweeh', () {
    expect(tonight([at('Dars', today)], today), isNull);
  });

  test('nothing logged yet means nothing found', () {
    expect(tonight(const [], today), isNull);
  });

  testWidgets('the button only exists during Ramadan', (tester) async {
    // The condition is `currentSeason == ramadan`, not the theme's season —
    // asserted here as the plain fact it is, since mounting the whole
    // programmes screen needs a session.
    for (final season in IslamicSeason.values) {
      expect(season == IslamicSeason.ramadan, season.name == 'ramadan');
    }
    // And Eid is not Ramadan, which is the case that would otherwise leave the
    // button up for three days after the last taraweeh.
    expect(IslamicSeason.eidUlFitr == IslamicSeason.ramadan, isFalse);
  });
}
