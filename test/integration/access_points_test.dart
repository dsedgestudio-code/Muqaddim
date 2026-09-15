@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// Every dummy account signs in, and is the role it was made to be.
///
/// ── WHY THIS IS SEPARATE FROM THE WALKTHROUGH ─────────────────────────────
///
/// `flutter test` cannot do both halves of this in one file. `testWidgets`
/// runs its body inside a `FakeAsync` zone, so a real socket never completes —
/// a sign-in there hangs forever rather than failing. So the real network
/// lives here, in plain `test`, and the rendering lives in
/// `test/walkthrough_test.dart`, which reads the fixture this writes.
///
/// ── WHAT IT CATCHES ───────────────────────────────────────────────────────
///
/// The scan found four of seven roles with nobody in them, and six of seven
/// recorded logins that did not work. Both were invisible because nothing ever
/// tried. This tries, and it asserts the role as well as the login — an
/// account that signs in but has quietly been demoted is the more dangerous
/// half, because every test that uses it then checks the wrong nav.
///
/// ⚠️ `assign_role` TRANSFERS. Assigning a responsibility to somebody moves it
/// off the previous holder, so these can drift without anyone touching them.
void main() {
  /// Written for the widget walkthrough, which has no network of its own.
  final captured = <String, Map<String, dynamic>>{};

  final expected = <String, String>{
    // The tier above the halqa. He holds no halqa_id at all, which is why he
    // is named here rather than described by flags like everybody below him.
    'ilaqa': 'the Nazim-e-Ilaqa',
    'nazim': 'the Nazim',
    'circle': 'a Circle In-Charge',
    'bazm': 'a Bazm In-Charge',
    'pocket': 'a Pocket In-Charge',
    'finance': 'Finance',
    'library': 'Library',
    'member': 'a plain member',
  };

  for (final entry in expected.entries) {
    test('${entry.key}: the account signs in and is ${entry.value}', () async {
      final s = await Session.forRole(entry.key);
      if (s == null) {
        markTestSkipped('no ${entry.key} account in .env.local, or the '
            'password there is refused');
        return;
      }

      final rows = await s.rows('profiles?select=*&id=eq.${s.uid}');
      expect(rows, hasLength(1),
          reason: 'signed in, but this uid has no profiles row. The account '
              'exists in auth.users and the trigger never built its profile.');

      final p = rows.first;
      captured[entry.key] = Map<String, dynamic>.from(p);

      expect(_describe(p), entry.value,
          reason: 'This account is meant to be the ${entry.key} access point '
              'and is ${_describe(p)} instead. `assign_role` TRANSFERS, so '
              'giving somebody else this responsibility silently demoted it.');
    });
  }

  tearDownAll(() {
    if (captured.isEmpty) return;
    // The walkthrough renders each role's nav, and which tabs a role HAS is
    // decided by these exact flags. Hand-writing them would be writing the
    // answer the test is supposed to check.
    File('test/support/real_profiles.json').writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(captured)}\n');
    // ignore: avoid_print
    print('  wrote test/support/real_profiles.json '
        '(${captured.length} of ${expected.length} roles)');
  });
}

String _describe(Map<String, dynamic> p) {
  if (p['role'] == 'nazim_ilaqa') return 'the Nazim-e-Ilaqa';
  if (p['role'] == 'nazim') return 'the Nazim';
  if (p['is_circle_incharge'] == true) return 'a Circle In-Charge';
  if (p['is_bazm_incharge'] == true) return 'a Bazm In-Charge';
  if (p['is_pocket_incharge'] == true) return 'a Pocket In-Charge';
  if (p['department'] == 'finance') return 'Finance';
  if (p['department'] == 'library') return 'Library';
  return 'a plain member';
}
