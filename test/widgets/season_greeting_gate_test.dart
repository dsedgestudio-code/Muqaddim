import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/features/shared/season_greeting.dart';

/// Once a year, per person, per season.
///
/// ── ⚠️ WHY PER PERSON ─────────────────────────────────────────────────────
/// Every device in this organisation is shared — a pocket has one handset in
/// the field, and testing happens on whatever phone is nearest. That is the
/// whole reason `adhan.<uid>.<prayer>` exists. A device-wide key here would
/// mean the first person to open the app on a handset on the first morning of
/// Ramadan spends the greeting for everybody else who uses it.
void main() {
  setUp(() => SeasonGreetingGate.debugStore = {});
  tearDown(() => SeasonGreetingGate.debugStore = null);

  test('the first claim wins and the second does not', () {
    expect(SeasonGreetingGate.claim(IslamicSeason.ramadan, 1448, uid: 'a'),
        isTrue);
    expect(SeasonGreetingGate.claim(IslamicSeason.ramadan, 1448, uid: 'a'),
        isFalse);
  });

  test('two people on one phone each get their own', () {
    expect(SeasonGreetingGate.claim(IslamicSeason.ramadan, 1448, uid: 'a'),
        isTrue);
    expect(
      SeasonGreetingGate.claim(IslamicSeason.ramadan, 1448, uid: 'b'),
      isTrue,
      reason: 'a device-wide key would have spent B\'s greeting on A',
    );
  });

  test('next year is a new season', () {
    expect(SeasonGreetingGate.claim(IslamicSeason.ramadan, 1448, uid: 'a'),
        isTrue);
    expect(SeasonGreetingGate.claim(IslamicSeason.ramadan, 1449, uid: 'a'),
        isTrue);
  });

  test('Eid after Ramadan is its own greeting', () {
    expect(SeasonGreetingGate.claim(IslamicSeason.ramadan, 1448, uid: 'a'),
        isTrue);
    expect(SeasonGreetingGate.claim(IslamicSeason.eidUlFitr, 1448, uid: 'a'),
        isTrue);
    // ⚠️ AND IT REPLACES THE RAMADAN CLAIM, WHICH IS FINE AND DELIBERATE.
    // One key per person holds the last season greeted. Ramadan cannot recur
    // in the same Hijri year, so the only thing this forgets is a season that
    // is already over.
    expect(SeasonGreetingGate.claim(IslamicSeason.eidUlFitr, 1448, uid: 'a'),
        isFalse);
  });

  test('there is no greeting for an ordinary month', () {
    expect(SeasonGreetingGate.claim(IslamicSeason.none, 1448, uid: 'a'),
        isFalse);
  });

  test('nobody signed in claims nothing', () {
    // The trigger waits for a profile, but the gate must not depend on that
    // being true — a claim under a null uid would be spent on nobody.
    expect(SeasonGreetingGate.claim(IslamicSeason.ramadan, 1448), isFalse);
    expect(SeasonGreetingGate.debugStore, isEmpty);
  });
}
