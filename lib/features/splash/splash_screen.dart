import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../app/theme.dart';
import '../../providers/auth_provider.dart';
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

  /// Signed in, animation over, and still no profile to route on.
  bool get _stuck =>
      ref.watch(splashCompleteProvider) &&
      ref.watch(currentProfileProvider).hasError &&
      ref.watch(hasSessionProvider);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The token, not literal black — black is harsher than this app's own
      // dark tone and would read as a different product for two seconds.
      backgroundColor: context.deep,
      body: Stack(
        children: [
          const Positioned.fill(
            child: GeometricPatternOverlay(
              opacity: 0.06,
              variant: PatternVariant.hero,
            ),
          ),
          // ⚠️ THE ONE STATE THIS SCREEN IS HELD IN ON PURPOSE.
          //
          // `router.dart` keeps somebody here when they have a session but the
          // profile could not be fetched and none was cached — signed in, and
          // unreachable. It used to send them to /login instead, which asked
          // for a password it had no way to check.
          //
          // Held with nothing said, this is a splash that never ends, and a
          // hang is not an exception: it needs a real state and a way out.
          if (_stuck)
            Positioned(
              left: spaceScreen,
              right: spaceScreen,
              bottom: spaceXL,
              child: _Unreachable(onRetry: () {
                ref.invalidate(currentProfileProvider);
              }),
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
  // ⚠️ THE FROSTED DISC IS GONE, AND ITS REASON WENT WITH IT.
  //
  // It read: "the mark is a colour logo and sinks into navy without a surface
  // under it". That was true of the old mark. The shield is a bright blue body
  // with a red border and a white crescent — it holds against navy on its own,
  // and a translucent CIRCLE behind a pointed SHIELD is two silhouettes
  // arguing rather than a surface helping.
  //
  // Put it back by restoring the `decoration` below if it reads better on a
  // real screen; the sizing already accounts for the padding being gone.
  Widget build(BuildContext context) => SizedBox(
        width: 132,
        height: 132,
        child: Image.asset(
          'assets/images/logov3.png',
          // ⚠️ THE ARTWORK IS 1254² AND THIS SLOT IS 132. Without a bound it
          // decodes to ~6.3 MB of bitmap on the first frame of the app, which
          // is the frame least able to afford it. 132 × 3 covers the densest
          // screen this ships to.
          cacheWidth: 396,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => Icon(
            Icons.account_balance_rounded,
            size: 52,
            color: context.onHeader,
          ),
        ),
      );
}

/// "We cannot reach the server", said on the splash.
///
/// Reached only by somebody who signed in on another install, or cleared the
/// app's data, and has no connection now — everybody else is carried through by
/// `ProfileCache`. It says what is true (signed in, not reachable), what is
/// needed (one connection, once), and offers the two things that can help.
class _Unreachable extends StatelessWidget {
  const _Unreachable({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.cloud_off_rounded, color: context.onHeaderSoft, size: 28),
        const SizedBox(height: spaceMedium),
        Text(
          "Can't reach the server",
          textAlign: TextAlign.center,
          style: AppTextStyles.headlineMedium.copyWith(color: context.onHeader),
        ),
        const SizedBox(height: spaceSmall),
        Text(
          'You are still signed in. Muqaddim needs one connection to load '
          'your account on this device, and then it works offline.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(color: context.onHeaderSoft),
        ),
        const SizedBox(height: spaceLarge),
        FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}
