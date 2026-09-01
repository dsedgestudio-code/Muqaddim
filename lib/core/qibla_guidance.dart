/// Turning a compass reading into an instruction.
///
/// Pulled out of the screen for the same reason `prayer_schedule.dart` was: the
/// awkward part is the arithmetic, and it should be testable without a sensor,
/// a plugin or a pumped widget. Everything here is pure.
///
/// ⚠️ THE SEAM AT 0/360 IS THE WHOLE PROBLEM. `flutter_qiblah` reports how far
/// the phone is off as a value in 0..360, so being two degrees off to the LEFT
/// arrives as **358**. Tested naively that is neither "close to zero" (so the
/// aligned badge never appears) nor "a small left turn" (so the screen says
/// turn right, most of a half turn, while Makkah is a hand's width away).
/// Wrapping to -180..180 before any decision is what makes both correct.
library;

/// Any angle as the shortest turn from it: -180 (hard left) to 180 (hard right).
///
/// Positive means clockwise — Makkah is to the right of where the phone points.
double shortestTurn(double degrees) {
  final d = (degrees + 180) % 360;
  return (d < 0 ? d + 360 : d) - 180;
}

/// Close enough to be facing it.
///
/// ⚠️ EIGHT DEGREES, NOT THREE. A phone magnetometer is not honest to three
/// degrees, and a badge that flickers between "turn left" and "you are facing
/// the Qibla" while somebody stands perfectly still is worse than one that is
/// slightly generous. Eight degrees is roughly a hand's width at arm's length.
const double qiblaAlignedWithin = 8.0;

bool isFacingQibla(double rawOffset) =>
    shortestTurn(rawOffset).abs() < qiblaAlignedWithin;

/// Which way to turn, and roughly how far.
///
/// Words rather than a number, by the owner's decision and it is the better
/// one: a bearing is a figure to be converted, "turn right" is an instruction
/// to be followed. The magnitude exists only so somebody knows whether this is
/// a shuffle or a half circle.
({bool turnRight, String magnitude})? qiblaGuidance(double rawOffset) {
  final turn = shortestTurn(rawOffset);
  if (turn.abs() < qiblaAlignedWithin) return null;

  return (
    turnRight: turn > 0,
    magnitude: switch (turn.abs()) {
      < 25 => 'a little',
      < 75 => 'a quarter turn',
      < 135 => 'most of a half turn',
      _ => 'right around',
    },
  );
}
