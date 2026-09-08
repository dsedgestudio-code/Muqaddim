import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../../app/theme.dart';
import '../../core/leaderboard_period.dart';
import '../../models/leaderboard_standing.dart';
import '../../providers/settings_provider.dart' show appPrefs;
import '../../widgets/avatar.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/lottie_player.dart';
import 'leaderboard_summary_sheet.dart';

/// Whether this device has already seen the current period's reveal.
///
/// ── WHY THIS IS KEYED ON THE PERIOD, NOT ON A DATE ────────────────────────
/// "Show it on reveal day" sounds like a date comparison and is a trap:
/// `daysUntilNextLeaderboardReveal` counts DOWN to the next period and never
/// returns 0 (on the first day of a period the next one is a full ten days
/// out), so there is no day on which a date test fires. Worse, a date test
/// misses anyone who does not open the app that day — and the people most
/// worth showing a crowning to are exactly the ones who were not looking.
///
/// Keying on `(year, periodIndex)` fixes both. The reveal fires on the first
/// open of a period whenever that happens to be, and fires once.
///
/// ── A FRESH INSTALL IS MARKED SEEN, NOT SHOWN ─────────────────────────────
/// Someone opening the app for the first time has no standing to compare
/// against and no reason to care who was crowned before they arrived — a
/// ceremony would read as a splash screen. So the first call records the
/// period and returns false; the reveal begins with their second period.
class LeaderboardRevealGate {
  static const _key = 'leaderboard_reveal_period';

  /// Test seam. Production leaves this null and reads the app's own
  /// `SharedPreferences`; a test can hand in a map instead of standing up the
  /// plugin, and read back what was written.
  static Map<String, String>? debugStore;

  static String? _read() =>
      debugStore != null ? debugStore![_key] : appPrefs?.getString(_key);

  static void _write(String v) {
    if (debugStore != null) {
      debugStore![_key] = v;
      return;
    }
    // Fire and forget: the write is a courtesy to the next launch, and a
    // failed write costs one repeated ceremony, not correctness. Awaiting it
    // would hold the first frame of the reveal behind disk I/O.
    unawaited(appPrefs?.setString(_key, v) ?? Future<bool>.value(false));
  }

  static String _stamp(DateTime now) {
    final day = now.toUtc();
    return '${day.year}-${leaderboardPeriodIndex(day)}';
  }

  /// True exactly once per period, on the first call of that period.
  ///
  /// ⚠️ NOT A PURE PREDICATE — IT MARKS AS IT ANSWERS. That is deliberate:
  /// a separate `markSeen` would have to be called by whoever shows the
  /// overlay, and a caller that returned early (no champion yet, the widget
  /// disposed mid-await) would leave the period unmarked and re-fire the
  /// ceremony on every subsequent open. Marking here means the worst failure
  /// is a missed ceremony, not a loop.
  static bool claim(DateTime now) {
    final stamp = _stamp(now);
    final seen = _read();
    _write(stamp);
    // No stored value at all is a fresh install — recorded, not celebrated.
    return seen != null && seen != stamp;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// DIRECTION CONTRACT — rebuilt from the ground up, 2026-09-07.
//
// ⚠️ THIS REPLACES A REJECTED DIRECTION. The previous countdown was a serif
// numeral on flat navy with a gold rule under it; the owner rejected it along
// with the Year in Review. TASTE §34–35: name the dimension and match the
// correction to it. What failed was VISUAL DIRECTION, so the direction is
// replaced rather than adjusted.
//
// THESIS: The reveal is an INSTRUMENT. A machined dial counts the seconds down
//   on a dot-matrix readout, then settles to the centre and becomes the plinth
//   the podium is crowned on. One object, two jobs, no cut between them.
// OWN-WORLD: The app's OWN DARK palette — `colorDarkBg` ground, `colorDarkText`
//   for lit dots, `colorDarkTextMuted` for the engraved dial, `colorDarkAccent`
//   for the one live mark. Owner's decision, and legitimate because every one
//   of those is a shipped product token rather than a neutral chosen to match
//   a reference.
// FORM: Supplied reference (a machined timer) for STRUCTURE, TYPOGRAPHY,
//   COMPOSITION and RHYTHM only — concentric engraved rings, numerals set
//   around them, a dot-matrix readout in a band across the middle. Its charcoal
//   and chrome are NOT taken: TASTE/Color's standing rule is that a reference
//   never supplies colour. Owner asked for "just the seconds part", so the
//   readout counts seconds and nothing else.
// MATERIAL: Structure drawn clean, on the owner's instruction — rings, ticks,
//   numerals and dots, no bevels, no embossing, no inner shadows. Depth is a
//   later decision to be made against a render, not assumed now.
// CHOREOGRAPHY: The dial comes to the middle; the three top rankers rise from
//   the bottom; they are tugged out to their plinths; the ground falls away;
//   and then they are crowned IN PLACE — third, then second, then first, each
//   in its own metal — before the frame comes to rest.
//   ⚠️ THE AWARDING WAS ONE WREATH OVER ALL THREE AT THE GATHER, and the owner
//   replaced it after seeing it run: the three ranks are the point, so each is
//   awarded separately and in ascending order. The stage is therefore fully set
//   BEFORE the ceremony starts, which is why the tug now comes before the
//   wreaths rather than after them.
//   ⚠️ AND IT IS PACED TO BE WATCHED. Every window here was widened after the
//   same viewing: the first cut was correct and hurried.
// ═══════════════════════════════════════════════════════════════════════════

/// The crowning: a countdown on the dial, then the podium it resolves into.
///
/// ⚠️ IT TAKES THE PODIUM, NOT ONE CHAMPION. The choreography crowns three,
/// so a single standing cannot describe it. The caller passes the top of the
/// board in order; anything past three is ignored and fewer than three is a
/// legitimate small org rather than an error.
Future<void> showLeaderboardReveal(
  BuildContext context, {
  required List<LeaderboardStanding> podium,
  required String board,
}) {
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    // ⚠️ THE CEREMONY IS ITS OWN ROOM. It was a translucent scrim over the
    // board; the dial needs a real ground to be engraved into, and a dial
    // floating over a half-visible leaderboard reads as a dialog.
    barrierColor: _deep,
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, __, ___) =>
        LeaderboardRevealOverlay(podium: podium, board: board),
    transitionsBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  ));
}

