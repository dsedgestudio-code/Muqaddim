import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/leaderboard_period.dart';
import '../../models/leaderboard_standing.dart';
import '../../providers/settings_provider.dart' show appPrefs;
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

/// The crowning: a countdown, then the champion's wreath, then the reason.
///
/// ── THE SEQUENCE THE OWNER ASKED FOR ──────────────────────────────────────
/// "it will be like the timer -> then the lottie", and then the summary that
/// says why that circle was crowned. Three phases, in that order, on one
/// opaque route:
///   1. TEN TO ONE. Large numerals, one every 320ms. Tappable to skip — a
///      ceremony nobody can escape is an obstacle, and the people most likely
///      to want out are the ones who have seen it before.
///   2. THE WREATH. The gold laurel Lottie, played once rather than held at
///      its last frame — this is the one moment in the app it is an animation
///      and not an ornament, which is why the podium keeps the still.
///   3. THE REASON. The same breakdown the podium's "Why they lead" opens,
///      built from the same widget, so the ceremony cannot drift from the
///      sheet.
///
/// ⚠️ THE CIRCLE AND POCKET BOARDS ONLY. The member board is live rather than
/// sealed — nobody is "crowned" on it, there is no reveal to hold, and
/// `leaderboard_standing_detail` raises on it. The caller guards; this widget
/// does not defend itself, because a member-board champion reaching here would
/// be a routing bug worth crashing on rather than hiding.
Future<void> showLeaderboardReveal(
  BuildContext context, {
  required LeaderboardStanding champion,
  required String board,
}) {
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: colorScrim,
    // Long enough that the scrim is established before the countdown starts —
    // a numeral appearing over a half-faded page reads as a glitch.
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, __, ___) =>
        LeaderboardRevealOverlay(champion: champion, board: board),
    transitionsBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  ));
}

/// Public so a preview golden can render each phase — see
/// `LeaderboardSummarySheet`'s doc comment for why that matters.
class LeaderboardRevealOverlay extends StatefulWidget {
  final LeaderboardStanding champion;
  final String board;

  /// Starts the overlay at a given phase. Production always starts at
  /// [RevealPhase.countdown]; a golden needs to photograph the other two
  /// without waiting out a timer it cannot pump past reliably.
  final RevealPhase initialPhase;

  const LeaderboardRevealOverlay({
    required this.champion,
    required this.board,
    this.initialPhase = RevealPhase.countdown,
    super.key,
  });

  @override
  State<LeaderboardRevealOverlay> createState() =>
      _LeaderboardRevealOverlayState();
}

enum RevealPhase { countdown, wreath, summary }

