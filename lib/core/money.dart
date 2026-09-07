import 'package:intl/intl.dart';

/// Money, formatted the way the Finance screens show it.
///
/// One formatter for the whole app so a figure reads identically on the
/// dashboard, in a list and in the monthly report — a balance that renders
/// three different ways is a balance people stop trusting.
///
/// No decimals: the org's books are kept in whole rupees, and two trailing
/// zeros on every line makes a column of figures harder to scan, not easier.
/// Amounts are still STORED as NUMERIC(10,2) — this is display only.
final _pkr = NumberFormat('#,##0', 'en');

/// `PKR 61,985`. Negative values keep the sign in front of the number:
/// `PKR -4,500`, never `PKR (4,500)`.
String pkr(num? amount) => 'PKR ${_pkr.format(amount ?? 0)}';

/// The number alone, for places that already say PKR in a label.
String amountOnly(num? amount) => _pkr.format(amount ?? 0);

/// `↑ 23%` / `↓ 12%` / `—`, for the donation velocity card.
///
/// Returns null when there is nothing to compare against: last week zero and
/// this week positive is not "up 100%", it is the first week. Saying nothing
/// beats inventing a percentage.
/// [isUp] is null when the figure is LEVEL — it is deliberately three-state.
///
/// ⚠️ IT USED TO RETURN `isUp: true` FOR "level", so every caller that draws an
/// arrow or picks a colour from it rendered a **green up-arrow next to the word
/// "level"**. A record with two states cannot describe three, and the missing
/// one is the state a flat month is actually in.
({String label, bool? isUp})? trend(num current, num previous) {
  if (previous <= 0) return null;
  final change = ((current - previous) / previous * 100).round();
  if (change == 0) return (label: 'level', isUp: null);
  return (label: '${change.abs()}%', isUp: change > 0);
}

/// What an editable amount field should be seeded with.
///
/// ⚠️ THIS EXISTS BECAUSE `toStringAsFixed(0)` SILENTLY DESTROYED PAISA —
/// bugv2 FEAT-A-01, in five places.
///
/// Every money field in Finance accepts decimals: the keyboards are
/// `numberWithOptions(decimal: true)` and no validator checks integer-ness, so
/// an Aanat gift of 1500.50 or a split expense line of 333.33 is a real entry.
/// Every sheet that PRE-FILLED one for editing did it with
/// `.toStringAsFixed(0)`, which showed "1501". Reopen an entry to correct an
/// unrelated field — a date, a note, another split line — and if you do not
/// notice the amount has changed, Save writes the rounded figure back and the
/// fraction is gone for good.
///
/// ⚠️ NOT `pkr()` OR `amountOnly()`. Those are for DISPLAY and add thousands
/// separators, which is exactly wrong in a text field: "1,500.50" fails the
/// numeric parse on the way back in. This is the raw figure, with the decimal
/// part kept only when there is one.
///
/// Whole values keep their plain form — "1500", not "1500.00" — because a
/// trailing ".00" on every field is noise, and typing over it is how a
/// deliberate whole number becomes a typo.
String moneyFieldText(num? amount) {
  if (amount == null || amount == 0) return '';
  // `1500.0` is whole; `1500.5` is not. `toString()` on a whole double gives
  // "1500.0", which reads as an editing artefact rather than a number.
  if (amount == amount.roundToDouble()) return amount.toInt().toString();
  // Two places is the currency's resolution — anything beyond it is float
  // noise from a split, not something anybody typed.
  return amount.toStringAsFixed(2);
}
