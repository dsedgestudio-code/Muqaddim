import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/prayer_log_provider.dart';

/// The arithmetic behind the optimistic prayer tick — SUGGESTIONS 3C-6.
///
/// The tick now moves before the network is touched, and a failed write puts
/// the previous set back. That rollback is only honest if the change was
/// exactly reversible, so this asserts the property the whole design rests on
/// rather than trusting it.
void main() {
  test('ticking adds, unticking removes', () {
    expect(nextPrayerSet({'fajr'}, 'asr', prayed: true), {'fajr', 'asr'});
    expect(nextPrayerSet({'fajr', 'asr'}, 'asr', prayed: false), {'fajr'});
  });

  test('a toggle and its undo return to the start — what rollback relies on',
      () {
    for (final start in [
      <String>{},
      {'fajr'},
      {'asr'},
      {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'},
    ]) {
      // ⚠️ THE DIRECTION IS DERIVED, NOT CHOSEN. `prayer_check_card` calls
      // `setPrayer(p, prayed: !was)` — a toggle always opposes what is there.
      // An earlier version of this test picked the direction freely and
      // failed, correctly: ticking something already ticked and then
      // unticking it does NOT return to the start, and no real tap does that.
      final prayed = !start.contains('asr');

      final changed = nextPrayerSet(start, 'asr', prayed: prayed);
      final back = nextPrayerSet(changed, 'asr', prayed: !prayed);

      expect(back, start,
          reason: 'toggling asr and undoing it did not return to $start — a '
              'failed write would restore the wrong day');
    }
  });

  test('it does not mutate the set it was given', () {
    // `state` holds the old set. Mutating it in place would change the value
    // Riverpod compares against, and the rebuild would be skipped — the tick
    // would move in memory and not on screen.
    final original = {'fajr'};
    final next = nextPrayerSet(original, 'asr', prayed: true);

    expect(original, {'fajr'});
    expect(next, {'fajr', 'asr'});
    expect(identical(original, next), isFalse);
  });

  test('ticking something already ticked is a no-op, not a duplicate', () {
    // The write path uses `ignoreDuplicates`, so a double tap is harmless
    // server-side. The local set has to agree.
    expect(nextPrayerSet({'asr'}, 'asr', prayed: true), {'asr'});
    expect(nextPrayerSet({'fajr'}, 'asr', prayed: false), {'fajr'});
  });
}
