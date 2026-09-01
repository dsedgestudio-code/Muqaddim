import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/supabase_service.dart';
import 'package:muqaddim/providers/wall_provider.dart';

/// The RSVP write is where the SQL and the Dart disagreed twice.
///
/// `respond()` can no longer use `.upsert()` — `99u` grants UPDATE on the
/// `response` column alone, and an upsert's `ON CONFLICT DO UPDATE` names every
/// column of the payload, so Postgres refused it at plan time and no member
/// could answer anything. It now inserts, and updates only on a duplicate key.
///
/// That fix rests on two things this suite CAN check without a network:
/// telling a duplicate apart from a refusal, and the five answers meaning the
/// same thing on both sides of the wire.
void main() {
  group('isDuplicateError', () {
    test('recognises a unique violation', () {
      expect(
        isDuplicateError(Exception(
            'PostgrestException(message: duplicate key value violates unique '
            'constraint "wall_post_responses_pkey", code: 23505)')),
        isTrue,
      );
    });

    // ⚠️ THE ONE THAT MATTERS. `respond()` treats a duplicate as "they are
    // answering again, so update" and rethrows everything else. If a
    // permission refusal were ever read as a duplicate, the fallback UPDATE
    // would run, fail for the same reason, and report the second failure —
    // hiding the real one behind a write that never had a chance.
    test('does not mistake a permission refusal for a duplicate', () {
      expect(
        isDuplicateError(Exception(
            'PostgrestException(message: permission denied for table '
            'wall_post_responses, code: 42501)')),
        isFalse,
      );
    });

    test('does not match an unrelated failure', () {
      expect(isDuplicateError(Exception('Failed host lookup')), isFalse);
    });
  });

  group('RsvpAnswer', () {
    test('every answer round-trips through the value the column stores', () {
      for (final a in RsvpAnswer.values) {
        expect(RsvpAnswer.fromValue(a.value), a,
            reason: '${a.name} does not parse back from "${a.value}"');
      }
    });

    /// The drift check. `wall_post_responses.response` has a CHECK constraint,
    /// so an answer the enum offers but the constraint rejects is not a
    /// styling problem — it is a chip that fails with `23514` every time
    /// anybody taps it, and nothing before this point would say so.
    ///
    /// Read out of the patch rather than restated here, because a copy of the
    /// list in this file would drift in exactly the way it is meant to catch.
    test('the five answers match the CHECK constraint in 99x', () {
      final sql = File('supabase/99x_wall_replies.sql').readAsStringSync();

      final check = RegExp(r"CHECK\s*\(response IN \(([^)]*)\)\)")
          .firstMatch(sql)
          ?.group(1);
      expect(check, isNotNull,
          reason: 'no response CHECK found in 99x — has the patch moved?');

      final allowed = RegExp("'([a-z_]+)'")
          .allMatches(check!)
          .map((m) => m.group(1))
          .toSet();

      expect(RsvpAnswer.values.map((a) => a.value).toSet(), allowed);
    });
  });
}