/// Public so a preview golden can render each phase.
class LeaderboardRevealOverlay extends StatefulWidget {
  /// The top of the board, in order. Up to three are crowned.
  final List<LeaderboardStanding> podium;
  final String board;

  /// Starts the overlay at a given phase. Production always starts at
  /// [RevealPhase.countdown]; a golden needs to photograph the other two
  /// without waiting out a timer it cannot pump past reliably.
  final RevealPhase initialPhase;

  const LeaderboardRevealOverlay({
    required this.podium,
    required this.board,
    this.initialPhase = RevealPhase.countdown,
    super.key,
  });

  /// ⚠️ 700ms A TICK, NOT 320. The owner watched it on the phone and the
  /// verdict was that it ran too fast to feel deliberate. Seven seconds for
  /// ten counts is a countdown you watch rather than one that is over before
  /// you have registered it starting, and a tap still skips the whole thing.
  ///
  /// Public so the tests pace themselves off the real value rather than a
  /// copy of it — a hard-coded 320 in a test is a check that keeps passing
  /// after the thing it checks has changed.
  static const tick = Duration(milliseconds: 700);

  LeaderboardStanding get champion => podium.first;

  @override
  State<LeaderboardRevealOverlay> createState() =>
      _LeaderboardRevealOverlayState();
}

enum RevealPhase { countdown, wreath, summary }

class _LeaderboardRevealOverlayState extends State<LeaderboardRevealOverlay> {
  late RevealPhase _phase = widget.initialPhase;
  int _count = 10;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (_phase == RevealPhase.countdown) _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _timer = Timer.periodic(LeaderboardRevealOverlay.tick, (t) {
      if (!mounted) return;
      if (_count <= 1) {
        t.cancel();
        setState(() => _phase = RevealPhase.wreath);
        return;
      }
      setState(() => _count--);
    });
  }

  void _skipToWreath() {
    if (_phase != RevealPhase.countdown) return;
    _timer?.cancel();
    setState(() => _phase = RevealPhase.wreath);
  }

  void _wreathDone() {
    if (!mounted || _phase != RevealPhase.wreath) return;
    setState(() => _phase = RevealPhase.summary);
  }

  @override
  Widget build(BuildContext context) {
    // ⚠️ THE STATUS BAR IS NOT OURS UNTIL WE CLAIM IT, and on a device the
    // clock and the battery were drawing DARK on this near-black ground —
    // effectively invisible for the whole ceremony. The app is light-themed, so
    // the system had been told to use dark icons and nothing here countermanded
    // it. No golden shows the status bar, which is why this survived.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: _deep,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Material(
        color: _deep,
        child: GestureDetector(
        onTap: _skipToWreath,
        behavior: HitTestBehavior.opaque,
        // ⚠️ FULL BLEED, NOT CENTRED IN PADDING. The dial is the screen — an
        // instrument inset from every edge is a picture of an instrument.
        child: switch (_phase) {
          RevealPhase.countdown => _Countdown(count: _count),
          RevealPhase.wreath => _Crowning(
              key: const ValueKey('wreath'),
              podium: widget.podium,
              onDone: _wreathDone,
            ),
          // ⚠️ IT USED TO APPEAR ON THE FRAME AFTER THE CROWNING ENDED, WITH
          // NOTHING BETWEEN. The owner's note was that it "just pops on the
          // screen", and he was describing a real seam: ten seconds of eased
          // movement handing off to a hard cut. The card now rises into place
          // on the same curve everything else uses.
          RevealPhase.summary => _Entrance(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(spaceScreen),
                  child: Center(
                    child: _RevealSummary(
                      key: const ValueKey('summary'),
                      champion: widget.champion,
                      board: widget.board,
                    ),
                  ),
                ),
              ),
            ),
          },
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE INSTRUMENT
// ═══════════════════════════════════════════════════════════════════════════