class _LeaderboardRevealOverlayState extends State<LeaderboardRevealOverlay> {
  static const _tick = Duration(milliseconds: 320);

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
    _timer = Timer.periodic(_tick, (t) {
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
    // ⚠️ GUARDED ON `mounted` AND ON THE PHASE. `LottiePlayer` calls
    // `onComplete` from its `errorBuilder` too, via a post-frame callback, so
    // a missing asset lands here on a frame where this widget may already be
    // gone — and a viewer who tapped through must not be dragged back.
    if (!mounted || _phase != RevealPhase.wreath) return;
    setState(() => _phase = RevealPhase.summary);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: GestureDetector(
          onTap: _skipToWreath,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(spaceScreen),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: switch (_phase) {
                  RevealPhase.countdown => _Countdown(count: _count),
                  RevealPhase.wreath => _Crowning(
                      key: const ValueKey('wreath'),
                      champion: widget.champion,
                      onDone: _wreathDone,
                    ),
                  RevealPhase.summary => _RevealSummary(
                      key: const ValueKey('summary'),
                      champion: widget.champion,
                      board: widget.board,
                    ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ── ⚠️ REDESIGNED 2026-09-06, AND THE DIAGNOSIS CAME FIRST ────────────────
///
/// Owner: the design of this screen is poor. TASTE §34/§35 require naming
/// which dimension failed before correcting, and require the correction to
/// match the failure — "a minor mutation after a fundamental rejection is
/// itself a rejection-triggering behaviour".
///
/// What failed: **too generic, and disconnected from the established reference
/// set** — §14/§17 name that as the strongest predictor of rejection. This
/// screen was a numeral centred on flat navy with 70% of the frame empty. That
/// is not restraint; restraint is a decision about what to remove, and there
/// was never anything here to remove. Two screens away the same app owns a
/// whole ceremonial vocabulary — laurels in three metals, stepped plinths, a
/// gold rule, the display serif for ceremonial numerals — and the countdown
/// used none of it.
///
/// What did NOT fail: the direction. Dark, navy, gold, ceremonial is the app's
/// own world and it is right. So the language is kept and the composition is
/// rebuilt, rather than a new look being invented over the top.
///
/// The corrections:
///
///   * **The kicker is gone.** "THE STANDINGS ARE IN" sat above the numeral,
///     and an eyebrow over a heading is banned outright in this app's quality
///     bar — the heading carries its own weight. The line survives as a
///     caption BELOW, in sentence case, where it explains rather than
///     announces.
///   * **The structure now encodes the content.** TASTE/Layout: "structure
///     should encode something true about the content rather than decorate
///     it." A countdown is time running out, so a gold measure under the
///     numeral empties as it counts. It is not ornament — it carries the same
///     fact continuously that the numeral gives in steps.
///   * **Gold hits once.** TASTE/Color: one accent, used sparingly, "it should
///     hit hard when it appears." The measure is the only gold on the screen.
///   * **Tight group, generous separation.** The numeral, the measure and the
///     caption are one object; "tap to skip" is pushed far below it.
class _Countdown extends StatelessWidget {
  final int count;

  /// What the countdown starts from — the measure is drawn against it.
  static const _from = 10;

  const _Countdown({required this.count});

  @override
  Widget build(BuildContext context) {
    return Column(
      key: ValueKey('count-$count'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          // The display serif, at the one size in the app where a numeral is
          // the whole screen. `numberLarge` is a dashboard figure and reads as
          // a statistic; this is a countdown.
          style: AppTextStyles.podiumName.copyWith(
            color: colorWhite,
            fontSize: 128,
            height: 1,
          ),
        ),
        const SizedBox(height: spaceStandard),
        _Measure(remaining: count / _from),
        const SizedBox(height: spaceStandard),
        Text(
          'The standings are in',
          style: AppTextStyles.bodyMedium
              .copyWith(color: colorAccentLight, letterSpacing: 0.2),
        ),
        // ⚠️ THE ONE LARGE GAP ON THE SCREEN, and it is doing work. Everything
        // above is the subject; this is an escape hatch, and putting it a
        // whole rhythm away is what stops it reading as part of the ceremony.
        const SizedBox(height: spaceXL * 2),
        Text(
          'Tap to skip',
          style: AppTextStyles.labelSmall
              .copyWith(color: colorWhite.withValues(alpha: 0.4)),
        ),
      ],
    );
  }
}

/// The countdown, drawn — a gold rule that empties as the number falls.
///
/// ⚠️ NOT A PROGRESS BAR AND NOT A RING. Both are on this project's own
/// refuse-list shapes (`sparklines, progress rings and soft-shadowed rounded
/// rectangles standing in for content`). This is a rule, the same 1px gold
/// motif the leaderboard header card already uses down its leading edge — the
/// established vocabulary, turned on its side and given a length that means
/// something.
class _Measure extends StatelessWidget {
  /// 0.0–1.0. How much of the countdown is left.
  final double remaining;

  const _Measure({required this.remaining});

  static const _width = 148.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      height: 2,
      child: Stack(
        children: [
          // The full span, barely there — so the gold is read as what is LEFT
          // rather than as a bar that happens to be short.
          Container(color: colorWhite.withValues(alpha: 0.14)),
          AnimatedContainer(
            duration: motionBase,
            curve: curveEmphasized,
            width: (_width * remaining).clamp(0.0, _width),
            color: const Color(0xFFE0B54F),
          ),
        ],
      ),
    );
  }
}

class _Crowning extends StatelessWidget {
  final LeaderboardStanding champion;
  final VoidCallback onDone;

  const _Crowning({
    required this.champion,
    required this.onDone,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = champion.displayName.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();

    // ── ⚠️ THE VOID WAS THE LAUREL'S OWN BOUNDING BOX ─────────────────────
    //
    // The crest read as four objects floating apart: a monogram, then a
    // hand's width of empty navy, then a name, then a label. It looked like a
    // spacing bug and it was not — `laurels.json` draws its artwork at roughly
    // 62% of the square it is given (the same fact `_Laurel` on the podium
    // encodes as `_drawnFraction`), so a 260px box put ~50px of empty frame
    // under the wreath before a single `SizedBox` was reached.
    //
    // Shrinking the box is therefore the fix, not shrinking the gaps: at 208px
    // the drawn wreath is ~129px around a 76px monogram, which is a wreath
    // that HUGS rather than one that hovers. The name then sits close enough
    // to belong to it, and the four objects become one crest.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ⚠️ THE LAUREL DRAWS AT 208 BUT ONLY OCCUPIES 150 OF LAYOUT HEIGHT.
        //
        // Shrinking the box alone was not enough: the wreath needs its full
        // frame to draw into, and until the animation completes that frame is
        // mostly empty navy — so the name still sat a wreath's radius below a
        // monogram, in every frame of the crowning that anybody actually
        // watches.
        //
        // `OverflowBox` is the same move `_Laurel` makes on the podium, where
        // the wreath is allowed to exceed the column it is centred in. The art
        // keeps its size; the LAYOUT stops reserving the empty half of it, and
        // the name comes up to meet the crest.
        SizedBox(
          width: 208,
          height: 150,
          child: OverflowBox(
            minHeight: 208,
            maxHeight: 208,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // ⚠️ NO `controller` — AND THAT IS WHAT MAKES THIS THE ANIMATION.
                // `LottiePlayer` only drives and reports completion for a
                // controller it made itself; a supplied one means "the caller
                // positions this", which is how the podium holds the same asset
                // at its last frame. Passing none here is the entire difference
                // between the ornament and the ceremony.
                LottiePlayer(
                  asset: 'assets/lottie/laurels.json',
                  size: 208,
                  fallbackIcon: Icons.workspace_premium_rounded,
                  fallbackColor: const Color(0xFFE0B54F),
                  onComplete: onDone,
                ),
                Container(
                  width: 76,
                  height: 76,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colorNavy,
                    borderRadius: BorderRadius.circular(26),
                    border:
                        Border.all(color: const Color(0xFFE0B54F), width: 2.5),
                  ),
                  child: Text(
                    letter,
                    style: AppTextStyles.numberInline.copyWith(
                      color: colorWhite,
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: spaceSmall),
        Text(
          champion.displayName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          // Larger than it was: this is the one name in the app that gets a
          // whole screen, and the display serif is what the podium already
          // crowns a winner in. Personality from type, not from effects
          // (TASTE/Typography).
          style: AppTextStyles.podiumName
              .copyWith(color: colorWhite, fontSize: 34, height: 1.1),
        ),
        const SizedBox(height: spaceMicro),
        // ⚠️ SENTENCE CASE, NOT AN OVERLINE. Tracked uppercase under a heading
        // is the same eyebrow this file just deleted from the countdown,
        // wearing the other end of the sandwich. It is a caption; it reads
        // like one.
        Text(
          'Champion of this period',
          style: AppTextStyles.bodyMedium.copyWith(color: colorAccentLight),
        ),
      ],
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
