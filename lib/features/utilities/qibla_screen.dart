import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_compass_v2/flutter_compass_v2.dart';
import 'package:flutter_qiblah/flutter_qiblah.dart';
import 'package:geolocator/geolocator.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/prayer_location.dart';
import '../../core/qibla_guidance.dart';
import '../../widgets/app_header.dart';
import '../../widgets/geometric_pattern_overlay.dart';
import '../../widgets/primary_button.dart';

/// Which way to face.
///
/// ── WHY THIS SCREEN SAID "NO COMPASS" ON A PHONE THAT HAS ONE ─────────────
///
/// ⚠️ IT ASKED PERMISSION OF A PRE-CHECK AND BELIEVED THE ANSWER.
///
///     final hasSensor = await FlutterQiblah.androidDeviceSensorSupport() ?? false;
///     if (!hasSensor) return QiblaReadiness.noSensor;
///
/// Three things wrong with those two lines:
///
///  1. It is an **Android-only** call. On iOS it returns null, `?? false` turns
///     that into "no compass", and Qibla was therefore dead on every iPhone.
///  2. `?? false` treats **"I don't know" as "no"**. The honest reading of null
///     is "ask something that can actually answer".
///  3. It gates the feature BEFORE the compass stream is ever opened, so one
///     false negative kills a compass that works. And that check changed shape
///     between `flutter_qiblah` 2.1 and 3.2 — the upgrade that was forced to
///     make Android build at all and was never run on a device.
///
/// So the pre-check is now a HINT, not a gate. The stream is opened either way,
/// and the only thing that can declare a device compass-less is the stream
/// itself failing to produce a reading. A phone that works now works; a phone
/// that genuinely cannot gets an honest answer instead of a guess.
///
/// ── WHAT IT SHOWS INSTEAD OF DEGREES ──────────────────────────────────────
///
/// The owner's call, and the right one: **"267°" is a number, not a direction.**
/// Nobody turns their body by consulting a bearing. So the screen says
/// **turn left** or **turn right**, and when you get there it says **you are
/// facing the Qibla** — the two things a person actually wants from it.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => QiblaScreenState();
}

class QiblaScreenState extends State<QiblaScreen> {
  late Future<QiblaReadiness> _readiness = resolveReadiness();

  @override
  void dispose() {
    FlutterQiblah().dispose();
    super.dispose();
  }

  /// What stands between this device and a live reading.
  ///
  /// Only reports what it can actually prove. A missing sensor is NOT decided
  /// here any more — see the note at the top of the file.
  /// How long the readiness probe is given before the screen stops waiting on
  /// it.
  ///
  /// ⚠️ THIS EXISTS BECAUSE THE SCREEN HUNG ON A REAL PHONE, 2026-09-14.
  ///
  /// Observed on a DS CL3 Lite, Android 14: with location permission granted
  /// and location services switched on SECONDS EARLIER, the Qibla screen sat
  /// on a bare spinner indefinitely. `FlutterCompass` was streaming the whole
  /// time — logcat showed an event every 20ms — so the compass was never the
  /// problem. `FlutterQiblah.checkLocationStatus()` simply never returned:
  /// with the radios just enabled and no satellite fix indoors, the call has
  /// nothing to answer with and waits.
  ///
  /// A try/catch does not help, because a hang is not an exception. That is
  /// what made this finding survive a rebuild: the code LOOKS defensive.
  static const probeTimeout = Duration(seconds: 4);

  /// Test seam. Production asks the plugin; a test hands in a probe that hangs,
  /// throws, or answers, without standing up a platform channel.
  @visibleForTesting
  static Future<QiblaReadiness> Function()? debugProbe;

  /// What stands between this device and a live reading.
  ///
  /// Static and visible for testing: the bug this guards is a TIMING one, and
  /// asserting it through the widget tree does not work — the compass stream
  /// never emits in a test either, so a spinner is on screen whatever the
  /// probe does. The question worth asking is what this resolves to, and how
  /// fast.
  @visibleForTesting
  static Future<QiblaReadiness> resolveReadiness() async {
    // A browser has no magnetometer, and the plugin has no web implementation
    // to say so with — asking it just hangs.
    if (kIsWeb) return QiblaReadiness.noBrowser;

    try {
      return await (debugProbe ?? _probe)().timeout(probeTimeout);
    } catch (_) {
      // ⚠️ A TIMEOUT AND A THROW BOTH LAND HERE, AND BOTH MEAN "GO ANYWAY".
      //
      // Neither is the device saying no. And the compass does not need this
      // answer: [_Compass] seeds its bearing synchronously from the
      // organisation's own coordinates and sharpens it from the last known fix
      // if one exists, so it draws a correct arrow on its first frame with no
      // location call at all. The probe is there to explain a BLOCKED screen,
      // not to gate a working one — so when it cannot answer, the screen it
      // was guarding is simply shown.
      return QiblaReadiness.ready;
    }
  }