/// Engraving and lit values, from the app's shipped dark palette.
const Color _engraved = colorDarkTextMuted;
const Color _lit = colorDarkText;
const Color _live = colorDarkAccent;

/// ── THE GROUND IS A LADDER, NOT ONE STEP ──────────────────────────────────
///
/// ⚠️ THIS SCREEN USED ONLY `colorDarkBg`, AND THE OWNER'S WORD FOR THE RESULT
/// WAS "FLAT". He was right, and the diagnosis is specific rather than a
/// matter of taste: every mark on the ceremony was drawn at low alpha on the
/// single darkest value the app owns, so the plinths, the dial and the ground
/// were separated by two or three percent of luminance and nothing else.
///
/// The five steps below are the owner's own supplied `design_refs/dark
/// mode.jpg`, named by him for this screen. The app's shipped dark ladder maps
/// onto them one for one — `colorDarkBg`/`Surface`/`Card`/`CardElev`/
/// `AccentDeep` — but the shipped mid-steps are near-neutral navy by design,
/// and near-neutral is exactly what read as flat here. The ceremony takes the
/// saturated version.
///
/// TASTE/Color allows this and is the reason it is written down: a reference
/// does not supply colour, the product's palette does — and this ladder IS the
/// product's, from the file the dark theme was itself derived from, chosen by
/// the owner for this surface. It is scoped to the ceremony exactly as the
/// Year in Review's world is scoped to that screen.
const Color _deep = Color(0xFF000521); // the frame's edges
const Color _ground = Color(0xFF020C47); // the room
const Color _pool = Color(0xFF011F65); // the light the podium stands in
const Color _sheen = Color(0xFF0E4EB2); // a lit face
const Color _bright = Color(0xFF2078CF); // the one live edge

/// The dial: concentric engraved rings, ticks, and numerals set around them.
///
/// ⚠️ THE NUMERALS RIDE THE RING AND THE RING TURNS. That is the whole reason
/// this is a dial and not a circle with a number in it — the reference's
/// numbers belong to the mechanism, so as the count falls the ring rotates and
/// the engraving moves past the readout.
class _DialPainter extends CustomPainter {
  /// 0..1 through the countdown. Drives the rotation.
  final double progress;

  /// 1.0 full size; the crowning shrinks it as it settles to centre.
  final double scale;

  /// Fades the whole instrument out under the podium.
  final double opacity;

  const _DialPainter({
    required this.progress,
    this.scale = 1,
    this.opacity = 1,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0.01) return;
    // Centred off the left edge, as the reference's dial is — the instrument
    // continues past the frame rather than sitting politely inside it.
    final c = Offset(size.width * 0.30, size.height * 0.5);
    // ⚠️ SIZED SO THE BANDS ARE READABLE, NOT SO THEY FILL THE FRAME. At 0.92
    // the outer ring ran almost entirely off-screen and the engraving showed
    // only as fragments in the corners — a vignette, not an instrument. The
    // reference's dial bleeds past one edge and stays legible everywhere else.
    final base = size.shortestSide * 0.72 * scale;

    // A slow turn, a fifth of a revolution across the whole count.
    final turn = progress * math.pi * 0.4;

    for (final ring in const [1.0, 0.78, 0.56]) {
      final r = base * ring;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _engraved.withValues(alpha: 0.22 * opacity),
      );
    }

