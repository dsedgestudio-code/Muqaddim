import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/widgets/daily_hadith_card.dart';

/// The hadith is picked by arithmetic rather than by `Random()` precisely so
/// that it can be checked. Two properties carry the whole feature: it must not
/// move during a day, and it must not be the same for everybody.
void main() {
  final all = (json.decode(
    File('assets/content/hadiths.json').readAsStringSync(),
  )['hadiths'] as List);

  test('the real file is loaded and tagged', () {
    expect(all.length, greaterThan(50));
    expect(
      all.every((h) => (h as Map)['category'] != null),
      isTrue,
      reason: 'the rotation is by category — an untagged entry breaks it',
    );
  });

  test('the same person on the same day always gets the same hadith', () {
    final a = pickHadith(all, dayOfYear: 200, seed: hadithSeed('user-abc'));
    final b = pickHadith(all, dayOfYear: 200, seed: hadithSeed('user-abc'));
    expect(a!['id'], b!['id']);
  });

  test('the seed does not depend on Dart String.hashCode', () {
    // Recomputed by hand. If someone swaps the body for `userId.hashCode`,
    // this fails — and the symptom in the app would be a hadith that changes
    // on every restart, which nobody would think to test for.
    var expected = 0;
    for (final c in 'user-abc'.codeUnits) {
      expected = (expected + c) % 100003;
    }
    expect(hadithSeed('user-abc'), expected);
  });

  test('two people on the same day usually differ', () {
    final seeds = [
      for (var i = 0; i < 40; i++) hadithSeed('11111111-2222-3333-4444-$i'),
    ];
    final picked = {
      for (final s in seeds) pickHadith(all, dayOfYear: 100, seed: s)!['id'],
    };
    // Not "all differ" — with 100 hadiths and 40 people, collisions are
    // expected and fine. What would be wrong is one hadith for everyone.
    expect(picked.length, greaterThan(5));
  });

  test('one person moves through categories across days', () {
    final seed = hadithSeed('user-abc');
    final cats = {
      for (var d = 0; d < 9; d++)
        pickHadith(all, dayOfYear: d, seed: seed)!['category'],
    };
    expect(cats.length, greaterThan(1),
        reason: 'a reader stuck in one category for nine days is the bug '
            'this rotation exists to prevent');
  });

  test('an empty list yields null rather than throwing', () {
    expect(pickHadith(const [], dayOfYear: 5, seed: 7), isNull);
  });

  test('untagged entries still produce a hadith', () {
    final untagged = [
      {'id': 1, 'english_meaning': 'one'},
      {'id': 2, 'english_meaning': 'two'},
    ];
    expect(pickHadith(untagged, dayOfYear: 3, seed: 11), isNotNull);
  });

  test('no seed or day can index off the end of the list', () {
    for (final d in [0, 1, 364, 365, 100000]) {
      for (final s in [0, 1, 99999, 100002]) {
        expect(pickHadith(all, dayOfYear: d, seed: s), isNotNull);
      }
    }
  });
}
