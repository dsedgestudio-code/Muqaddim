import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/router.dart';
import 'package:muqaddim/models/profile.dart';

/// A head standing in a vacant seat IS that halqa's Nazim.
///
/// ── ⚠️ WHAT THIS GUARDS ───────────────────────────────────────────────────
///
/// The owner's model: the Ilaqa is a building, a Halqa is a block, and when a
/// block has no manager the building manager becomes that block's manager
/// until one is appointed. **Not a substitute admin — the substitute Nazim.**
/// That is why the whole existing Nazim application is reused, and why the
/// routing branch below sits ABOVE the ilaqa one.
///
/// ⚠️ AND THIS IS DISPLAY ONLY. Authority is decided in Postgres: the seat is
/// `profiles.assumed_seat_id`, writable only by `take_seat()`, and every write
/// is gated on `is_nazim_of()`, which already requires the halqa to be vacant.
/// A lie here changes what is drawn, never what can be reached.
Profile _head({String? seat}) => Profile(
      id: 'head-1',
      fullName: 'Nazim-e-Ilaqa',
      role: 'nazim_ilaqa',
      isCircleIncharge: false,
      isBazmIncharge: false,
      isPocketIncharge: false,
      department: 'general',
      assumedSeatId: seat,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  test('a head with no seat lands on the region board', () {
    expect(dashboardFor(_head()), Routes.ilaqa);
    expect(_head().isActingNazim, isFalse);
    expect(_head().isNazim, isFalse);
  });

  test('⚠️ a head holding a seat lands in the Nazim application', () {
    final acting = _head(seat: 'golimar');
    expect(acting.isActingNazim, isTrue);
    expect(acting.isNazim, isTrue,
        reason: 'he is the substitute Nazim, not an admin visiting');
    expect(dashboardFor(acting), Routes.nazim);
  });

  test('the seat comes from the database, not the client', () {
    // `toJson` is the write path and must never carry the seat: only
    // take_seat() may set it, and the column is in the guarded list.
    expect(_head(seat: 'golimar').toJson().containsKey('assumed_seat_id'),
        isFalse);
  });

  test('patch 201 guards the seat columns and narrows the seal', () {
    final sql =
        File('supabase/201_a_head_sits_in_a_vacant_seat.sql').readAsStringSync();
    expect(sql, contains('assumed_seat_id    IS DISTINCT FROM OLD.assumed_seat_id'));
    expect(sql, contains('my_assumed_seat() IS NULL'),
        reason: 'the seal must narrow while a seat is held');
    expect(sql, contains('FOR UPDATE'),
        reason: 'the vacancy check must be atomic against assign_nazim_to_halqa');
  });
}
