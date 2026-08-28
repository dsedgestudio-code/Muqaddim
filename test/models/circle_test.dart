import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/models/circle.dart';

/// `is_active` is the soft delete, and its failure mode is one-directional:
/// a circle wrongly read as retired disappears from every list AND from the
/// registration picker, which looks like data loss rather than a parse bug.
/// So the default has to be active, always.

void main() {
  group('Circle.fromJson', () {
    test('a row with no is_active is active', () {
      final c = Circle.fromJson({
        'id': 'c1',
        'name': 'Lahore Circle',
        'description': null,
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(c.isActive, isTrue);
    });

    test('a retired circle parses as retired', () {
      final c = Circle.fromJson({
        'id': 'c1',
        'name': 'Lahore Circle',
        'is_active': false,
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(c.isActive, isFalse);
      expect(c.name, 'Lahore Circle');
    });

    test('description stays null rather than becoming empty', () {
      // circle_detail passes description straight back into updateCircle on a
      // rename; turning null into '' there would quietly rewrite the column.
      final c = Circle.fromJson({
        'id': 'c1',
        'name': 'Lahore Circle',
        'created_at': '2026-08-25T10:00:00Z',
      });
      expect(c.description, isNull);
    });
  });
}
