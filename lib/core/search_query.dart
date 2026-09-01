/// One matcher behind every search box in the app.
///
/// ⚠️ SIX SCREENS HAND-ROLLED THIS AND QUIETLY DISAGREED. The circle roster
/// matched a phone by raw substring, so `0300 123` found nobody; the members
/// provider digit-normalised the same query and found them. Same query, same
/// person, different answer depending on which screen you were standing on.
/// That is the bug this type exists to make impossible.
///
/// Filtering stays in Dart, over the already-loaded list, on purpose: it costs
/// no round trip, it is instant per keystroke, and it keeps working offline —
/// which the app cares about. A server search would be slower and would go
/// blank on a bad signal. Server-side search is for the one case Dart cannot
/// see, which is [searching a table this device never loaded].
class SearchQuery {
  /// Exactly what the user typed. For echoing back in "nothing matches …",
  /// so the message shows their capitals rather than our lower-cased copy.
  final String raw;

  /// Trimmed and lower-cased — what text fields are actually compared against.
  final String text;

  /// The query's digits, or empty when it has none. Phones are matched on this
  /// so `0300 123`, `+92 300 123` and `0300-123` are all the same search.
  final String digits;

  const SearchQuery._(this.raw, this.text, this.digits);

  factory SearchQuery(String raw) {
    final text = raw.trim().toLowerCase();
    return SearchQuery._(raw.trim(), text, text.replaceAll(_nonDigit, ''));
  }

  static const empty = SearchQuery._('', '', '');

  /// Hoisted: [matches] runs once per row per keystroke, and building the same
  /// pattern thousands of times is the kind of waste that only shows up on the
  /// cheap phones this runs on.
  static final _nonDigit = RegExp(r'\D');

  bool get isEmpty => text.isEmpty;
  bool get isNotEmpty => text.isNotEmpty;

  /// True when any of [fields] contains the query, or when [phone]'s digits
  /// contain the query's digits.
  ///
  /// An empty query matches everything. Every caller wants the unfiltered list
  /// before anyone types, and making each one remember to check first is how
  /// one of them forgets.
  ///
  /// Nulls in [fields] are skipped, so an optional author or a member with no
  /// phone costs the caller no `?? ''`.
  bool matches(Iterable<String?> fields, {String? phone}) {
    if (isEmpty) return true;

    for (final field in fields) {
      if (field != null && field.toLowerCase().contains(text)) return true;
    }

    // Tried in addition to the text fields, never instead: `300` is a
    // plausible name fragment and a plausible phone fragment, and someone
    // typing it means either.
    if (digits.isNotEmpty && phone != null) {
      final needle = _national(digits);
      // ⚠️ AN EMPTY NEEDLE MATCHES EVERYTHING, AND `_national` CAN PRODUCE ONE.
      // It strips a leading `0`, `92` or `0092`, so typing exactly `0`, `92` or
      // `0092` reduced the query to '' — and `''.contains('')` is true, so the
      // roster came back UNFILTERED while still showing a query. `0` is a
      // plausible first keystroke for somebody typing a phone number.
      if (needle.isEmpty) return false;
      return _national(phone.replaceAll(_nonDigit, '')).contains(needle);
    }
    return false;
  }

  /// Reduce a number to its national form.
  ///
  /// ⚠️ THE TWO SPELLINGS OF A PAKISTANI NUMBER SHARE NO SUBSTRING. The same
  /// phone is written `0300 1234567` locally and `+92 300 1234567`
  /// internationally, and the trunk `0` is exactly what `92` replaces — so
  /// `0300123` is nowhere inside `92300123`. Comparing raw digits therefore
  /// finds nothing whenever the roster and the person typing disagree about
  /// the format, which is most of the time. The code this replaces carried a
  /// comment promising it worked; it never did.
  ///
  /// Applied to both sides, so either spelling finds the other.
  ///
  /// ponytail: Pakistan-shaped, not a phone-number library. A landline whose
  /// area code genuinely starts 92 loses two digits here — harmless for
  /// substring search, wrong if this is ever reused to compare numbers for
  /// equality. Reach for libphonenumber at that point, not before.
  static String _national(String digits) {
    if (digits.startsWith('0092')) return digits.substring(4);
    if (digits.startsWith('92')) return digits.substring(2);
    if (digits.startsWith('0')) return digits.substring(1);
    return digits;
  }

  @override
  String toString() => raw;
}
