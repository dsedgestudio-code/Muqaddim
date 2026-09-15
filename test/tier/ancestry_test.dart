import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ancestry is denormalised, and the denormalised copy must agree with the FK.
///
/// ── ⚠️ WHY COLUMNS AND NOT A WALK ─────────────────────────────────────────
///
/// `can_see_halqa()` is called by the restrictive seal on **46 tables**, on
/// every read. A five-level recursive walk behind that is how a data-heavy app
/// starts to hang — which the owner named as the thing he will not accept.
///
/// Depth is fixed — zone → ilaqa → halqa — so ancestry is columns, the check
/// is a flat indexable equality, and the function stays `STABLE` so the
/// planner evaluates it once per statement rather than once per row. Patch 158
/// already depends on that last property.
///
/// ── ⚠️ AND A DENORMALISED ID NEEDS A CASCADE ──────────────────────────────
///
/// The owner: boundaries are redrawn rarely, but they are redrawn. A copied
/// `zone_id` with nothing maintaining it becomes a lie on the day a halqa
/// moves ilaqa — and a lie inside the security function is a leak.
void main() {
  final sql = File('supabase/199_the_zone_above_the_ilaqa.sql');

  test('patch 199 creates the zone and both denormalised columns', () {
    expect(sql.existsSync(), isTrue);
    final s = sql.readAsStringSync();
    expect(s, contains('CREATE TABLE IF NOT EXISTS zones'));
    expect(s, contains('ALTER TABLE ilaqas'));
    expect(s, contains('ALTER TABLE halqas'));
    expect(s, contains('zone_id'));
  });

  test('⚠️ it cascades, because boundaries are redrawn', () {
    final s = sql.readAsStringSync();
    expect(s, contains('cascade_unit_ancestry'));
    expect(s.toUpperCase(), contains('CREATE TRIGGER'));
  });

  test('⚠️ the ancestry columns are indexed', () {
    // They are compared inside can_see_halqa, which runs behind the seal on
    // every read of 46 tables. Unindexed, that is a sequential scan per
    // statement at exactly the scale this exists to survive.
    final s = sql.readAsStringSync();
    expect(s, contains('halqas_zone_idx'));
    expect(s, contains('ilaqas_zone_idx'));
  });
}
