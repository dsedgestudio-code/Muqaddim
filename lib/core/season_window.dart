import 'package:hijri/hijri_calendar.dart';

import 'islamic_calendar.dart';

/// What the Nazim has declared, if anything. Nulls mean "nobody said".
typedef SeasonDeclarations = ({
  DateTime? ramadanStart,
  DateTime? eidUlFitr,
  DateTime? eidUlAdha,
});

const SeasonDeclarations noDeclarations =
    (ramadanStart: null, eidUlFitr: null, eidUlAdha: null);

/// Midnight on the same day — every comparison here is by DAY, never by
/// instant. A season does not begin at the hour somebody opened the app.
///
/// ⚠️ EVERY `.add(Duration(days: n))` BELOW IS WRAPPED IN THIS, AND IT IS NOT
/// TIDINESS. `Duration` is absolute elapsed time; a local `DateTime` crossing
/// a daylight-saving boundary therefore lands an hour either side of midnight
/// rather than on it. The comparisons here are `isBefore` against a midnight,
/// so an hour's drift is a whole DAY's difference at the boundary — the app
/// would keep somebody in Ramadan on Eid morning, or start it a day early.
///
/// Pakistan has observed no DST since 2009, but this reads the DEVICE's
/// timezone, and the device belongs to whoever is holding it. The Ramadan seed
/// test caught this on a machine in Pacific time.
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// The Gregorian day a Hijri date falls on, per the Umm al-Qura tables.
DateTime _tabular(int year, int month, int day) {
  final g = HijriCalendar().hijriToGregorian(year, month, day);
  return DateTime(g.year, g.month, g.day);
}

/// ⚠️ PLUS ONE DAY, AND IT IS THE OWNER'S INSTRUCTION, NOT A FUDGE.
///
/// The tables are Umm al-Qura. Pakistan follows local sighting and usually
/// begins a day later, so an app that trusts the tables is wrong here roughly
/// every other year — and being wrong means saying "Eid Mubarak" to somebody
/// who is still fasting.
///
/// The Nazim's declaration overrides this entirely. This is only what happens
/// when nobody declared: the day the halqa most likely actually keeps.
const Duration _sightingLag = Duration(days: 1);

/// ⚠️ HOW A DECLARATION IS TIED TO ITS YEAR.
///
/// A declaration is a bare date in `org_settings`; it does not say which
/// Ramadan it meant. Left unbounded, LAST year's declaration would be tried
/// against this year's window, never match, and silently disable the fallback
/// — so a halqa that declared once would get no season ever again.
///
/// A declaration counts for the year whose predicted date it sits near. Six
/// weeks is far wider than sighting can move a date and far narrower than the
/// eleven months to the next one, so it cannot be ambiguous.
const Duration _declarationReach = Duration(days: 45);

DateTime? _declaredFor(DateTime? declared, DateTime predicted) {
  if (declared == null) return null;
  final gap = declared.difference(predicted).abs();
  return gap <= _declarationReach ? _day(declared) : null;
}

/// The Ramadan that [now] falls in — start and end — or null if it is not
/// Ramadan.
///
/// ⚠️ THE SAME ARITHMETIC AS [seasonFor], NOT A SECOND COPY OF IT. The sehri
/// alarm needs the window itself, not merely "is it Ramadan", because it arms a
/// week ahead and must stop at the last night rather than ringing on Eid
/// morning. Both call [_ramadanWindow] so there is one place where a Ramadan
/// begins and ends.
(DateTime start, DateTime end)? ramadanWindowFor(
  DateTime now,
  SeasonDeclarations decl,
) {
  final today = _day(now);
  final thisYear = HijriCalendar.fromDate(today).hYear;

  for (final y in [thisYear - 1, thisYear, thisYear + 1]) {
    final (start, end) = _ramadanWindow(y, decl);
    if (!today.isBefore(start) && today.isBefore(end)) return (start, end);
  }
  return null;
}

