// The Dart side and `assign_role()` have to agree on the words.
//
// ── THE BUG THIS WOULD HAVE CAUGHT ─────────────────────────────────────────
// `NazimActions.clearRole` sent `p_new_role: 'roofka'`. `assign_role` has never
// accepted that word — its whitelist is circle_incharge / bazm_incharge /
// pocket_incharge / finance / library / member — so the Nazim's
// "Clear responsibility" button raised `Unknown role: roofka` every time it was
// pressed. The doc comment two hundred lines below it listed `roofka` as valid
// and did not list `member`, so the comment agreed with the bug.
//
// `roofka` is a RANK. It belongs to `set_member_rank`. `assign_role` assigns
// RESPONSIBILITY, and `member` is how you assign none.
//
// ⚠️ THE VOCABULARY LIVES IN POSTGRES, NOT HERE. This list is a copy, and a
// copy can drift — so it is written down beside the patch that owns it and the
// rehearsal in `supabase/169_the_everyday_functions.sql` exercises the real
// function against the real database. This test is the cheap half: it runs in
// the normal suite, needs no network, and catches a caller inventing a word.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Copied from `assign_role`'s own guard — see
/// `supabase/170_assign_role_could_not_assign_a_role.sql`.
const _accepted = {
  'circle_incharge',
  'bazm_incharge',
  'pocket_incharge',
  'finance',
  'library',
  'member',
};

void main() {
  test('every role string sent to assign_role is one the RPC accepts', () {
    // Literal values passed as `p_new_role`, wherever they are written.
    final literal = RegExp(r"'p_new_role'\s*:\s*'([a-z_]+)'");
    final offenders = <String>[];

    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      for (final m in literal.allMatches(src)) {
        final role = m.group(1)!;
        if (!_accepted.contains(role)) {
          offenders.add('${f.path}: assign_role(p_new_role: \'$role\')');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'assign_role raises "Unknown role" on anything outside '
          '${_accepted.toList()..sort()}. A rank like `roofka` goes through '
          '`set_member_rank` instead.\n${offenders.join('\n')}',
    );
  });
}
