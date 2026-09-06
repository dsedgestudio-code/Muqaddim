import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/shared/tasks_screen.dart';
import 'package:muqaddim/models/profile.dart';

/// `tasks_scope_needs_id` (patch 138) refuses a circle, pocket or bazm task
/// with no `scope_id`, and refuses a personal or org task that carries one.
/// Both mistakes surface as "Could not add that task" — a true message that
/// says nothing — so the rule is checked here rather than in the field.
Profile _p({
  String role = 'member',
  String? circleId,
  String? pocketId,
  String? bazmId,
}) =>
    Profile(
      id: 'id-1',
      fullName: 'Test',
      role: role,
      department: 'general',
      isCircleIncharge: false,
      isBazmIncharge: false,
      isPocketIncharge: false,
      circleId: circleId,
      pocketId: pocketId,
      bazmId: bazmId,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  test('scopes that name nobody carry no id and ask nothing', () {
    for (final scope in ['personal', 'org']) {
      final t = taskTargetFor(_p(circleId: 'c1', pocketId: 'p1'), scope);
      expect(t.id, isNull, reason: '$scope must not carry an entity');
      expect(t.mustChoose, isFalse);
    }
  });

  test('an In-Charge is filled in from their own entity, never asked', () {
    expect(taskTargetFor(_p(circleId: 'c1'), 'circle'),
        (id: 'c1', mustChoose: false));
    expect(taskTargetFor(_p(pocketId: 'p1'), 'pocket'),
        (id: 'p1', mustChoose: false));
    expect(taskTargetFor(_p(bazmId: 'b1'), 'bazm'),
        (id: 'b1', mustChoose: false));
  });

  test('the entity does not leak across scopes', () {
    // A pocket id on a circle task passes the CHECK — it only asks whether an
    // id is present — and aims the task at the wrong place entirely.
    expect(taskTargetFor(_p(pocketId: 'p1'), 'circle').id, isNull);
    expect(taskTargetFor(_p(circleId: 'c1'), 'bazm').id, isNull);
  });

  test('whoever has no entity of their own must choose one', () {
    // The Nazim is the case this was built for: no circle, every circle.
    final t = taskTargetFor(_p(role: 'nazim'), 'circle');
    expect(t.id, isNull);
    expect(t.mustChoose, isTrue,
        reason: 'without a picker this insert is refused by the database');

    // And it is keyed on having no entity, not on being the Nazim — an
    // unplaced Circle In-Charge would otherwise get a silent refusal.
    expect(taskTargetFor(_p(), 'circle').mustChoose, isTrue);
  });
}
