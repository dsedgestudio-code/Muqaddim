import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_qiblah/flutter_qiblah.dart';
import 'package:geolocator/geolocator.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/app_feedback.dart';
import '../../widgets/geometric_pattern_overlay.dart';
import '../../widgets/primary_button.dart';

/// The direction of the Kaaba from wherever the phone is.
///
/// Features precision circular compass dial, glowing Kaaba alignment indicator,
/// distance card, and haptic snap when aligned with Makkah.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  // The timeout is the third guard described on _check: even a platform call
  // that hangs cannot leave this screen spinning indefinitely.
  late Future<_QiblaReadiness> _readiness = _checkGuarded();

  Future<_QiblaReadiness> _checkGuarded() => _check().timeout(
        const Duration(seconds: 3),
        onTimeout: () => _QiblaReadiness.unsupported,
      );

  @override
  void dispose() {
    FlutterQiblah().dispose();
    super.dispose();
  }

  /// ⚠️ THIS FUTURE MUST ALWAYS COMPLETE. That is the whole point of it.
  ///
  /// The screen showed a spinner forever in Chrome, and the reason was not a
  /// slow sensor — it was that `flutter_qiblah` has no web implementation, so
  /// `androidDeviceSensorSupport()` never resolved. `FutureBuilder` renders its
  /// loading branch until it has data, and a Future that never completes and
  /// never throws leaves it spinning for as long as the screen is open.
  ///
  /// Three guards, because a hanging platform channel can happen for reasons
  /// other than the one we know about:
  ///
  /// 1. **Web short-circuits before touching the plugin.** A compass needs a
  ///    magnetometer; a browser tab does not have one. Say so immediately
  ///    rather than asking the platform a question it cannot answer.
  /// 2. **A timeout.** Any call that has not answered in three seconds is not
  ///    going to. Better a clear "unavailable" than an indefinite spinner.
  /// 3. **A catch.** An exception used to be indistinguishable from loading,
  ///    because `snapshot.hasData` is false in both cases.
  Future<_QiblaReadiness> _check() async {
    // A browser has no magnetometer, and the plugin has no web implementation
    // to say so with — asking it just hangs.
    if (kIsWeb) return _QiblaReadiness.unsupported;

    try {
      final hasSensor =
          await FlutterQiblah.androidDeviceSensorSupport() ?? false;
      if (!hasSensor) return _QiblaReadiness.noSensor;

      final status = await FlutterQiblah.checkLocationStatus();
      if (!status.enabled) return _QiblaReadiness.locationOff;
      if (status.status == LocationPermission.denied) {
        return _QiblaReadiness.needsPermission;
      }
      if (status.status == LocationPermission.deniedForever) {
        return _QiblaReadiness.deniedForever;
      }
      return _QiblaReadiness.ready;
    } catch (_) {
      return _QiblaReadiness.unsupported;
    }
  }

  Future<void> _requestPermission() async {
    await FlutterQiblah.requestPermissions();
    if (!mounted) return;
    setState(() => _readiness = _checkGuarded());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Left-aligned like every other header. A single centred title on one
      // utility screen was the only one in the app, and the inconsistency read
      // as an accident rather than emphasis.
      appBar: const AppHeader(title: 'Al-Qibla Direction'),
      body: Stack(
        children: [
          const Positioned.fill(
            child: GeometricPatternOverlay(
              opacity: 0.12,
              variant: PatternVariant.geo,
              color: colorAccent,
            ),
          ),
          FutureBuilder<_QiblaReadiness>(
            future: _readiness,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return switch (snap.data!) {
                _QiblaReadiness.ready => const _Compass(),
                _QiblaReadiness.needsPermission => _Blocked(
                    icon: Icons.location_searching_rounded,
                    title: 'Location permission needed',
                    body: 'Qibla direction is computed mathematically on your device using your coordinates. Your location is never uploaded.',
                    action: 'Allow location',
                    onAction: _requestPermission,
                  ),
                _QiblaReadiness.deniedForever => const _Blocked(
                    icon: Icons.location_disabled_rounded,
                    title: 'Location is disabled',
                    body: 'Please enable location permissions for Muqaddim in device settings to calculate Qibla.',
                  ),
                _QiblaReadiness.locationOff => _Blocked(
                    icon: Icons.location_off_rounded,
                    title: 'Location is switched off',
                    body: 'Please turn on GPS/Location on your device to continue.',
                    action: 'Try again',
                    onAction: () => setState(() => _readiness = _checkGuarded()),
                  ),
                _QiblaReadiness.noSensor => const _Blocked(
                    icon: Icons.explore_off_rounded,
                    title: 'Compass sensor not available',
                    body: 'This device does not have a built-in magnetometer. Daily prayer times and Islamic date remain fully functional.',
                  ),
                _QiblaReadiness.unsupported => const _Blocked(
                    icon: Icons.explore_off_rounded,
                    title: 'Qibla needs the phone app',
                    body: 'A live compass needs a magnetometer, which a browser '
                        'cannot reach. Open Muqaddim on your phone for Qibla '
                        'direction — prayer times and the Islamic date work '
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

enum _QiblaReadiness {
  ready,
  needsPermission,
  deniedForever,
  locationOff,
  noSensor,

  /// The platform cannot answer at all — a browser tab, or a plugin call that
  /// hung or threw. Distinct from noSensor, which is a real device saying no.
  unsupported,
}

class _Compass extends StatefulWidget {
  const _Compass();

  @override
  State<_Compass> createState() => _CompassState();
}

class _CompassState extends State<_Compass> {
  bool _wasAligned = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QiblahDirection>(
      stream: FlutterQiblah.qiblahStream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snap.hasData) {
          return const _Blocked(
            icon: Icons.explore_off_rounded,
            title: 'Waiting for sensor reading',
            body: 'Move the phone in a figure-8 motion away from metal objects to calibrate.',
          );
        }

        final d = snap.data!;
        final isAligned = (d.qiblah).abs() < 3.5 || (360 - d.qiblah).abs() < 3.5;

        // Trigger subtle haptic click once when aligned with Makkah
        if (isAligned && !_wasAligned) {
          _wasAligned = true;
          AppFeedback.successHaptic();
        } else if (!isAligned) {
          _wasAligned = false;
        }

        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Direction Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isAligned ? colorSuccess.withValues(alpha: 0.15) : colorSkyLight.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(radiusPill),
                    border: Border.all(
                      color: isAligned ? colorSuccess : colorBorder,
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.mosque_rounded,
                        size: 18,
                        color: isAligned ? colorSuccess : colorNavy,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${d.offset.round()}° from North  ·  Makkah',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isAligned ? colorSuccess : colorNavy,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: spaceXL),

                // Compass Disc
                RepaintBoundary(
                  child: _CompassDisc(
                    qiblah: d.qiblah,
                    isAligned: isAligned,
                  ),
                ),

                const SizedBox(height: spaceXL),

                // Alignment Status Card
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: colorWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isAligned ? colorSuccess.withValues(alpha: 0.4) : colorBorder,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (isAligned ? colorSuccess : colorNavy).withValues(alpha: 0.06),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isAligned ? Icons.check_circle_rounded : Icons.screen_rotation_rounded,
                        color: isAligned ? colorSuccess : colorPrimary,
                        size: 24,
                      ),
                      const SizedBox(width: spaceMedium),
                      Expanded(
                        child: Text(
                          isAligned
                              ? 'Facing Kaaba precisely. Ready for Salah.'
                              : 'Rotate until the cyan needle points straight up.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: isAligned ? FontWeight.w600 : FontWeight.w400,
                            color: isAligned ? colorSuccess : colorTextPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CompassDisc extends StatelessWidget {
  final double qiblah;
  final bool isAligned;

  const _CompassDisc({
    required this.qiblah,
    required this.isAligned,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      height: 260,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: (isAligned ? colorAccent : colorNavy).withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [colorNavyMid, colorNavy],
                stops: [0.1, 1.0],
              ),
            ),
          ),
          CustomPaint(size: const Size.square(260), painter: _TicksPainter()),
          Transform.rotate(
            angle: qiblah * math.pi / 180,
            child: CustomPaint(
              size: const Size.square(260),
              painter: _NeedlePainter(isAligned: isAligned),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicksPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;
    final tick = Paint()
      ..color = colorWhite.withValues(alpha: 0.35)
      ..strokeWidth = 1;

    for (var deg = 0; deg < 360; deg += 30) {
      final isCardinal = deg % 90 == 0;
      final a = (deg - 90) * math.pi / 180;
      final outer = radius - 8;
      final inner = outer - (isCardinal ? 16 : 8);
      canvas.drawLine(
        centre + Offset(math.cos(a) * inner, math.sin(a) * inner),
        centre + Offset(math.cos(a) * outer, math.sin(a) * outer),
        tick,
      );
    }

    const cardinals = {0: 'N', 90: 'E', 180: 'S', 270: 'W'};
    for (final entry in cardinals.entries) {
      final a = (entry.key - 90) * math.pi / 180;
      final tp = TextPainter(
        text: TextSpan(
          text: entry.value,
          style: const TextStyle(
            color: colorWhite,
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final at = centre +
          Offset(math.cos(a), math.sin(a)) * (radius - 38) -
          Offset(tp.width / 2, tp.height / 2);
      tp.paint(canvas, at);
    }
  }

  @override
  bool shouldRepaint(_TicksPainter oldDelegate) => false;
}

class _NeedlePainter extends CustomPainter {
  final bool isAligned;
  const _NeedlePainter({required this.isAligned});

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;

    final needle = Path()
      ..moveTo(centre.dx, centre.dy - (radius - 32))
      ..lineTo(centre.dx - 12, centre.dy + 12)
      ..lineTo(centre.dx, centre.dy - 4)
      ..lineTo(centre.dx + 12, centre.dy + 12)
      ..close();

    final paint = Paint()
      ..color = isAligned ? colorAccent : colorAccentLight;

    canvas.drawPath(needle, paint);
    canvas.drawCircle(centre, 7, Paint()..color = colorWhite);
  }

  @override
  bool shouldRepaint(_NeedlePainter oldDelegate) => oldDelegate.isAligned != isAligned;
}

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
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 56, color: colorTextSecondary),
              const SizedBox(height: spaceStandard),
              Text(
                title,
                style: AppTextStyles.headlineMedium.copyWith(color: colorNavy),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: spaceSmall),
              Text(
                body,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium,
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
