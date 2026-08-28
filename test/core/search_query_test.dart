import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/search_query.dart';

/// [SearchQuery] exists because six screens hand-rolled matching and
/// disagreed. These pin the behaviour they now all share — in particular the
/// phone rule, which is the one they got different answers on: the circle
/// roster compared the raw string, so `0300 123` found nobody, while the
/// members provider compared digits and found them.

void main() {
  group('text', () {
    test('matches case-insensitively, anywhere in the field', () {
      final q = SearchQuery('HAR');
      expect(q.matches(['Harry Potter']), isTrue);
      expect(q.matches(['Haruki Murakami']), isTrue);
      // Substring, not prefix — "har" is inside "Bukhari" too, and matching
      // there is correct: someone searching a catalogue means "contains".
      expect(q.matches(['Sahih Bukhari']), isTrue);
      expect(q.matches(['Riyad us-Saliheen']), isFalse);
    });

    test('any one field matching is enough', () {
      final q = SearchQuery('maududi');
      expect(q.matches(['Tafheem-ul-Quran', 'Maududi']), isTrue);
    });

    test('null fields are skipped, not treated as empty strings', () {
      // A book with no author, a member with no scope label.
      expect(SearchQuery('x').matches([null, null]), isFalse);
      expect(SearchQuery('x').matches([null, 'xyz']), isTrue);
    });

    test('surrounding whitespace is not part of the search', () {
      expect(SearchQuery('  ali  ').matches(['Ali Raza']), isTrue);
    });
  });

  group('empty query', () {
    test('matches everything, so callers need no isEmpty check', () {
      // Every screen wants the unfiltered list before anyone types. Making
      // each one remember to check first is how one of them forgets.
      expect(SearchQuery('').matches(['anything']), isTrue);
      expect(SearchQuery('   ').matches([null]), isTrue);
      expect(SearchQuery.empty.matches(const []), isTrue);
    });

    test('whitespace only is empty', () {
      expect(SearchQuery(' \t ').isEmpty, isTrue);
      expect(SearchQuery('a').isNotEmpty, isTrue);
    });
  });

  group('phone', () {
    test('formatting on either side is ignored', () {
      expect(
        SearchQuery('0300-123').matches(['Ali'], phone: '0300 123 4567'),
        isTrue,
      );
    });

    test('the local and international spellings find each other', () {
      // THE BUG THIS TYPE WAS BUILT FOR. `0300123` is nowhere inside
      // `92300123` — the trunk 0 is what the 92 replaces — so comparing raw
      // digits found nothing whenever the roster and the searcher disagreed
      // about the format.
      expect(
        SearchQuery('0300 123').matches(['Ali Raza'], phone: '+92300123'),
        isTrue,
      );
      // And the other way round: a roster stored locally, searched globally.
      expect(
        SearchQuery('+92 300 1234').matches(['Ali'], phone: '0300 1234567'),
        isTrue,
      );
      expect(
        SearchQuery('00923001234').matches(['Ali'], phone: '03001234567'),
        isTrue,
      );
    });

    test('a wrong number still does not match', () {
      expect(
        SearchQuery('0999').matches(['Ali Raza'], phone: '+92300123'),
        isFalse,
      );
    });

    test('no phone on the record is not a match, and does not throw', () {
      expect(SearchQuery('0300').matches(['Ali'], phone: null), isFalse);
    });

    test('a digit query is tried against names too, not only phones', () {
      // Someone typing "300" may mean a name; both are tried.
      expect(SearchQuery('300').matches(['Room 300'], phone: null), isTrue);
    });

    test('a text query never reaches the phone comparison', () {
      // "ali" has no digits, so an all-digit phone cannot accidentally match.
      expect(SearchQuery('ali').matches(['Bilal'], phone: '0300123'), isFalse);
    });
  });

  group('raw', () {
    test('keeps what was typed, for echoing back in empty states', () {
      // "Nothing matches "Harry"" — their capitals, not our lower-cased copy.
      final q = SearchQuery('  Harry  ');
      expect(q.raw, 'Harry');
      expect(q.text, 'harry');
      expect('$q', 'Harry');
    });
  });
}
