import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/qibla_guidance.dart';

/// The Qibla bearing, checked against places whose direction is known.
///
/// ⚠️ THE SCREEN SPAN FOREVER AND THIS IS THE HALF THAT COULD BE TESTED.
/// `flutter_qiblah` computes this inside a stream that also waits on a live GPS
/// fix, so on two real phones — every permission granted — the Qibla screen
/// never rendered at all: `combineLatest` emits nothing until both sides speak,
/// and indoors the position side never does. Pulling the arithmetic out means
/// the screen can take a position from somewhere that always answers, and means
/// this can be checked without a sensor.
void main() {
  group('qiblaOffsetFromNorth', () {
    // Tolerances are generous on purpose: published qibla bearings vary by a
    // fraction of a degree depending on which Kaaba coordinate is used, and the
    // screen only ever renders a direction to turn, never the number.
    void expectBearing(String place, double lat, double lng, double expected) {
      final actual = qiblaOffsetFromNorth(lat, lng);
      expect(actual, closeTo(expected, 1.5),
          reason: '$place should face ${expected.round()}°, got '
              '${actual.toStringAsFixed(1)}°');
    }

    test('Karachi — the organisation\'s own location', () {
      // The value the screen's own documentation quotes as an example.
      expectBearing('Karachi', 24.8607, 67.0011, 267.0);
    });

    test('other cities, to prove it is not fitted to one answer', () {
      expectBearing('Lahore', 31.5204, 74.3587, 260.3);
      expectBearing('Jakarta', -6.2088, 106.8456, 295.1);
      expectBearing('London', 51.5074, -0.1278, 118.9);
      expectBearing('Cairo', 30.0444, 31.2357, 136.1);
    });

    test('standing in Makkah is not a crash, and every answer is 0..360', () {
      for (final lat in [-89.0, -45.0, 0.0, 21.4225, 45.0, 89.0]) {
        for (final lng in [-179.0, -90.0, 0.0, 39.8262, 90.0, 179.0]) {
          final b = qiblaOffsetFromNorth(lat, lng);
          expect(b, greaterThanOrEqualTo(0));
          expect(b, lessThan(360));
          expect(b.isNaN, isFalse, reason: 'NaN at $lat,$lng');
        }
      }
    });
  });

  group('qiblaOffAngle', () {
    // ⚠️ THE PLUGIN'S CONVENTION, REPRODUCED EXACTLY. `_Dial` and `_Guidance`
    // were verified against `heading + (360 - offset)`. If this ever stops
    // matching, a compass that pointed correctly starts pointing wrongly —
    // which is worse than one that does not start.
    test('matches heading + (360 - offset), wrapped', () {
      expect(qiblaOffAngle(heading: 0, offsetFromNorth: 267), closeTo(93, 0.01));
      expect(qiblaOffAngle(heading: 267, offsetFromNorth: 267), closeTo(0, 0.01));
      expect(qiblaOffAngle(heading: 350, offsetFromNorth: 10), closeTo(340, 0.01));
    });

    test('facing the Qibla reads as aligned', () {
      final off = qiblaOffsetFromNorth(24.8607, 67.0011);
      expect(isFacingQibla(qiblaOffAngle(heading: off, offsetFromNorth: off)),
          isTrue);
    });
  });
}
