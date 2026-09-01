import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/qibla_guidance.dart';

/// The Qibla screen tells somebody which way to turn. Getting the sign or the
/// seam wrong sends them the long way round, or the wrong way entirely, and
/// **it is not something a test suite can notice by rendering the screen** —
/// the compass looks fine either way.
///
/// ⚠️ THIS IS ALSO THE PART I CANNOT VERIFY ON A DEVICE. The screen was
/// rebuilt without a phone to hold, so the arithmetic is pinned here instead:
/// if the owner reports left and right are swapped, exactly one line changes
/// (`turnRight: turn > 0`) and these tests say so immediately.
void main() {
  group('shortestTurn wraps at the 0/360 seam', () {
    test('a small right offset stays a small right turn', () {
      expect(shortestTurn(5), 5);
    });

    test('358 is two degrees LEFT, not 358 degrees right', () {
      // The bug this function exists to prevent. Untreated, 358 reads as a
      // huge right turn while Makkah is a hand's width to the left.
      expect(shortestTurn(358), -2);
    });

    test('exactly behind resolves to one side rather than oscillating', () {
      expect(shortestTurn(180).abs(), 180);
    });

    test('a full turn is no turn', () {
      expect(shortestTurn(360), 0);
      expect(shortestTurn(720), 0);
    });

    test('already-negative input is left alone', () {
      expect(shortestTurn(-10), -10);
    });
  });

  group('isFacingQibla', () {
    test('dead on is facing it', () {
      expect(isFacingQibla(0), isTrue);
    });

    test('just inside the tolerance, on both sides of the seam', () {
      expect(isFacingQibla(7), isTrue);
      expect(isFacingQibla(353), isTrue); // seven degrees left
    });

    test('just outside is not', () {
      expect(isFacingQibla(9), isFalse);
      expect(isFacingQibla(351), isFalse);
    });

    test('the tolerance is deliberately loose, not tight', () {
      // Three degrees was the old value and it made the badge flicker while
      // somebody stood still, because a phone magnetometer is not that honest.
      expect(qiblaAlignedWithin, greaterThan(5));
    });
  });

  group('qiblaGuidance', () {
    test('says nothing when already facing it', () {
      expect(qiblaGuidance(0), isNull);
      expect(qiblaGuidance(355), isNull);
    });

    test('positive offset turns RIGHT', () {
      expect(qiblaGuidance(40)!.turnRight, isTrue);
    });

    test('an offset past 180 turns LEFT, not right', () {
      // 300 is sixty degrees anticlockwise. Without the wrap this reported a
      // right turn "right around" — the long way, and the wrong way.
      final g = qiblaGuidance(300)!;
      expect(g.turnRight, isFalse);
      expect(g.magnitude, 'a quarter turn');
    });

    test('the magnitude grows with the turn', () {
      expect(qiblaGuidance(15)!.magnitude, 'a little');
      expect(qiblaGuidance(50)!.magnitude, 'a quarter turn');
      expect(qiblaGuidance(100)!.magnitude, 'most of a half turn');
      expect(qiblaGuidance(170)!.magnitude, 'right around');
    });

    test('mirrored offsets give mirrored instructions', () {
      final right = qiblaGuidance(50)!;
      final left = qiblaGuidance(310)!;
      expect(right.turnRight, isTrue);
      expect(left.turnRight, isFalse);
      // Same distance, so the same words for how far.
      expect(left.magnitude, right.magnitude);
    });
  });
}
