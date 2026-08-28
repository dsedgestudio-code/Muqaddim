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
({String label, bool isUp})? trend(num current, num previous) {
  if (previous <= 0) return null;
  final change = ((current - previous) / previous * 100).round();
  if (change == 0) return (label: 'level', isUp: true);
  return (label: '${change.abs()}%', isUp: change > 0);
}
