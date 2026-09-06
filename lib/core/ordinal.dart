/// English ordinal suffix for a non-negative whole number — "1st", "2nd",
/// "3rd", "4th", …
///
/// The 11–13 exception is the one a naive `n % 10` switch gets wrong: those
/// three end in 1, 2, 3 but still take "th" ("11th", never "11st"), because
/// English ordinals key off the last TWO digits, not the last one — every
/// x11/x12/x13 takes "th", not just 11/12/13 themselves (111th, 112th, 113th).
String ordinal(int n) {
  final lastTwo = n % 100;
  if (lastTwo >= 11 && lastTwo <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}