  static Future<QiblaReadiness> _probe() async {
    final status = await FlutterQiblah.checkLocationStatus();
    if (!status.enabled) return QiblaReadiness.locationOff;
    if (status.status == LocationPermission.denied) {
      return QiblaReadiness.needsPermission;
    }
    if (status.status == LocationPermission.deniedForever) {
      return QiblaReadiness.deniedForever;
    }
    return QiblaReadiness.ready;
  }

  Future<void> _requestPermission() async {
    await FlutterQiblah.requestPermissions();
    if (!mounted) return;
    setState(() => _readiness = resolveReadiness());
  }

  void _retry() => setState(() => _readiness = resolveReadiness());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(title: 'Qibla'),
      body: Stack(
        children: [
          Positioned.fill(
            child: GeometricPatternOverlay(
              opacity: 0.06,
              variant: PatternVariant.geo,
              // Seasonal: the page wash follows the theme like every other
              // surface. At 0.06 it is the app-wide figure, not the 0.22 the
              // Islamic date screen was using.
              color: context.accent,
            ),
          ),
          FutureBuilder<QiblaReadiness>(
            future: _readiness,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return switch (snap.data!) {
                QiblaReadiness.ready => const _Compass(),
                QiblaReadiness.needsPermission => _Blocked(
                    icon: Icons.location_searching_rounded,
                    title: 'Location permission needed',
                    body: 'The direction is worked out on this phone from your '
                        'coordinates. Your location is never uploaded.',
                    action: 'Allow location',
                    onAction: _requestPermission,
                  ),
                QiblaReadiness.deniedForever => const _Blocked(
                    icon: Icons.location_disabled_rounded,
                    title: 'Location permission is turned off',
                    body: 'Muqaddim needs location permission to work out which '
                        'way Makkah is. You can grant it in Settings, under '
                        'Apps → Muqaddim → Permissions.',
                  ),
                QiblaReadiness.locationOff => _Blocked(
                    icon: Icons.location_off_rounded,
                    title: 'Location is switched off',
                    body: 'Turn location on and try again.',
                    action: 'Try again',
                    onAction: _retry,
                  ),
                QiblaReadiness.noBrowser => const _Blocked(
                    icon: Icons.phone_android_rounded,
                    title: 'Qibla needs the phone app',
                    body: 'A live compass needs a magnetometer, which a browser '
                        'cannot reach. Prayer times and the Islamic date work '
                        'here as normal.',
                  ),
              };
            },
          ),
        ],
      ),
    );
  }
}

enum QiblaReadiness {
  ready,
  needsPermission,
  deniedForever,
  locationOff,

  /// A browser tab. The one platform that can be ruled out without trying.
  noBrowser,
}

/// The live compass.
class _Compass extends StatefulWidget {
  const _Compass();

  @override
  State<_Compass> createState() => _CompassState();
}

class _CompassState extends State<_Compass> {
  bool _wasAligned = false;

  /// How long the compass gets to produce its FIRST reading before the screen
  /// stops pretending it is loading.
  ///
  /// ⚠️ THIS IS THE REST OF DEVICE FINDING #44, AND IT IS NOT A TIMING TWEAK.
  ///
  /// On a DS CL3 Lite, Android 14, 2026-09-14: the Qibla screen span for ever
  /// with location on and permission granted. `logcat` carried 1,121 lines of
  ///
  ///     D FlutterCompass: Compass sensor is unreliable, device calibration is
  ///     needed.
  ///
  /// and NOT ONE emitted event. The plugin does not surface an uncalibrated
  /// magnetometer as an error or as a null heading — it logs, drops the
  /// reading, and returns. So the stream stays in `ConnectionState.waiting`
  /// permanently and a `StreamBuilder` has nothing to react to.
  ///
  /// That is why this survived a full rebuild of the screen: there is no error
  /// to catch and no bad value to test. The only observable is SILENCE, and
  /// the only way to notice silence is to time it.
  ///
  /// Most phones need a figure-of-eight before their magnetometer settles, so
  /// this is the common case rather than a broken device — which is exactly
  /// why it must be explained rather than spun at.
  static const firstReadingBudget = Duration(seconds: 5);

