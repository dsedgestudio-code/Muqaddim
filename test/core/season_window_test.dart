import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

import 'package:muqaddim/core/islamic_calendar.dart';
import 'package:muqaddim/core/season_window.dart';

/// When the app thinks it is Ramadan, and who decides.
///
/// ── WHY THIS IS NOT `seasonOf()` ──────────────────────────────────────────
///
/// `seasonOf` reads the Umm al-Qura tables and is right about what the tables
/// say. Pakistan follows LOCAL SIGHTING and usually begins a day later, so the
/// tables alone put the app a day ahead roughly every other year — saying "Eid
/// Mubarak" to somebody still fasting, which is the app being wrong about the
/// one thing the month is for.
///
/// The owner's rule: the Nazim declares it; if he never does, it shifts to the
/// predicted date plus one day.
void main() {
  final cal = HijriCalendar();
  DateTime tabular(int y, int m, int d) {
    final g = cal.hijriToGregorian(y, m, d);
    return DateTime(g.year, g.month, g.day);
  }

  final y = HijriCalendar.fromDate(DateTime(2026, 9, 13)).hYear;
  final predictedStart = tabular(y, 9, 1);
  final ramadanDays = cal.getDaysInMonth(y, 9);

  group('nobody declared anything', () {
    test('the predicted first day of Ramadan is still ordinary', () {
      // Pakistan has not begun yet. The tables say Ramadan; the halqa does not.
      expect(seasonFor(predictedStart, noDeclarations), IslamicSeason.none);
    });

    test('the day after the prediction, it is Ramadan', () {
      expect(
        seasonFor(predictedStart.add(const Duration(days: 1)), noDeclarations),
        IslamicSeason.ramadan,
      );
    });

    test('Ramadan runs its own length, not a fixed thirty', () {
      final start = predictedStart.add(const Duration(days: 1));
      expect(seasonFor(start.add(Duration(days: ramadanDays - 1)),
          noDeclarations), IslamicSeason.ramadan);
      // The day the month ends is Eid, not an ordinary day and not Ramadan.
      expect(seasonFor(start.add(Duration(days: ramadanDays)), noDeclarations),
          isNot(IslamicSeason.ramadan));
    });

    test('the middle of an ordinary month is ordinary', () {
      expect(seasonFor(DateTime(2026, 9, 13), noDeclarations),
          IslamicSeason.none);
    });
  });

  group('the Nazim declares', () {
    test('his date wins over the prediction', () {
      // He sights two days after the tables, not one.
      final declared = predictedStart.add(const Duration(days: 2));
      final decl = (
        ramadanStart: declared,
        eidUlFitr: null,
        eidUlAdha: null
      );

      // The fallback day is no longer Ramadan — his word moved it.
      expect(seasonFor(predictedStart.add(const Duration(days: 1)), decl),
          IslamicSeason.none);
      expect(seasonFor(declared, decl), IslamicSeason.ramadan);
    });

    test('Ramadan still runs its full length from HIS start', () {
      // ⚠️ THE BUG THIS GUARDS. Reading the END from the tables while the
      // START came from a declaration cuts the month short — the app would
      // announce Eid while the halqa fasts its last day.
      final declared = predictedStart.add(const Duration(days: 2));
      final decl = (
        ramadanStart: declared,
        eidUlFitr: null,
        eidUlAdha: null
      );

      expect(seasonFor(declared.add(Duration(days: ramadanDays - 1)), decl),
          IslamicSeason.ramadan);
    });

    test('a declared Eid ends Ramadan, even early', () {
      final start = predictedStart.add(const Duration(days: 1));
      final earlyEid = start.add(const Duration(days: 29));
      final decl = (
        ramadanStart: null,
        eidUlFitr: earlyEid,
        eidUlAdha: null
      );

      expect(seasonFor(earlyEid.subtract(const Duration(days: 1)), decl),
          IslamicSeason.ramadan);
      expect(seasonFor(earlyEid, decl), IslamicSeason.eidUlFitr);
    });

    test('Eid is three days, then it is over', () {
      final eid = tabular(y, 10, 1).add(const Duration(days: 1));
      expect(seasonFor(eid, noDeclarations), IslamicSeason.eidUlFitr);
      expect(seasonFor(eid.add(const Duration(days: 2)), noDeclarations),
          IslamicSeason.eidUlFitr);
      expect(seasonFor(eid.add(const Duration(days: 3)), noDeclarations),
          IslamicSeason.none);
    });
  });

  group('a declaration belongs to one year', () {
    test('last year\'s declaration does not disable this year\'s fallback', () {
      // ⚠️ THE FAILURE THIS EXISTS FOR. A declaration is a bare date and does
      // not say which Ramadan it meant. Honoured unconditionally, a leftover
      // from last year would be tried against this year, never match, and
      // silently leave the halqa with no season at all — for ever.
      final lastYear = tabular(y - 1, 9, 1).add(const Duration(days: 1));
      final decl = (
        ramadanStart: lastYear,
        eidUlFitr: null,
        eidUlAdha: null
      );

      expect(
        seasonFor(predictedStart.add(const Duration(days: 1)), decl),
        IslamicSeason.ramadan,
        reason: 'a stale declaration must fall back, not blank the season',
      );
    });

    test('a declaration a few days off its prediction still counts', () {
      // Sighting moves a date by a day or two, never by weeks.
      for (final offset in [-1, 0, 1, 2, 3]) {
        final declared = predictedStart.add(Duration(days: offset));
        final decl = (
          ramadanStart: declared,
          eidUlFitr: null,
          eidUlAdha: null
        );
        expect(seasonFor(declared, decl), IslamicSeason.ramadan,
            reason: 'offset $offset');
      }
    });
  });

  test('Eid ul-Adha is four days and does not collide with Ramadan', () {
    final adha = tabular(y, 12, 10).add(const Duration(days: 1));
    expect(seasonFor(adha, noDeclarations), IslamicSeason.eidUlAdha);
    expect(seasonFor(adha.add(const Duration(days: 3)), noDeclarations),
        IslamicSeason.eidUlAdha);
    expect(seasonFor(adha.add(const Duration(days: 4)), noDeclarations),
        IslamicSeason.none);
  });
}
