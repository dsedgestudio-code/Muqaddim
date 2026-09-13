/// The Islamic calendar facts the app needs, as plain logic.
///
/// Separate from the screens on purpose: this is the part with real rules in
/// it — which day is Eid, how long a Hijri month is, where the month starts in
/// a week grid — and it must be testable without a plugin, a widget or a
/// clock. Everything here takes the date as an argument; nothing reads
/// `DateTime.now()` on its own.
///
/// Fully offline (rule 14). `hijri` is a lookup table over the Umm al-Qura
/// data, so none of this touches the network.
library;

import 'package:hijri/hijri_calendar.dart';

/// A day of religious significance the UI reacts to.
enum IslamicSeason {
  ramadan,
  eidUlFitr,
  eidUlAdha,
  none;

  bool get isEid => this == eidUlFitr || this == eidUlAdha;

  /// The greeting shown when this season is detected. Empty for [none], which
  /// callers should never render.
  String get greeting => switch (this) {
        IslamicSeason.ramadan => 'Ramadan Mubarak',
        IslamicSeason.eidUlFitr => 'Eid Mubarak',
        IslamicSeason.eidUlAdha => 'Eid Mubarak',
        IslamicSeason.none => '',
      };

  String get subtitle => switch (this) {
        IslamicSeason.ramadan => 'May your fasts be accepted.',
        IslamicSeason.eidUlFitr => 'Eid ul-Fitr',
        IslamicSeason.eidUlAdha => 'Eid ul-Adha',
        IslamicSeason.none => '',
      };
}

/// Hijri month numbers, so the rules below read as rules rather than integers.
abstract final class HijriMonth {
  static const muharram = 1;
  static const ramadan = 9;
  static const shawwal = 10;
  static const dhuAlHijjah = 12;
}

/// What today is, religiously.
///
/// ⚠️ EID IS CHECKED BEFORE RAMADAN, AND THE ORDER MATTERS. 1 Shawwal ends
/// Ramadan and begins Eid ul-Fitr; testing "is it Ramadan" first would be
/// right on the 30th and wrong on the 1st.
///
/// Eid ul-Fitr runs 1–3 Shawwal and Eid ul-Adha 10–13 Dhu al-Hijjah — the
/// festival days, not the single first day, because the greeting should not
/// vanish overnight while people are still visiting.
IslamicSeason seasonOf(HijriCalendar date) {
  if (date.hMonth == HijriMonth.shawwal && date.hDay <= 3) {
    return IslamicSeason.eidUlFitr;
  }
  if (date.hMonth == HijriMonth.dhuAlHijjah &&
      date.hDay >= 10 &&
      date.hDay <= 13) {
    return IslamicSeason.eidUlAdha;
  }
  if (date.hMonth == HijriMonth.ramadan) return IslamicSeason.ramadan;
  return IslamicSeason.none;
}

/// Convenience for the common case.
IslamicSeason seasonToday([DateTime? now]) =>
    seasonOf(HijriCalendar.fromDate(now ?? DateTime.now()));

/// One cell of a Hijri month grid. A [day] of null is a leading blank before
/// the 1st, so the first of the month lands under the right weekday.
typedef HijriCell = ({int? day, DateTime? gregorian});

/// A month laid out for a calendar grid, Monday-first.
///
/// ⚠️ THE LEADING BLANKS ARE THE WHOLE POINT. A Hijri month can start on any
/// weekday, so rendering 1..30 straight into a 7-wide grid puts every date in
/// the wrong column. `DateTime.weekday` is 1=Monday..7=Sunday, so subtracting
/// one gives the number of blanks for a Monday-first grid directly.
///
/// Each cell carries its Gregorian date too, so a caller can mark today
/// without converting back.
List<HijriCell> hijriMonthGrid(int year, int month) {
  final cal = HijriCalendar();
  final days = cal.getDaysInMonth(year, month);
  final firstWeekday = cal.hijriToGregorian(year, month, 1).weekday;

  return [
    for (var i = 1; i < firstWeekday; i++) (day: null, gregorian: null),
    for (var d = 1; d <= days; d++)
      (day: d, gregorian: cal.hijriToGregorian(year, month, d)),
  ];
}

/// The month before [month] of [year], wrapping the year at Muharram.
(int year, int month) previousHijriMonth(int year, int month) =>
    month == HijriMonth.muharram
        ? (year - 1, HijriMonth.dhuAlHijjah)
        : (year, month - 1);

/// The month after [month] of [year], wrapping the year at Dhu al-Hijjah.
(int year, int month) nextHijriMonth(int year, int month) =>
    month == HijriMonth.dhuAlHijjah
        ? (year + 1, HijriMonth.muharram)
        : (year, month + 1);

/// Month names in Arabic script, indexed by Hijri month number.
///
/// Hardcoded rather than taken from `hijri`'s Arabic locale: switching that
/// package's language also switches its DIGITS to Eastern Arabic numerals,
/// which would change every number on the screen as a side effect of wanting
/// one label.
const Map<int, String> hijriMonthArabic = {
  1: 'مُحَرَّم',
  2: 'صَفَر',
  3: 'رَبيع الأوّل',
  4: 'رَبيع الثاني',
  5: 'جُمادى الأولى',
  6: 'جُمادى الآخرة',
  7: 'رَجَب',
  8: 'شَعْبان',
  9: 'رَمَضان',
  10: 'شَوّال',
  11: 'ذو القعدة',
  12: 'ذو الحجة',
};

