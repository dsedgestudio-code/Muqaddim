import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/shared/office_orientation.dart';
import 'package:muqaddim/models/office_overview.dart';

OfficeOverview _office(String office, String? scope) => OfficeOverview(
      office: office,
      scopeName: scope,
      holderName: 'Someone',
      predecessorName: null,
      predecessorSince: null,
      figures: const {},
    );

void main() {
  setUp(() => OfficeOrientationGate.debugStore = {});
  tearDown(() => OfficeOrientationGate.debugStore = null);

  test('somebody already holding an office is oriented on the first read', () {
    // The owner's ruling. Every seat that exists today has never been
    // recorded, and a gate that stayed silent here would make the feature
    // invisible until the next appointment.
    expect(OfficeOrientationGate.claim(_office('nazim', 'Halqa Lahore')),
        isTrue);
  });

  test('and only once, however many times the app is opened', () {
    final me = _office('circle_incharge', 'Circle A');
    expect(OfficeOrientationGate.claim(me), isTrue);
    expect(OfficeOrientationGate.claim(me), isFalse);
    expect(OfficeOrientationGate.claim(me), isFalse);
  });

  test('a new office fires again', () {
    OfficeOrientationGate.claim(_office('pocket_incharge', 'Al-Falah'));
    expect(OfficeOrientationGate.claim(_office('circle_incharge', 'Circle A')),
        isTrue);
  });

  test('the same office over a different scope is a new office', () {
    // Moved from one circle to another: different people, different roster,
    // different figures. He is oriented again.
    OfficeOrientationGate.claim(_office('circle_incharge', 'Circle A'));
    expect(OfficeOrientationGate.claim(_office('circle_incharge', 'Circle B')),
        isTrue);
  });

  test('the two department offices carry no scope and still settle', () {
    expect(OfficeOrientationGate.claim(_office('finance', null)), isTrue);
    expect(OfficeOrientationGate.claim(_office('finance', null)), isFalse);
    expect(OfficeOrientationGate.claim(_office('library', null)), isTrue);
  });

  test('holding no office shows nothing and stamps nothing', () {
    expect(OfficeOrientationGate.claim(null), isFalse);
    expect(OfficeOrientationGate.debugStore, isEmpty);
    // ⚠️ THE POINT OF THE LINE ABOVE. If a plain member's open stamped the
    // store, the appointment that follows tomorrow would find the store
    // already written and swallow the orientation it is meant to fire.
    expect(OfficeOrientationGate.claim(_office('library', null)), isTrue);
  });
}