  Timer? _firstReading;
  bool _heardFromSensor = false;
  bool _sensorIsSilent = false;

  /// The bearing to the Kaaba from here.
  ///
  /// ── ⚠️ WHY THIS IS NOT `FlutterQiblah.qiblahStream` ANY MORE ────────────
  ///
  /// That stream is `combineLatest(FlutterCompass.events, getPositionStream())`
  /// — and `combineLatest` emits NOTHING until both sides have spoken. The
  /// compass ticks immediately; a GPS fix indoors often never arrives at all.
  /// So the screen sat in `ConnectionState.waiting` forever and rendered a
  /// spinner, on two real phones with every permission granted. It was never a
  /// missing sensor and never a denied permission — it was a wait with no end.
  ///
  /// A position is still needed, but not a LIVE one: the qibla bearing moves by
  /// well under a degree across a whole city, so the organisation's configured
  /// location is a correct input rather than a degraded one. It is available
  /// synchronously, so the compass draws on the first frame.
  ///
  /// [_sharpen] then quietly improves it from the last known fix if the phone
  /// happens to have one. That call cannot block anything: if it never returns,
  /// the screen is already working.
  double _offset =
      qiblaOffsetFromNorth(OrgLocation.latitude, OrgLocation.longitude);

  @override
  void initState() {
    super.initState();
    _sharpen();
    _startListeningForSilence();
  }

  Future<void> _sharpen() async {
    try {
      // ⚠️ LAST KNOWN, NOT A FRESH FIX. `getCurrentPosition` is the call that
      // hangs indoors; this one returns whatever the OS already had, or null,
      // and returns it now.
      final last = await Geolocator.getLastKnownPosition();
      if (last == null || !mounted) return;
      setState(() =>
          _offset = qiblaOffsetFromNorth(last.latitude, last.longitude));
    } catch (_) {
      // The organisation's location stands. Nothing to report: the screen is
      // already pointing the right way.
    }
  }

  void _startListeningForSilence() {
    _firstReading?.cancel();
    _firstReading = Timer(firstReadingBudget, () {
      if (!_heardFromSensor && mounted) {
        setState(() => _sensorIsSilent = true);
      }
    });
  }

  void _retryCalibration() {
    setState(() {
      _sensorIsSilent = false;
      _heardFromSensor = false;
    });
    _startListeningForSilence();
  }