/// Where one Hijri year's Ramadan starts and ends, the Nazim's word first.
(DateTime start, DateTime end) _ramadanWindow(int y, SeasonDeclarations decl) {
  final predictedStart = _day(_tabular(y, 9, 1).add(_sightingLag));
  final start =
      _declaredFor(decl.ramadanStart, predictedStart) ?? predictedStart;

  final predictedFitr = _day(_tabular(y, 10, 1).add(_sightingLag));
  // Eid ul-Fitr IS the end of Ramadan, derived from the start — see the note
  // in [seasonFor] about the two overlapping when they were resolved apart.
  final end = _declaredFor(decl.eidUlFitr, predictedFitr) ??
      _day(start.add(Duration(days: HijriCalendar().getDaysInMonth(y, 9))));

  return (start, end);
}

/// What season [now] falls in, given what the Nazim has declared.
///
/// ── ⚠️ THE EIDS ARE TESTED FIRST, AND THE ORDER MATTERS ───────────────────
/// `seasonOf` in `islamic_calendar.dart` records the same rule: 1 Shawwal ends
/// Ramadan and begins Eid ul-Fitr, so asking "is it Ramadan" first is right on
/// the 30th and wrong on the 1st.
///
/// ── ⚠️ RAMADAN'S END COMES FROM ITS START, NOT FROM THE TABLES ────────────
/// If the Nazim declares a start one day after the tables and the end were
/// read from the tables, Ramadan would run twenty-nine days where it should
/// run thirty — the app would announce Eid while the halqa fasts its last day.
/// So the month runs from its start for that Ramadan's own tabular LENGTH
/// (29 or 30, which varies), and a declared `eidUlFitr` overrides even that.
IslamicSeason seasonFor(DateTime now, SeasonDeclarations decl) {
  final today = _day(now);
  final thisYear = HijriCalendar.fromDate(today).hYear;

  // A day in early Shawwal still belongs to the Ramadan that just ended, and a
  // day in late Dhu al-Hijjah can sit either side of the year boundary, so
  // three candidate years are checked rather than one.
  for (final y in [thisYear - 1, thisYear, thisYear + 1]) {
    // ⚠️ ONE PAIR OF DATES, DERIVED TOGETHER. The first draft resolved Eid
    // ul-Fitr from the tables in its own loop, independently of Ramadan's
    // start — so a Nazim who declared a start two days late moved Ramadan and
    // did NOT move Eid, and the two windows overlapped: the app announced Eid
    // while the halqa was still on its last fasts. The guard test caught it.
    //
    // Eid ul-Fitr IS the end of Ramadan. It is computed from the start, and
    // only a declaration of its own can move it independently.
    final (start, fitr) = _ramadanWindow(y, decl);

    // The Eid is tested BEFORE Ramadan, and the order matters: 1 Shawwal ends
    // Ramadan and begins Eid, so asking "is it Ramadan" first is right on the
    // 30th and wrong on the 1st. `seasonOf` records the same rule.
    //
    // Three days, not one — the festival days, because the greeting should not
    // vanish overnight while people are still visiting.
    if (!today.isBefore(fitr) &&
        today.isBefore(_day(fitr.add(const Duration(days: 3))))) {
      return IslamicSeason.eidUlFitr;
    }

    // Independent of Ramadan: a different month, sighted separately.
    // 10–13 Dhu al-Hijjah.
    final predictedAdha = _day(_tabular(y, 12, 10).add(_sightingLag));
    final adha = _declaredFor(decl.eidUlAdha, predictedAdha) ?? predictedAdha;
    if (!today.isBefore(adha) &&
        today.isBefore(_day(adha.add(const Duration(days: 4))))) {
      return IslamicSeason.eidUlAdha;
    }

    if (!today.isBefore(start) && today.isBefore(fitr)) {
      return IslamicSeason.ramadan;
    }
  }

  return IslamicSeason.none;
}