/// A fixed observance in the Hijri year.
///
/// ⚠️ SIX, AND ONLY THE ONES NO SCHOOL DISPUTES. This app belongs to a real
/// religious organisation, and a calendar that asserts a contested observance
/// is worse than one that names fewer. These six are agreed across schools and
/// fixed by the calendar itself, not by sighting or by local custom:
/// the new year, Ashura, the start of Ramadan, both Eids, and the Day of
/// Arafah.
///
/// Deliberately absent, pending the organisation's own position: 12 Rabi'
/// al-Awwal (Mawlid), 15 Sha'ban (Shab-e-Barat), 27 Rajab (Isra and Mi'raj),
/// and 27 Ramadan as Laylat al-Qadr — the last because it is sought among the
/// odd nights of the final ten rather than fixed to one date, so naming a
/// single night would be teaching something the sources do not.
typedef IslamicOccasion = ({String name, String arabic, int month, int day});

const List<IslamicOccasion> islamicOccasions = [
  (name: 'Islamic New Year', arabic: 'رأس السنة', month: 1, day: 1),
  (name: 'Ashura', arabic: 'عاشوراء', month: 1, day: 10),
  (name: 'Ramadan begins', arabic: 'رَمَضان', month: 9, day: 1),
  (name: 'Eid ul-Fitr', arabic: 'عيد الفطر', month: 10, day: 1),
  (name: 'Day of Arafah', arabic: 'يوم عرفة', month: 12, day: 9),
  (name: 'Eid ul-Adha', arabic: 'عيد الأضحى', month: 12, day: 10),
];

/// One upcoming observance, dated.
typedef UpcomingOccasion = ({
  IslamicOccasion occasion,
  DateTime gregorian,
  int daysAway,
});

/// The next [limit] observances on or after [from], soonest first.
///
/// ⚠️ IT LOOKS INTO NEXT HIJRI YEAR TOO, AND THAT IS THE WHOLE DIFFICULTY.
/// Asking only this year's list empties the section as the year runs out — by
/// Dhu al-Hijjah there is nothing left in it, which is exactly when somebody
/// is most likely to be looking for what comes next. Two years are generated
/// and the past is dropped, so the list is never short.
///
/// [from] is compared by DAY, not by instant: an observance happening today is
/// "in 0 days" and stays in the list until tomorrow, rather than disappearing
/// at whatever hour this happens to be called.
List<UpcomingOccasion> upcomingOccasions(DateTime from, {int limit = 4}) {
  final today = DateTime(from.year, from.month, from.day);
  final thisHijriYear = HijriCalendar.fromDate(today).hYear;
  final cal = HijriCalendar();

  final all = <UpcomingOccasion>[];
  for (final y in [thisHijriYear, thisHijriYear + 1]) {
    for (final o in islamicOccasions) {
      final g = cal.hijriToGregorian(y, o.month, o.day);
      final day = DateTime(g.year, g.month, g.day);
      if (day.isBefore(today)) continue;
      all.add((
        occasion: o,
        gregorian: day,
        daysAway: day.difference(today).inDays,
      ));
    }
  }

  all.sort((a, b) => a.gregorian.compareTo(b.gregorian));
  return all.take(limit).toList();
}

/// The observances falling inside one Hijri month, keyed by day.
///
/// ── ⚠️ QUIET ON PURPOSE — THE OWNER'S WORD WAS "LOW CONFIDENCE" ───────────
/// These dates come from the Umm al-Qura tables. Pakistan follows local
/// sighting, so a date here can be a day out from the one actually observed.
/// That is why the grid marks these softly and why the strong treatments stay
/// reserved for facts the device knows for certain — which day is today, and
/// which day is a Friday.
///
/// ── ⚠️ LAYLAT AL-QADR IS A SPAN, NOT A DATE ───────────────────────────────
/// It is sought among the odd nights of the last ten, so marking 27 Ramadan
/// alone would be teaching something the sources do not. The owner's
/// instruction was to mark the ten and not pick one. Every day from the 21st
/// to the end of Ramadan carries the same label, so the grid shows a band
/// rather than a claim.
///
/// Ramadan runs 29 or 30 days depending on the year, so the end comes from
/// `getDaysInMonth` rather than an assumed 30.
Map<int, String> hijriDayMarks(int year, int month) {
  final marks = <int, String>{};

  for (final o in islamicOccasions) {
    if (o.month == month) marks[o.day] = o.name;
  }

  if (month == HijriMonth.ramadan) {
    final days = HijriCalendar().getDaysInMonth(year, month);
    for (var d = 21; d <= days; d++) {
      // Does not overwrite a named observance; nothing in islamicOccasions
      // falls in the last ten of Ramadan, and if one ever did, its own name
      // is the more specific thing to show.
      marks.putIfAbsent(d, () => 'Last ten nights');
    }
  }

  return marks;
}
