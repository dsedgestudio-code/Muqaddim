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

import 'dart:math' as math;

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

/// The bearing from a position to the Kaaba, in degrees clockwise from north.
///
/// ── ⚠️ WHY THIS IS OURS AND NOT THE PLUGIN'S ──────────────────────────────
/// `flutter_qiblah` computes the same number, but only inside a stream that
/// also waits on `Geolocator.getPositionStream()` — and `combineLatest` emits
/// nothing until BOTH sides have produced a value. Indoors, where a phone
/// rarely gets a GPS fix, the position side never fires, so the Qibla screen
/// span forever on a phone whose compass was working perfectly. Two devices
/// with every permission granted, and the screen never rendered once.
///
/// Separating the arithmetic from the sensor is what lets the screen take its
/// position from somewhere that always has an answer — the last known fix, or
/// the organisation's own configured location — instead of waiting on a
/// satellite. A qibla bearing moves by well under a degree across a city, so a
/// coarse position is not a compromise here; it is the correct input.
///
/// Great-circle initial bearing. `atan2` covers all four quadrants on its own,
/// which is why this is six lines and the plugin's version needs four blocks of
/// quadrant patching underneath it.
double qiblaOffsetFromNorth(double latitude, double longitude) {
  const kaabaLat = 21.4225;
  const kaabaLng = 39.8262;
  const d = math.pi / 180;

  final phi1 = latitude * d;
  const phi2 = kaabaLat * d;
  final dLambda = (kaabaLng - longitude) * d;

  final y = math.sin(dLambda) * math.cos(phi2);
  final x = math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);

  return (math.atan2(y, x) / d + 360) % 360;
}

/// How far the phone is off the Qibla, in the 0..360 form the rest of this
/// file expects.
///
/// ⚠️ THE PLUGIN'S CONVENTION, DELIBERATELY UNCHANGED. `_Dial` and `_Guidance`
/// were written and verified against `heading + (360 - offset)`, so the sign is
/// reproduced exactly rather than re-derived. Only where the POSITION comes
/// from has changed; the arithmetic the screen reads is identical, which is why
/// a compass that pointed correctly before still does.
double qiblaOffAngle({required double heading, required double offsetFromNorth})
    => (heading + (360 - offsetFromNorth)) % 360;