  @override
  void dispose() {
    _firstReading?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final events = FlutterCompass.events;
    if (events == null) return const _NoCompass();

    return StreamBuilder<CompassEvent>(
      stream: events,
      builder: (context, snap) {
        if (snap.hasData) {
          _heardFromSensor = true;
          _firstReading?.cancel();
        }

        // ⚠️ SILENCE IS A STATE, AND IT IS THE MOST COMMON ONE ON A COLD
        // PHONE. Say what is wrong and what to do about it, rather than
        // spinning at somebody who is trying to face the Kaaba.
        if (_sensorIsSilent && !_heardFromSensor) {
          return _Blocked(
            icon: Icons.explore_off_rounded,
            title: 'Your compass needs calibrating',
            body: 'Hold the phone flat and move it in a figure of eight a few '
                'times. The magnetometer has not settled yet, so it '
                'is not reporting a direction.',
            action: 'Try again',
            onAction: _retryCalibration,
          );
        }

        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // ⚠️ THE ONLY PLACE THAT MAY DECLARE A DEVICE COMPASS-LESS, and now it
        // asks a question that can actually be answered. A `CompassEvent` with
        // a null heading is the platform saying it has no magnetometer — which
        // is a real answer, unlike waiting on a satellite and calling the
        // silence a missing sensor.
        final heading = snap.data?.heading;
        if (snap.hasError || heading == null) return const _NoCompass();

        // ⚠️ NORMALISED TO -180..180 BEFORE ANY DECISION IS MADE ON IT.
        //
        // `off` is how far the phone is from the Qibla, in 0..360 — so being 2°
        // off to the left reads as 358, which is neither "close to zero" nor
        // "turn a little". Wrapping it first is what makes both the aligned
        // test and the direction of the turn correct at the seam.
        //
        // Positive means Makkah is CLOCKWISE from where the phone points, so
        // the person turns right.
        //
        // ⚠️ `qiblaOffAngle` REPRODUCES THE PLUGIN'S SIGN EXACTLY. `QiblaDial` and
        // `_Guidance` were built and verified against it; only where the
        // POSITION comes from has changed. A compass that pointed correctly
        // before still does.
        final off = qiblaOffAngle(heading: heading, offsetFromNorth: _offset);
        final turn = shortestTurn(off);
        final isAligned = isFacingQibla(off);

        if (isAligned && !_wasAligned) {
          _wasAligned = true;
          AppFeedback.successHaptic();
        } else if (!isAligned && _wasAligned) {
          _wasAligned = false;
        }

        return LayoutBuilder(
          builder: (context, box) {
            // The dial takes what it can and stops — on a tall phone it should
            // not grow into the guidance below it, and on a short one it has to
            // give way first.
            final dial = math.min(box.maxWidth - spaceScreen * 2,
                math.max(200.0, box.maxHeight * 0.46));

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceLarge, spaceScreen, spaceXL),
              child: Column(
                children: [
                  SizedBox(
                    width: dial,
                    height: dial,
                    child: QiblaDial(
                      // The whole rose turns under a fixed marker, which is how
                      // a real compass reads: the world moves, the needle does
                      // not.
                      heading: -heading,
                      qiblahFromNorth: _offset,
                      isAligned: isAligned,
                    ),
                  ),
                  const SizedBox(height: spaceXL),
                  _Guidance(turn: turn, isAligned: isAligned),
                  const SizedBox(height: spaceLarge),
                  Text(
                    'Hold the phone flat. If it wanders, move it in a figure of '
                    'eight, away from metal.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

}

/// Turn left, turn right, or you are there.
///
/// ⚠️ NO DEGREE READOUT, DELIBERATELY. The owner's instruction, and it is the
/// better design: a bearing is a number to be converted, while "turn right" is
/// an instruction to be followed. The only figure worth showing is the one that
/// says you have arrived, and that is a sentence rather than a figure.
class _Guidance extends StatelessWidget {
  final double turn;
  final bool isAligned;

  const _Guidance({required this.turn, required this.isAligned});

  @override
  Widget build(BuildContext context) {
    if (isAligned) {
      return Semantics(
        liveRegion: true,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: spaceLarge, vertical: spaceMedium),
              decoration: BoxDecoration(
                color: colorSuccess.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(radiusPill),
                border: Border.all(color: colorSuccess.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: colorSuccess, size: 22),
                  const SizedBox(width: spaceSmall),
                  Text(
                    'You are facing the Qibla',
                    style: AppTextStyles.headlineMedium
                        .copyWith(color: colorSuccess),
                  ),
                ],
              ),
            ),
            const SizedBox(height: spaceSmall),
            Text(
              'Makkah is straight ahead.',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
          ],
        ),
      );
    }

    final right = turn > 0;
    // How far, in words. A person turning their body does not need a figure,
    // but they do need to know whether this is a shuffle or a half-circle.
    final magnitude = qiblaGuidance(turn)?.magnitude ?? 'a little';

    return Semantics(
      liveRegion: true,
      label: 'Turn ${right ? 'right' : 'left'}, $magnitude',
      child: ExcludeSemantics(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  right
                      ? Icons.turn_right_rounded
                      : Icons.turn_left_rounded,
                  size: 34,
                  color: context.accent,
                ),
                const SizedBox(width: spaceSmall),
                Text(
                  right ? 'Turn right' : 'Turn left',
                  style: AppTextStyles.displayMedium
                      .copyWith(color: context.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: spaceMicro),
            Text(
              magnitude,
              style: AppTextStyles.bodyLarge
                  .copyWith(color: context.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// The compass rose, the Kaaba marker and the ring, at a given heading.
///
/// Public — not `_Dial` — so a preview golden renders THIS widget rather than
/// a copy of it, the way `LeaderboardPodium` is. It is pure: heading in,
/// picture out, no compass stream and no location, which is the only reason it
/// can be rendered in a test at all.
class QiblaDial extends StatelessWidget {
  /// Rotation of the rose, in degrees.
  final double heading;

  /// Where Makkah sits, in degrees clockwise from true north.
  final double qiblahFromNorth;

  final bool isAligned;

  const QiblaDial({
    required this.heading,
    required this.qiblahFromNorth,
    required this.isAligned,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final ring = isAligned ? colorSuccess : context.accent;

    return Stack(
      alignment: Alignment.center,
      children: [
        // The rose. Turns with the phone; everything drawn on it — the ticks,
        // the letters, the Kaaba — turns with it, which is what makes the
        // marker meaningful rather than decorative.
        AnimatedRotation(
          turns: heading / 360,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          child: CustomPaint(
            painter: _RosePainter(
              tick: context.hairline,
              cardinal: context.textSecondary,
              ring: ring,
              qiblahFromNorth: qiblahFromNorth,
              marker: ring,
              isDark: context.isDark,
            ),
            child: const SizedBox.expand(),
          ),
        ),

        // The fixed index at the top — where "ahead" is. It does not rotate,
        // because the phone is what it represents.
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.arrow_drop_down_rounded, size: 34, color: ring),
          ),
        ),

        // The centre. Reads as the still point the rose turns around.
        Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.cardSurface,
            border: Border.all(color: ring.withValues(alpha: 0.5), width: 1.5),
            boxShadow: context.shadowCard,
          ),
          child: Icon(
            Icons.mosque_rounded,
            size: 34,
            color: isAligned ? colorSuccess : context.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _RosePainter extends CustomPainter {
  final Color tick;
  final Color cardinal;
  final Color ring;
  final Color marker;
  final double qiblahFromNorth;
  final bool isDark;

  const _RosePainter({
    required this.tick,
    required this.cardinal,
    required this.ring,
    required this.marker,
    required this.qiblahFromNorth,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ring.withValues(alpha: 0.35),
    );

    // Ticks every 6°, longer every 30°. Fine enough to read as an instrument,
    // coarse enough not to moiré on a 320dp screen.
    for (var deg = 0; deg < 360; deg += 6) {
      final major = deg % 30 == 0;
      final a = (deg - 90) * math.pi / 180;
      final outer = r - 6;
      final inner = outer - (major ? 14 : 7);
      canvas.drawLine(
        c + Offset(math.cos(a) * inner, math.sin(a) * inner),
        c + Offset(math.cos(a) * outer, math.sin(a) * outer),
        Paint()
          ..strokeWidth = major ? 2 : 1
          ..color = major ? cardinal.withValues(alpha: 0.55) : tick,
      );
    }

    for (final (deg, letter) in const [
      (0, 'N'),
      (90, 'E'),
      (180, 'S'),
      (270, 'W'),
    ]) {
      final a = (deg - 90) * math.pi / 180;
      final at = c + Offset(math.cos(a), math.sin(a)) * (r - 38);
      final tp = TextPainter(
        text: TextSpan(
          text: letter,
          style: AppTextStyles.labelSmall.copyWith(
            color: deg == 0 ? ring : cardinal,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }

    // The Kaaba marker, at Makkah's true bearing. This is the whole point of
    // the rose turning: the marker sits where Makkah actually is, so bringing
    // it under the fixed index at the top means facing it.
    final qa = (qiblahFromNorth - 90) * math.pi / 180;
    final tip = c + Offset(math.cos(qa), math.sin(qa)) * (r - 6);
    final base = c + Offset(math.cos(qa), math.sin(qa)) * (r - 30);
    final across = Offset(-math.sin(qa), math.cos(qa)) * 9;

    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(base.dx + across.dx, base.dy + across.dy)
        ..lineTo(base.dx - across.dx, base.dy - across.dy)
        ..close(),
      Paint()..color = marker,
    );
  }

  @override
  bool shouldRepaint(_RosePainter old) =>
      old.qiblahFromNorth != qiblahFromNorth ||
      old.ring != ring ||
      old.isDark != isDark;
}

/// Why the compass is not showing, and what to do about it.
class _Blocked extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  const _Blocked({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(spaceScreen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.insetSurface,
                border: Border.all(color: context.hairline),
              ),
              child: Icon(icon, size: 40, color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineLarge
                  .copyWith(color: context.textPrimary),
            ),
            const SizedBox(height: spaceSmall),
            Text(
              body,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
            if (action != null && onAction != null) ...[
              const SizedBox(height: spaceLarge),
              SizedBox(
                width: 240,
                child: PrimaryButton(label: action!, onPressed: onAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What a phone without a magnetometer is told.
///
/// ⚠️ EXTRACTED SO IT IS SAID ONCE. Two paths reach it — the platform offering
/// no compass stream at all, and a stream whose readings have no heading — and
/// they are the same answer to the person holding the phone. Two copies of this
/// text is how one of them ends up saying something slightly different.
class _NoCompass extends StatelessWidget {
  const _NoCompass();

  @override
  Widget build(BuildContext context) => const _Blocked(
        icon: Icons.explore_off_rounded,
        title: 'This phone has no compass',
        body: 'Muqaddim asked the phone for a compass reading and it has '
            'none to give — the magnetometer this needs is one some '
            'handsets are built without.\n\n'
            'Nothing else is affected: prayer times, the Islamic date and '
            'the rest of the app work exactly as before.',
      );
}
