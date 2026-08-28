import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/debounce.dart';

/// [Debouncer] guards a network call — the borrower search fired one RPC per
/// keystroke before it existed. What matters is that a burst collapses to ONE
/// call carrying the LAST value, and that a disposed debouncer stays quiet.
///
/// `fake_async` rather than real sleeps: it ships with flutter_test, and four
/// tests that each wait 350ms of wall clock is a second of suite time for
/// nothing.

void main() {
  test('a burst of calls runs once, with the last value', () {
    fakeAsync((async) {
      final d = Debouncer();
      final ran = <String>[];

      for (final q in ['m', 'mu', 'muh', 'muha']) {
        d(() => ran.add(q));
        async.elapse(const Duration(milliseconds: 50));
      }
      expect(ran, isEmpty, reason: 'nothing fires mid-burst');

      async.elapse(const Duration(milliseconds: 350));
      expect(ran, ['muha'], reason: 'one call, carrying the last query');
    });
  });

  test('calls separated by more than the delay each run', () {
    fakeAsync((async) {
      final d = Debouncer();
      var n = 0;

      d(() => n++);
      async.elapse(const Duration(milliseconds: 400));
      d(() => n++);
      async.elapse(const Duration(milliseconds: 400));

      expect(n, 2);
    });
  });

  test('cancel drops a pending call', () {
    // The cleared-search-box path: the empty state must show at once rather
    // than 350ms later, so the pending call is dropped, not run early.
    fakeAsync((async) {
      final d = Debouncer();
      var ran = false;

      d(() => ran = true);
      d.cancel();
      async.elapse(const Duration(seconds: 1));

      expect(ran, isFalse);
    });
  });

  test('dispose drops a pending call', () {
    // THE ONE THAT MATTERS: a timer outliving its State calls setState on a
    // dead widget, which throws.
    fakeAsync((async) {
      final d = Debouncer();
      var ran = false;

      d(() => ran = true);
      d.dispose();
      async.elapse(const Duration(seconds: 1));

      expect(ran, isFalse);
    });
  });
}
