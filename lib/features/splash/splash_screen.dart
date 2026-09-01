import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../app/theme.dart';
import '../../core/finance_report.dart';
import '../../widgets/geometric_pattern_overlay.dart';

part 'splash_screen.g.dart';

/// False until the splash has played once — SUGGESTIONS S1.1.
///
/// ⚠️ `keepAlive`, AND THAT IS THE WHOLE POINT. An auto-disposed provider would
/// reset the moment nothing watched it, and the splash would replay on the way
/// back from any screen that dropped the last listener. It plays once per
/// process, which is what "on launch" means.
///
/// The router watches this and holds every route at `/splash` while it is
/// false. Deliberately NOT a `Navigator.push` from inside the splash: routing
/// decisions live in `router.dart`, and a screen that navigates itself is the
/// one that fights the guard on a cold start from a notification.
@Riverpod(keepAlive: true)
class SplashComplete extends _$SplashComplete {
  @override
  bool build() => false;

  void done() => state = true;
}

/// The first two and a half seconds.
///
/// ── WHY SPEND THEM AT ALL ─────────────────────────────────────────────────
///
/// The app used to flash a white frame before the first screen rendered. That
/// time is already being spent — Flutter is starting, Hive is opening, the
/// session is being restored — so the choice is not "splash or no wait", it is
/// "a considered wait or a white flash".
///
/// ⚠️ AND IT EARNS ITS KEEP. The four PDF fonts are ~1–2 MB of TTF that the
/// finance report parses on first build; on the cheapest Android that is a
/// visible stall the first time anybody generates a statement. They are warmed
/// here, inside a window the user is already waiting through.
///
/// ── COLD START ONLY ───────────────────────────────────────────────────────
///
/// This is mounted by a route, and the flag that releases it is `keepAlive`, so
/// backgrounding and returning does not replay it. Two and a half seconds is
/// generous exactly once; on every resume it would be an obstacle.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  /// One controller for the whole sequence, read at different intervals.
  ///
  /// Five controllers with five durations would need five disposals and would
  /// drift out of step; `Interval` on a single 2500ms timeline keeps the
  /// choreography readable as the times it was specified in.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );

  // The timings are the owner's, kept as written so the spec and the code can
  // be read side by side. Fractions of 2500ms.
  static const _logoIn = Interval(0.08, 0.32, curve: Curves.easeOutBack);
  static const _textIn = Interval(0.32, 0.48, curve: Curves.easeOutCubic);
  static const _jiggle = Interval(0.48, 0.60, curve: Curves.linear);
  static const _breathe = Interval(0.72, 0.88, curve: Curves.easeInOut);
  static const _fadeOut = Interval(0.88, 1.0, curve: Curves.easeIn);

  @override
  void initState() {
    super.initState();

    _c.forward().whenComplete(() {
      // Flipping the flag is all this does. The router decides where that
      // leads — signed in goes to a dashboard, signed out to login.
      if (mounted) ref.read(splashCompleteProvider.notifier).done();
    });

    // Fire and forget, inside the window the user is already waiting through.
    // A failure here must never hold up the splash: the report falls back to
    // loading them on demand, which is what it did before.
    unawaited(warmReportFonts());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Dampened oscillation, not a random shake — the owner's spec is explicit.
  /// Six control points over the jiggle window, each smaller than the last.
  double _jiggleOffset(double t) {
    const points = [0.0, 6.0, -5.0, 4.0, -3.0, 2.0, 0.0];
    final scaled = t * (points.length - 1);
    final i = scaled.floor().clamp(0, points.length - 2);
    return points[i] + (points[i + 1] - points[i]) * (scaled - i);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The token, not literal black — black is harsher than this app's own
      // dark tone and would read as a different product for two seconds.
      backgroundColor: colorNavy,
      body: Stack(
        children: [
          const Positioned.fill(
            child: GeometricPatternOverlay(
              opacity: 0.06,
              variant: PatternVariant.hero,
            ),
          ),
          Center(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final v = _c.value;
                final logoT = _logoIn.transform(v);
                final textT = _textIn.transform(v);
                final jiggleT = _jiggle.transform(v);
                final breatheT = _breathe.transform(v);

                // 1.0 → 1.06 → 1.0 across the breathe window.
                final breathe = 1 + 0.06 * (1 - (breatheT * 2 - 1).abs());

                return Opacity(
                  opacity: 1 - _fadeOut.transform(v),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: Offset(
                          _jiggleOffset(jiggleT),
                          60 * (1 - logoT),
                        ),
                        child: Transform.scale(
                          scale: (0.7 + 0.3 * logoT) * breathe,
                          child: _Logo(),
                        ),
                      ),
                      const SizedBox(height: spaceLarge),
                      Transform.translate(
                        offset: Offset(-40 * (1 - textT), 0),
                        child: Opacity(
                          opacity: textT,
                          child: const Text(
                            'Muqaddim',
                            // Explicit white: this sits on navy, and the text
                            // styles carry no colour of their own.
                            style: AppTextStyles.displayLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 112,
        height: 112,
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          // The same frosted disc the login screen gives it — the mark is a
          // colour logo and sinks into navy without a surface under it.
          color: colorWhite.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(color: colorWhite.withValues(alpha: 0.20)),
        ),
        child: Image.asset(
          'assets/images/logo.png',
          errorBuilder: (_, __, ___) => const Icon(
            Icons.account_balance_rounded,
            size: 52,
            color: colorWhite,
          ),
        ),
      );
}
