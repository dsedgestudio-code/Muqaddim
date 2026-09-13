/// A count and its noun, agreeing — "1 member", "3 members", "0 members".
///
/// The dashboard header read "1 members · 1 programmes this month", which is
/// the first line a Circle In-Charge sees every morning, and a new circle sits
/// on exactly that count for as long as it has one person in it. So the case
/// that reads wrong is the case a new circle lives in.
///
/// ⚠️ THE APP ALREADY HAD THIS WRITTEN OUT BY HAND, TWELVE TIMES, AS
/// `'$n member${n == 1 ? '' : 's'}'` — and missing in twenty-three others. It
/// is here once so the next count string cannot get it wrong, and so that the
/// twelve correct ones stop being the reason nobody noticed the rest.
///
/// Zero takes the plural: English says "0 members", and a `n > 1` test is the
/// mistake that produces "0 member".
///
/// [many] is for the nouns English does not build with an `s` — "categories",
/// "copies", "boxes". Given, never guessed: a rule that inflects `category` to
/// `categories` also inflects `monkey` to `monkies`, and this app has no need
/// for a stemmer.
String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// The noun alone, without the count — for a sentence that has already said
/// the number, or says it somewhere else in the line.
String pluralWord(int n, String one, [String? many]) =>
    n == 1 ? one : (many ?? '${one}s');
