import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/models/bazm.dart';
import 'package:muqaddim/models/pocket.dart';
import 'package:muqaddim/models/program.dart';

/// The Bazm tier, and the two places its shape is easy to get wrong.
///
/// A Bazm is a mini Nazim: it sits BESIDE circles, both under the Nazim, and
/// presides over pockets the way the Nazim presides over circles.
///
///     Nazim
///     ├── Circles ──── members
///     └── Bazms   ──── Pockets ──── pocket members
void main() {
  group('a programme knows which of the four scopes it is', () {
    // ⚠️ THIS GROUP EXISTS BECAUSE THE DISTINCTION WAS ALREADY BROKEN ONCE.
    // `isOrgProgram` was written as `scope == 'halqa'`, which is true by
    // DEFAULT — so every circle programme constructed without an explicit
    // scope reported itself as organisation-wide. `wall_permissions_test`
    // caught it. The model now derives from the ids AND the scope so it cannot
    // contradict itself based on what a caller remembered to pass.
    Program p({String? circleId, String? pocketId, String scope = 'halqa'}) =>
        Program(
          id: 'pr1',
          circleId: circleId,
          pocketId: pocketId,
          scope: scope,
          loggedBy: 'u1',
          loggedByName: 'Someone',
          name: 'A gathering',
          heldOn: DateTime(2026, 9, 1),
          attendance: 0,
          createdAt: DateTime(2026, 9, 1),
        );

    test('a circle programme is not organisation-wide, scope or no scope', () {
      // The exact regression: no explicit scope, so it defaults to 'halqa'.
      expect(p(circleId: 'c1').isCircleProgram, isTrue);
      expect(p(circleId: 'c1').isOrgProgram, isFalse);
      expect(p(circleId: 'c1').isBazmProgram, isFalse);
    });

    test('a pocket programme is not organisation-wide either', () {
      expect(p(pocketId: 'pk1').isPocketProgram, isTrue);
      expect(p(pocketId: 'pk1').isOrgProgram, isFalse);
    });

    test('a Bazm gathering and a halqa-wide one have identical ids', () {
      // Both carry no circle and no pocket. Only `scope` separates them, which
      // is the entire reason patch 129 added the column.
      final bazm = p(scope: 'bazm');
      final org = p(scope: 'halqa');

      expect(bazm.circleId, isNull);
      expect(bazm.pocketId, isNull);
      expect(org.circleId, isNull);
      expect(org.pocketId, isNull);

      expect(bazm.isBazmProgram, isTrue);
      expect(bazm.isOrgProgram, isFalse);
      expect(org.isOrgProgram, isTrue);
      expect(org.isBazmProgram, isFalse);
    });

    test('a row from a database without the column reads as halqa-wide', () {
      // Backwards compatibility: patch 129 is what adds `scope`, and a client
      // running against an older database must degrade to what every such row
      // was before it existed rather than throwing.
      final row = Program.fromJson({
        'id': 'pr9',
        'logged_by': 'u1',
        'name': 'Old row',
        'held_on': '2026-01-01',
        'created_at': '2026-01-01T00:00:00Z',
      });
      expect(row.scope, 'halqa');
      expect(row.isOrgProgram, isTrue);
    });
  });

  group('a pocket has two parents and they mean different things', () {
    test('circle is geography, bazm is authority', () {
      // ⚠️ READING ONE FOR THE OTHER IS THE MISTAKE PATCH 130 EXISTS TO
      // PREVENT. `Circle`'s own doc has said since it was written that the
      // circle relation "grants the Circle In-Charge no authority over them".
      final pk = Pocket.fromJson({
        'id': 'pk1',
        'circle_id': 'c1',
        'circle_name': 'Circle Noor',
        'name': 'Pocket Al-Huda',
        'bazm_id': 'b1',
        'bazm_name': 'Bazm One',
        'created_at': '2026-09-01T00:00:00Z',
      });

      expect(pk.circleId, 'c1', reason: 'where it is');
      expect(pk.bazmId, 'b1', reason: 'who runs it');
      expect(pk.circleName, 'Circle Noor');
      expect(pk.bazmName, 'Bazm One');
    });

    test('a pocket under no Bazm is a real state, not an error', () {
      // It means no Bazm In-Charge can see it — every Bazm-scoped policy keys
      // on `bazm_id` (patch 134) — and only the Nazim can fix that. The
      // Bazms screen surfaces these rather than hiding them.
      final orphan = Pocket.fromJson({
        'id': 'pk2',
        'circle_id': 'c1',
        'circle_name': 'Circle Noor',
        'name': 'Unplaced',
        'created_at': '2026-09-01T00:00:00Z',
      });
      expect(orphan.bazmId, isNull);
      expect(orphan.bazmName, isNull);
      expect(orphan.circleId, isNotNull, reason: 'geography always survives');
    });

    test('a view without the column does not throw', () {
      // `pockets_view` names its columns one by one, so a client running
      // before patch 135 sees no bazm_id at all. That must read as unplaced,
      // not crash — the trap patch 126 flagged and 135 fixed.
      final old = Pocket.fromJson({
        'id': 'pk3',
        'circle_id': 'c1',
        'name': 'Legacy',
        'created_at': '2026-09-01T00:00:00Z',
      });
      expect(old.bazmId, isNull);
    });
  });

  group('Bazm', () {
    test('parses, and defaults to active', () {
      final b = Bazm.fromJson({
        'id': 'b1',
        'name': 'Bazm One',
        'created_at': '2026-09-05T00:00:00Z',
      });
      expect(b.name, 'Bazm One');
      expect(b.isActive, isTrue);
      // Null means the Bazm's own monogram — never its In-Charge's face.
      expect(b.avatarUrl, isNull);
    });
  });
}
