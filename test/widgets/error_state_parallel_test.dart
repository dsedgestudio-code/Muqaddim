import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/widgets/error_state.dart';

/// `financeAttention` and `preCloseChecks` now await a RECORD of futures rather
/// than four futures in turn. That is faster, and it changes what a failure
/// *is*: one of those futures throwing no longer reaches Riverpod as the
/// PostgrestException itself but wrapped in a `ParallelWaitError`.
///
/// [ErrorState.fromError] classifies by searching the error's text, so the
/// question is whether the cause still survives into that text. If it does not,
/// an RLS refusal on the Finance dashboard would stop saying "You do not have
/// access" and start saying "That did not load" — the generic wording, on the
/// one screen where a permissions problem is most likely and most confusing.
///
/// This is the check for that. It is offline and it is about wording, but the
/// bug it guards is the same shape as the four that reached the owner's device:
/// the database says one thing and the client shows another.
void main() {
  /// Builds the error the runtime actually produces: a record `.wait` where
  /// one member threw and the others returned.
  Future<Object> parallelFailure(Object cause) async {
    try {
      await (
        Future<int>.value(1),
        Future<int>.error(cause, StackTrace.empty),
        Future<int>.value(3),
      ).wait;
      fail('the record wait should have thrown');
    } catch (e) {
      return e;
    }
  }

  test('a wrapped failure is still a ParallelWaitError', () async {
    final e = await parallelFailure(Exception('boom'));
    expect(e, isA<ParallelWaitError>());
  });

  test('an RLS refusal inside a parallel wait still reads as denied', () async {
    final e = await parallelFailure(
        Exception('PostgrestException: permission denied for table expenses, '
            'code: 42501'));

    final state = ErrorState.fromError(e, () {});
    expect(state.title, 'You do not have access');
    // Retrying a wall never helps, and offering it is the thing this wording
    // exists to avoid.
    expect(state.canRetry, isFalse);
  });

  test('a dropped connection inside a parallel wait still reads as offline',
      () async {
    final e = await parallelFailure(
        const SocketExceptionLike('Failed host lookup: supabase.co'));

    final state = ErrorState.fromError(e, () {});
    expect(state.title, 'No connection');
  });

  test('an unrecognised failure still carries its cause into the detail',
      () async {
    final e = await parallelFailure(
        Exception('column programs.attendance_count does not exist'));

    final state = ErrorState.fromError(e, () {});
    expect(state.title, 'That did not load');
    // The raw text is what turns a shrug into a bug report — it must not be
    // swallowed by the wrapper.
    expect(state.detail, contains('attendance_count'));
  });
}

/// Stands in for `SocketException` without importing `dart:io`, which is a stub
/// on web and would make this test refuse to run there.
class SocketExceptionLike implements Exception {
  final String message;
  const SocketExceptionLike(this.message);

  @override
  String toString() => 'SocketException: $message';
}
