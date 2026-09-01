@Tags(['integration'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// One circle cannot see another.
///
/// ⚠️ THIS IS THE ONLY FILE THAT PROVES A NEGATIVE, AND IT IS THE MOST
/// IMPORTANT ONE IN THE SUITE.
///
/// Everything else asks "can this role do its job". Those tests pass on a
/// database with NO row-level security at all — a wide-open project would sail
/// through every one of them. Every bug that has reached the owner's device
/// was a scoping failure, and only a second circle can catch that class.
///
/// It works by signing in as two plain members of two different circles and
/// checking that neither can see a single row belonging to the other. Not
/// "cannot edit" — cannot SEE. RLS filters silently, so a leak here does not
/// throw; it just quietly returns somebody else's data.
void main() {
  /// Tables carrying a `circle_id` that a member reads in the ordinary course
  /// of using the app.
  const scoped = <String, String>{
    'profiles': 'profiles?select=id,circle_id',
    'org_members_view': 'org_members_view?select=full_name,circle_id',
    'wall_posts': 'wall_posts?select=id,circle_id',
    'programs': 'programs?select=id,circle_id',
    'circle_join_requests': 'circle_join_requests?select=circle_id',
    'expenses': 'expenses?select=id,circle_id',
    'rudad_reports': 'rudad_reports?select=id,circle_id',
  };

  late Session? a;
  late Session? b;

  /// Set when a control account turns out to hold a responsibility.
  ///
  /// ⚠️ THE PREMISE HAS TO BE CHECKED, NOT ASSUMED — this file reported a
  /// cross-circle DATA LEAK once, and it was nothing of the kind. The owner had
  /// given the 'other' account the Bazm In-Charge responsibility while testing
  /// on their phone. A Bazm In-Charge reviews pocket expenses for the whole
  /// organisation, so seeing rows outside their own circle is their JOB.
  ///
  /// Every check below is of the form "this person should see nothing of that
  /// circle". Give either account a responsibility and that sentence stops
  /// being true, and the failures it produces read exactly like a security
  /// hole. A test whose fixture has drifted must say so in those words, because
  /// the alternative is an afternoon spent hunting a leak that is not there.
  String? premiseBroken;

  setUpAll(() async {
    a = await Session.forRole('member');
    b = await Session.forRole('other');

    for (final (name, s) in [('member', a), ('other', b)]) {
      if (s == null) continue;
      final rows = await s.rows('profiles?select=role,is_circle_incharge,'
          'is_pocket_incharge,is_bazm_incharge&id=eq.${s.uid}');
      if (rows.isEmpty) continue;
      final p = rows.first;

      final held = [
        if (p['is_circle_incharge'] == true) 'Circle In-Charge',
        if (p['is_pocket_incharge'] == true) 'Pocket In-Charge',
        if (p['is_bazm_incharge'] == true) 'Bazm In-Charge',
        if (p['role'] != 'roofka' && p['role'] != 'member')
          'role=${p['role']}',
      ];
      if (held.isNotEmpty) {
        premiseBroken = "the '$name' control account is now "
            '${held.join(' + ')}, so it is SUPPOSED to see beyond its own '
            'circle. This suite needs two accounts with no responsibility at '
            'all. Point the role at a plain member in .env.local — do not '
            'read these failures as a leak.';
      }
    }
  });

  Future<String?> circleOf(Session s) async {
    final rows = await s.rows('profiles?select=circle_id&id=eq.${s.uid}');
    return rows.isEmpty ? null : rows.first['circle_id'] as String?;
  }

  test('the two control accounts really are in different circles', () async {
    if (a == null || b == null) {
      markTestSkipped(premiseBroken ?? 'needs both a member and an other-circle member');
      return;
    }

    final ca = await circleOf(a!);
    final cb = await circleOf(b!);

    expect(ca, isNotNull, reason: 'the member account is not in a circle');
    expect(cb, isNotNull,
        reason: 'the other-circle account is not in a circle');
    expect(ca, isNot(cb),
        reason: 'both control accounts are in the SAME circle, so every '
            'isolation check below would pass without proving anything');
  });

  for (final entry in scoped.entries) {
    test('${entry.key}: neither member sees the other circle', () async {
      if (a == null || b == null || premiseBroken != null) {
        markTestSkipped(premiseBroken ?? 'needs both a member and an other-circle member');
        return;
      }

      final ca = await circleOf(a!);
      final cb = await circleOf(b!);
      if (ca == null || cb == null || ca == cb) {
        markTestSkipped('the two accounts are not in two different circles');
        return;
      }

      for (final (who, session, own, foreign)
          in [('member', a!, ca, cb), ('other', b!, cb, ca)]) {
        final rows = await session.rows(entry.value);
        final leaked =
            rows.where((r) => r['circle_id'] == foreign).toList();

        expect(leaked, isEmpty,
            reason: '$who (circle $own) can see ${leaked.length} row(s) from '
                'circle $foreign in ${entry.key}.\n'
                'RLS filters silently — nothing throws, the rows simply '
                'arrive. This is the failure mode of every bug that has '
                'reached a device.');
      }
    });
  }

  /// A member must not be able to name another circle and get its rows by
  /// asking directly. RLS should filter it to nothing rather than refuse —
  /// either is fine, an actual row is not.
  test('asking for another circle by id returns nothing', () async {
    if (a == null || b == null) {
      markTestSkipped('needs both control accounts');
      return;
    }

    final foreign = await circleOf(b!);
    if (foreign == null) {
      markTestSkipped('the other-circle account is not in a circle');
      return;
    }

    final res = await a!.get('org_members_view?select=id&circle_id=eq.$foreign');
    if (res.statusCode >= 400) return; // refused outright is also correct

    expect(await a!.rows('org_members_view?select=id&circle_id=eq.$foreign'),
        isEmpty,
        reason: 'a member asked for another circle by id and got rows back');
  });
}
