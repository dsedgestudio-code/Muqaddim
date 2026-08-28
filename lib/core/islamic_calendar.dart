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