    // Ticks and numerals on the outer ring.
    final r = base;
    for (var i = 0; i < 60; i++) {
      final a = turn + (i / 60) * 2 * math.pi;
      final dir = Offset(math.cos(a), math.sin(a));
      final major = i % 5 == 0;
      canvas.drawLine(
        c + dir * (r - (major ? 12 : 6)),
        c + dir * r,
        Paint()
          ..strokeWidth = 1
          ..color = _engraved.withValues(alpha: (major ? 0.42 : 0.2) * opacity),
      );

      if (major) {
        final tp = TextPainter(
          text: TextSpan(
            text: i.toString().padLeft(2, '0'),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              height: 1,
              letterSpacing: 0.5,
              color: _engraved.withValues(alpha: 0.5 * opacity),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        // Set radially, like an engraved bezel — the numerals lean with the
        // ring rather than staying upright, which is what makes it a dial.
        canvas.save();
        canvas.translate(c.dx + dir.dx * (r - 30), c.dy + dir.dy * (r - 30));
        canvas.rotate(a + math.pi / 2);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.progress != progress || old.scale != scale || old.opacity != opacity;
}

/// The readout — seconds, drawn dot by dot.
///
/// ⚠️ DRAWN, NOT SET IN A FONT. The app bundles no dot-matrix face and TASTE
/// forbids fetching one at runtime, so the glyphs are a 5x7 bitmap painted as
/// discs. That is also the honest way to get the reference's readout: its
/// character comes from the grid being visible, which a font at small size
/// would lose.
class _MatrixPainter extends CustomPainter {
  final String value;
  final double opacity;

  const _MatrixPainter({required this.value, required this.opacity});

  static const _glyphs = <String, List<String>>{
    '0': ['01110', '10001', '10011', '10101', '11001', '10001', '01110'],
    '1': ['00100', '01100', '00100', '00100', '00100', '00100', '01110'],
    '2': ['01110', '10001', '00001', '00010', '00100', '01000', '11111'],
    '3': ['11111', '00010', '00100', '00010', '00001', '10001', '01110'],
    '4': ['00010', '00110', '01010', '10010', '11111', '00010', '00010'],
    '5': ['11111', '10000', '11110', '00001', '00001', '10001', '01110'],
    '6': ['00110', '01000', '10000', '11110', '10001', '10001', '01110'],
    '7': ['11111', '00001', '00010', '00100', '01000', '01000', '01000'],
    '8': ['01110', '10001', '10001', '01110', '10001', '10001', '01110'],
    '9': ['01110', '10001', '10001', '01111', '00001', '00010', '01100'],
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0.01) return;
    const rows = 7;
    final cols = value.length * 5 + (value.length - 1);
    final pitch = math.min(size.width / cols, size.height / rows);
    final dot = pitch * 0.40;
    final ox = (size.width - cols * pitch) / 2 + pitch / 2;
    final oy = (size.height - rows * pitch) / 2 + pitch / 2;

    // ⚠️ THE UNLIT DOTS ARE DRAWN TOO. A readout that only shows lit cells is
    // a number; a readout with its whole grid visible is a display, and the
    // grid is what carries the reference's character.
    final off = Paint()..color = _lit.withValues(alpha: 0.05 * opacity);
    final on = Paint()..color = _lit.withValues(alpha: opacity);

    for (var ci = 0; ci < value.length; ci++) {
      final g = _glyphs[value[ci]];
      if (g == null) continue;
      final colBase = ci * 6;
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < 5; x++) {
          final lit = g[y][x] == '1';
          canvas.drawCircle(
            Offset(ox + (colBase + x) * pitch, oy + y * pitch),
            dot,
            lit ? on : off,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_MatrixPainter old) =>
      old.value != value || old.opacity != opacity;
}

/// The countdown: the dial turning, the seconds falling on the readout.
class _Countdown extends StatelessWidget {
  final int count;

  static const _from = 10;

  const _Countdown({required this.count});

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: ValueKey('count-$count'),
      fit: StackFit.expand,
      children: [
        // The same room the podium is crowned in. ⚠️ THE COUNTDOWN USED TO SIT
        // ON FLAT `colorDarkBg` while the crowning had a lit floor, so the
        // handoff between them was a visible jump in the ground itself — and
        // it was half of what the owner meant by "flat". One room, two acts.
        const ColoredBox(color: _deep, child: SizedBox.expand()),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              // On the dial's own centre, which sits off the left edge.
              center: const Alignment(-0.4, 0),
              radius: 0.72,
              colors: [
                _pool.withValues(alpha: 0.60),
                _ground.withValues(alpha: 0.40),
                _deep.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
        ),

        CustomPaint(painter: _DialPainter(progress: 1 - count / _from)),

        // The readout window, spanning the frame like the reference's band —
        // two hairlines and the space between them. Structure, not material:
        // no bevel, no recess, no inner shadow, per the owner's instruction to
        // draw it clean first.
        Center(
          child: Container(
            height: 108,
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0x336F82A0)),
                bottom: BorderSide(color: Color(0x336F82A0)),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: spaceSection, vertical: spaceMedium),
              // ⚠️ THE READOUT IS PAINTED DOTS, SO IT CARRIES NO TEXT. To a
              // screen reader that is a blank ceremony, and it was invisible to
              // the tests as well. The label is the honest fix for both.
              child: Semantics(
                container: true,
                label: '$count',
                liveRegion: true,
                child: AnimatedSwitcher(
                  // Slow enough to watch one numeral leave and the next
                  // arrive, rather than a hard cut dressed up as a fade.
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeInOut,
                  switchOutCurve: Curves.easeInOut,
                  child: CustomPaint(
                    key: ValueKey(count),
                    painter: _MatrixPainter(
                        value: count.toString().padLeft(2, '0'), opacity: 1),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),

        Positioned(
          left: 0,
          right: 0,
          bottom: spaceSection,
          child: SafeArea(
            top: false,
            child: Text(
              'Tap to skip',
              textAlign: TextAlign.center,
              style: AppTextStyles.labelSmall
                  .copyWith(color: _engraved.withValues(alpha: 0.7)),
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE CROWNING — the owner's choreography, on one clock
// ═══════════════════════════════════════════════════════════════════════════

/// ⚠️ ONE CONTROLLER FOR FIVE MOVEMENTS. The owner described a single
/// continuous moment: the dial settles, the three rise, the laurel plays, the
/// ground falls away, and then they are tugged back out to their places. Five
/// separate animations would drift apart at exactly the seams where the eye is
/// looking; phases off one clock cannot.
class _Crowning extends StatefulWidget {
  final List<LeaderboardStanding> podium;
  final VoidCallback onDone;

  const _Crowning({required this.podium, required this.onDone, super.key});

  @override
  State<_Crowning> createState() => _CrowningState();
}

/// Rises and fades in on the ceremony's own curve.
///
/// Deliberately not an `AnimatedSwitcher` on the phase: the crowning and the
/// summary do not cross-fade into one another, the crowning ends and the
/// summary arrives. This gives the arrival a length.
class _Entrance extends StatefulWidget {
  final Widget child;

  const _Entrance({required this.child});

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Reduce Motion gets the arrived state, not a faster arrival.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _grace.transform(_c.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 28),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// The tug. A little past the mark and back — the overshoot IS the gesture the
/// owner asked for, so it is a named curve rather than a magic tuple.
const Cubic _tug = Cubic(0.18, 1.24, 0.36, 1.0);

/// The ceremony's own ease.
///
/// ⚠️ NOT `easeOut`, AND NOT `easeInOut` EITHER. Both were tried on the phone
/// and the owner's words for the result were "clunky" and "not graceful". The
/// tell is the start: `easeOut` leaves at full speed, so every movement began
/// with a jolt. This is a long, symmetric, deeply eased curve — slow to leave,
/// slow to arrive, quick only in the middle where nothing is being read.
const Cubic _grace = Cubic(0.62, 0.02, 0.20, 1.0);

class _CrowningState extends State<_Crowning> with TickerProviderStateMixin {
  /// ⚠️ TEN SECONDS, AND THAT IS THE POINT.
  ///
  /// It was 4200ms, then 6000ms, and the owner's verdict both times was that
  /// it still ran too fast to be graceful. It is now three separate awards
  /// with a real pause in each, plus a settle — and the reason it can be this
  /// long is that a tap skips it and it fires once per half-month.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 10200),
  );

  /// One controller per wreath, all driven from the master clock rather than
  /// playing themselves — three self-playing Lotties would drift apart from
  /// each other and from the movement underneath them.
  late final List<AnimationController> _wreaths = [
    for (var i = 0; i < 3; i++)
      AnimationController(
          vsync: this, duration: const Duration(milliseconds: 1200)),
  ];

  bool _started = false;

  /// How much of the clock one award owns, and where the awards begin.
  ///
  /// ⚠️ THIRD FIRST, CHAMPION LAST, AND ONE AT A TIME. The first cut raised all
  /// three together and only then dropped wreaths on them in order — which, as
  /// the owner put it, gives the whole board away before the ceremony starts
  /// and leaves nothing to build to. Each place now arrives alone, is crowned
  /// alone, and only then takes its plinth, so the podium assembles itself and
  /// the champion is the last thing anybody sees arrive.
  static const _lead = 0.06;
  static const _act = 0.29;

  /// Slot 0 is the champion, 1 is second, 2 is third — the order the podium is
  /// indexed in. They are AWARDED in reverse, so third's act runs first.
  double _actStart(int slot) => _lead + (2 - slot) * _act;

  @override
  void initState() {
    super.initState();
    _clock.addListener(_drive);
    _clock.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });
  }

  /// ⚠️ NOT `initState`. Reading MediaQuery there is reading an inherited
  /// widget before this element is allowed to depend on one, and the first
  /// draft did exactly that — which is also why calling `onDone` from it would
  /// have been a setState during a build. Dependencies are ready here, and the
  /// guard makes it run once.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    // Reduce Motion gets the finished state, not a faster ceremony.
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone();
      });
    } else {
      _clock.forward();
    }
  }

  void _drive() {
    for (var i = 0; i < _wreaths.length; i++) {
      final s = _actStart(i);
      _wreaths[i].value = _window(s + 0.09, s + 0.21);
    }
    if (mounted) setState(() {});
  }

  /// Map the master clock onto one movement's own 0..1.
  double _window(double from, double to) =>
      ((_clock.value - from) / (to - from)).clamp(0.0, 1.0);

  @override
  void dispose() {
    _clock.dispose();
    for (final c in _wreaths) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final three = widget.podium.take(3).toList();

    // The dial hands over during the first arrival and is gone by the time
    // anyone is crowned — the instrument's job ended with the count.
    final fade = 1 - Curves.easeInOut.transform(_window(0.02, _lead + 0.16));
    final settle = Curves.easeOutCubic.transform(_window(0.0, 0.12));

    // The title names the finished thing, so it engraves in last.
    final titled = _grace.transform(_window(0.90, 1.0));

    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final centre = Offset(w / 2, h * 0.50);

        // ⚠️ THE PODIUM'S UNIT IS NOT THE WIDTH. Measuring it from `w` alone
        // draws a portrait composition and then, in landscape or on a tablet
        // in split view, draws the same one far too tall for the frame it is
        // in — the steps run off the bottom edge with the champion's head cut
        // off the top. Taking the smaller of the two makes one drawing that
        // fits every box it is given.
        final unit = math.min(w, h * 0.60);

        final stands = [
          for (var i = 0; i < three.length; i++) _Stand.of(i + 1, unit),
        ];

        // Each act, as three overlapping movements on the master clock.
        final acts = [
          for (var i = 0; i < three.length; i++)
            (
              // Up from below the frame to the middle of the stage.
              arrive: _grace.transform(_window(_actStart(i), _actStart(i) + 0.11)),
              // Out to its own plinth, shrinking as it goes. The tug's
              // overshoot lands it rather than parking it.
              plug: _tug.transform(
                  _window(_actStart(i) + 0.19, _actStart(i) + 0.29)),
            ),
        ];

        return Stack(
          fit: StackFit.expand,
          children: [
            // ── THE ROOM ────────────────────────────────────────────────────
            // A pool of light on the floor the podium stands in, falling off
            // to near-black at the corners. This is what the owner was missing
            // when he said the screen felt flat: one value everywhere is not a
            // dark room, it is an absence of one.
            // ⚠️ A DARK ROOM WITH A LIGHT IN IT, NOT A BLUE PAGE. The first cut
            // ran the gradient's own stops from `_pool` outward, and because
            // Flutter measures a radial radius against the SHORTEST side, on a
            // tall phone that flooded most of the frame with #011F65 — brighter
            // than anything else on screen and the opposite of the fix. The
            // ground stays `_deep`; the pool is a separate, tight, translucent
            // wash laid over it, so its reach and its strength are two knobs
            // instead of one.
            const ColoredBox(color: _deep, child: SizedBox.expand()),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(
                    0,
                    ((stands.first.floorY(centre) / h) * 2 - 1)
                        .clamp(-1.0, 1.0),
                  ),
                  radius: 0.62,
                  colors: [
                    _pool.withValues(alpha: 0.85),
                    _ground.withValues(alpha: 0.55),
                    _deep.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.42, 1.0],
                ),
              ),
            ),

            // The dial, handing the stage over.
            CustomPaint(
              painter: _DialPainter(
                progress: 1,
                scale: 1 - 0.18 * settle,
                opacity: fade,
              ),
            ),

            // The plinths. Each is cut in as its occupant plugs into it —
            // "plugs into its place" was the owner's phrase, and a step that
            // was already sitting there waiting would make it a landing.
            CustomPaint(
              painter: _PlinthPainter(
                stands: stands,
                centre: centre,
                seated: [for (final a in acts) a.plug],
              ),
            ),

            // ── THE THREE ───────────────────────────────────────────────────
            // ⚠️ REVERSED, SO THE CHAMPION PAINTS LAST. Each figure crosses the
            // middle of the stage on its way out, and in source order second
            // and third were drawn over the one being crowned.
            for (var i = three.length - 1; i >= 0; i--)
              _Riser(
                standing: three[i],
                stand: stands[i],
                arrive: acts[i].arrive,
                plug: acts[i].plug,
                centre: centre,
                unit: unit,
                height: h,
              ),

            // ── THE WREATHS ─────────────────────────────────────────────────
            // Each is laid on its own figure while that figure is alone at the
            // centre of the stage, then travels out with it. Once on, it stays
            // on: the ceremony ends with all three wearing theirs.
            for (var i = 0; i < three.length; i++)
              if (_clock.value >= _actStart(i) + 0.09)
                Builder(builder: (context) {
                  final r = _Riser.geometry(
                    stand: stands[i],
                    arrive: acts[i].arrive,
                    plug: acts[i].plug,
                    centre: centre,
                    unit: unit,
                    height: h,
                  );
                  final size = r.figure * 2.15;
                  return Positioned(
                    left: r.centreOfFigure.dx - size / 2,
                    top: r.centreOfFigure.dy - size / 2,
                    width: size,
                    height: size,
                    child: IgnorePointer(
                      child: LottiePlayer(
                        asset: _metal[i],
                        size: size,
                        controller: _wreaths[i],
                        fallbackIcon: Icons.emoji_events_rounded,
                        fallbackColor: _live,
                      ),
                    ),
                  );
                }),

            // The title, engraved once the podium is complete.
            //
            // ⚠️ ANCHORED TO THE CHAMPION'S HEAD, NOT TO THE TOP OF THE FRAME.
            // Pinned to the top it floated half a screen clear of the podium on
            // a tall phone — a caption with no subject under it.
            Positioned(
              left: 0,
              right: 0,
              bottom: h - stands.first.topY(centre) + unit * 0.10,
              child: Opacity(
                opacity: titled,
                child: Column(
                  children: [
                    Text(
                      'CROWNED',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: _lit.withValues(alpha: 0.78),
                        letterSpacing: 6,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: spaceMedium),
                    Container(
                      width: unit * 0.30 * titled,
                      height: 1,
                      color: _bright.withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The wreath each place wears. Same three files the leaderboard's own
  /// podium uses, so a tier cannot end up wearing two different metals in two
  /// places in the app.
  static const _metal = [
    'assets/lottie/laurels.json',
    'assets/lottie/muqaddim_laurel_silver.json',
    'assets/lottie/muqaddim_laurel_bronze.json',
  ];
}

/// Where one of the three finally stands, and how much room it occupies.
///
/// ⚠️ THE PODIUM'S GEOMETRY LIVES HERE AND ONLY HERE. The riser, the wreath and
/// the plinth are three things that have to agree to the pixel, and the way
/// that goes wrong in this codebase is each computing its own — built at both
/// ends, connected at neither, with the seam showing as a figure hovering an
/// inch above its own step.
class _Stand {
  /// 1, 2 or 3.
  final int place;

  /// The frame's unit. ⚠️ EVERY MEASURE ON THIS SCREEN COMES FROM IT, so the
  /// podium is one proportional drawing rather than a pile of pixel constants
  /// that only agree at the width they were drawn at.
  final double w;

  const _Stand({required this.place, required this.w});

  factory _Stand.of(int place, double w) => _Stand(place: place, w: w);

  /// The riser's column width.
  double get box => place == 1 ? w * 0.42 : w * 0.31;

  /// How far out this place stands. The champion holds the middle.
  double get dx => switch (place) { 1 => 0.0, 2 => -w * 0.32, _ => w * 0.32 };

  /// The avatar's diameter once seated. ⚠️ SIZED FROM THE PODIUM, not taken
  /// from a `MedallionSize` — those are list-row sizes, and at 68pt the three
  /// stood on steps twice their own width, which reads as saucers.
  double get figure => box * (place == 1 ? 0.62 : 0.55);

  double get nameGap => box * 0.09;
  double get nameLine => box * 0.15;

  /// The riser's column, top to bottom.
  ///
  /// ⚠️ THE NAME IS ALLOWED ITS 1.6x HEIGHT even though that leaves air at 1x.
  /// The first cut measured at 1x and the names printed straight across their
  /// own steps. Air under a name is a plaque margin; a name lying on a plinth
  /// is a defect.
  double get columnH => figure + nameGap + nameLine * 1.6;

  /// ⚠️ ONE FLOOR FOR ALL THREE. The first cut centred each stand on its own
  /// target, so the three steps hung at three unrelated heights and the whole
  /// thing read as three separate objects. A podium is one object: a shared
  /// floor, with the rank stated as how far each step rises off it.
  double floorY(Offset centre) => centre.dy + w * 0.36;

  /// How tall this step stands. This is where the ranking is stated — and the
  /// reason second and third are told apart at a glance without a label.
  double get depth =>
      switch (place) { 1 => w * 0.19, 2 => w * 0.115, _ => w * 0.078 };

  double faceY(Offset centre) => floorY(centre) - depth;

  /// Where the column's top edge sits once it has taken its place.
  double topY(Offset centre) => faceY(centre) - box * 0.05 - columnH;

  double faceX(Offset centre) => centre.dx + dx;

  /// The step is narrower than the figure standing on it.
  double get radius => figure * 0.52;
  double get lift => radius * 0.22;
}

/// The steps the three are plugged into.
///
/// Drawn in the dial's language — hairline engraving and a face lifted off the
/// ground rather than a gradient. The depth comes from an ellipse and a wall,
/// which is how a machined part reads as solid without being rendered.
class _PlinthPainter extends CustomPainter {
  final List<_Stand> stands;
  final Offset centre;

  /// Per stand, how far its occupant has plugged in. Overshoots 1.0 — see
  /// [_tug] — so every use of it as an alpha is clamped.
  final List<double> seated;

  const _PlinthPainter({
    required this.stands,
    required this.centre,
    required this.seated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // ⚠️ NO HORIZON ELLIPSE. An early cut drew one, and a wide oval on a frame
    // this tall shows both its arcs — one cutting through the avatars and one
    // stranded in the empty lower third. Two stray curves, not a ground. The
    // three steps on a shared floor already say floor, and the room's own
    // radial pool now carries the rest.

    for (var i = 0; i < stands.length; i++) {
      final s = stands[i];
      final t = seated[i].clamp(0.0, 1.0);
      if (t <= 0.01) continue;

      Paint hair(double a, [Color c = _engraved]) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = c.withValues(alpha: a * t);

      final cx = s.faceX(centre);
      final cy = s.faceY(centre);
      final rx = s.radius;
      final ry = s.lift;
      final depth = s.depth;
      final champion = s.place == 1;

      final top = Rect.fromCenter(
          center: Offset(cx, cy), width: rx * 2, height: ry * 2);
      final base = Rect.fromCenter(
          center: Offset(cx, cy + depth), width: rx * 2, height: ry * 2);

      // The wall, then the face over it. Both now lift off the room rather
      // than sitting two percent above a single flat black.
      canvas.drawRect(
        Rect.fromLTRB(cx - rx, cy, cx + rx, cy + depth),
        Paint()..color = _ground.withValues(alpha: 0.92 * t),
      );
      canvas.drawOval(base, Paint()..color = _ground.withValues(alpha: 0.92 * t));
      canvas.drawOval(
        top,
        Paint()
          ..color = (champion ? _sheen : _pool).withValues(alpha: 0.95 * t),
      );

      // The champion's step is the lit one. Everything else is engraving.
      canvas.drawOval(
          top, hair(champion ? 0.95 : 0.42, champion ? _bright : _sheen));
      canvas.drawArc(base, 0, math.pi, false, hair(0.34, _sheen));
      canvas.drawLine(
          Offset(cx - rx, cy), Offset(cx - rx, cy + depth), hair(0.34, _sheen));
      canvas.drawLine(
          Offset(cx + rx, cy), Offset(cx + rx, cy + depth), hair(0.34, _sheen));

      // The place, engraved into the wall. It is the only numeral on this
      // screen and it does the work a "1st / 2nd / 3rd" label would.
      final tp = TextPainter(
        text: TextSpan(
          text: '${s.place}',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: depth * 0.62,
            height: 1,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            color: (champion ? _bright : _lit)
                .withValues(alpha: (champion ? 1.0 : 0.5) * t),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas,
          Offset(cx - tp.width / 2, cy + depth / 2 - tp.height / 2 + ry * 0.3));
    }
  }

  @override
  bool shouldRepaint(_PlinthPainter old) =>
      !listEquals(old.seated, seated) || old.centre != centre;
}

/// Where a riser is at this instant, shared with the wreath that rides on it.
///
/// ⚠️ THE WREATH USED TO COMPUTE ITS OWN POSITION FROM THE STAND. That worked
/// only while the figure never moved after being crowned; now it is crowned at
/// centre stage and then travels, so a second copy of the maths would drift
/// apart from the head it is supposed to sit on.
typedef _RiserGeometry = ({Offset topLeft, double box, double figure, Offset centreOfFigure});

/// One of the three: up from below to centre stage, crowned there, then
/// plugged out into its own place.
class _Riser extends StatelessWidget {
  final LeaderboardStanding standing;

  /// Where this one ends up. Shared with the plinth — see [_Stand].
  final _Stand stand;

  /// 0..1 up from below the frame to centre stage.
  final double arrive;

  /// 0..1 out from centre stage into its own place. Overshoots — see [_tug].
  final double plug;

  final Offset centre;
  final double unit;
  final double height;

  const _Riser({
    required this.standing,
    required this.stand,
    required this.arrive,
    required this.plug,
    required this.centre,
    required this.unit,
    required this.height,
  });

  /// Centre stage: every place is the same size here, because during its own
  /// act each of the three is the subject.
  static double heroFigure(double unit) => unit * 0.34;

  static _RiserGeometry geometry({
    required _Stand stand,
    required double arrive,
    required double plug,
    required Offset centre,
    required double unit,
    required double height,
  }) {
    final hero = heroFigure(unit);
    final figure = _lerp(hero, stand.figure, plug);
    final box = _lerp(unit * 0.62, stand.box, plug);

    // Below the frame, then centre stage, then the stand.
    final onstage = Offset(
      centre.dx - box / 2,
      centre.dy - (figure + stand.nameGap + stand.nameLine * 1.6) / 2,
    );
    final placed = Offset(centre.dx - box / 2 + stand.dx, stand.topY(centre));

    final at = Offset.lerp(onstage, placed, plug)! +
        Offset(0, height * 0.62 * (1 - arrive));

    return (
      topLeft: at,
      box: box,
      figure: figure,
      centreOfFigure: Offset(at.dx + box / 2, at.dy + figure / 2),
    );
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  Widget build(BuildContext context) {
    final place = stand.place;
    final g = geometry(
      stand: stand,
      arrive: arrive,
      plug: plug,
      centre: centre,
      unit: unit,
      height: height,
    );

    // The name arrives with the plinth, not with the figure: at centre stage
    // the subject is the face and the wreath being laid on it, and a caption
    // mid-ceremony is noise.
    final named = plug.clamp(0.0, 1.0);

    return Positioned(
      left: g.topLeft.dx,
      top: g.topLeft.dy,
      width: g.box,
      child: Opacity(
        opacity: arrive.clamp(0.0, 1.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ⚠️ FITTED, NOT SCALED BY A TOKEN RATIO. `Avatar.entity` does not
            // lay out at `MedallionSize.box` — it takes the width it is given —
            // so scaling by a ratio left the tile taller than the box reserved
            // for it and the name printed across it. Fitting into a square of
            // the size the podium actually wants cannot disagree.
            SizedBox.square(
              dimension: g.figure,
              child: FittedBox(
                fit: BoxFit.contain,
                child: Avatar.entity(
                  url: standing.avatarUrl,
                  name: standing.displayName,
                  size:
                      place == 1 ? MedallionSize.large : MedallionSize.medium,
                ),
              ),
            ),
            SizedBox(height: stand.nameGap),
            Opacity(
              // ⚠️ CLAMPED, BECAUSE `plug` IS AN OVERSHOOT. `_tug` runs past
              // 1.0 on purpose — that overshoot IS the tug, and the position
              // above wants every bit of it. `Opacity` asserts 0..1, so the
              // same number that makes the movement work crashes the label
              // riding on it.
              opacity: named,
              child: Text(
                standing.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.labelSmall.copyWith(
                  color: place == 1 ? _lit : _lit.withValues(alpha: 0.72),
                  fontWeight: place == 1 ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RevealSummary extends StatelessWidget {
  final LeaderboardStanding champion;
  final String board;

  const _RevealSummary({
    required this.champion,
    required this.board,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              champion.displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.headlineMedium
                  .copyWith(color: context.textPrimary),
            ),
            const SizedBox(height: spaceMicro),
            Text(
              'Crowned this period. Here is why.',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),
            // The same widget the podium's "Why they lead" opens. Built once,
            // so the ceremony and the sheet can never tell different stories
            // about the same circle.
            LeaderboardSummaryBody(
              standing: champion,
              board: board,
            ),
            const SizedBox(height: spaceLarge),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Back to the board'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
