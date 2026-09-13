import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/islamic_calendar.dart';
import '../../core/supabase_service.dart';
import '../../providers/settings_provider.dart';
import 'season_scene.dart';

/// Shown once when a season begins — Ramadan Mubarak, Eid Mubarak.
///
/// ── ⚠️ ONCE PER SEASON, NOT ONCE PER DAY ──────────────────────────────────
///
/// The old Eid greeting on the Islamic date screen claimed a day at a time,
/// and its own comment explains why Ramadan was excluded: "a full-screen
/// overlay every day for thirty days would be an obstacle, not a greeting."
/// That was the right instinct and the wrong fix — the answer is to show it
/// ONCE, on the day the month turns, not to leave the biggest month of the
/// year without a moment.
///
/// The claim is keyed by season AND HIJRI YEAR — `ramadan:1448` — not by the
/// date it began. That distinction matters: if the Nazim withdraws a
/// declaration and re-declares it a day later, a date-keyed claim would count
/// as a new season and greet everybody a second time in the same week. The
/// year is the thing that actually identifies "this Ramadan".
///
/// ⚠️ AND IT IS KEYED PER ACCOUNT. Every device in this organisation is
/// shared — that is the whole reason `adhan.<uid>.<prayer>` exists — so a
/// device-wide key would mean the first person to open the app on a handset
/// spends the greeting for everybody else on it.
class SeasonGreetingGate {
  static const _prefix = 'season_greeting';

  /// Test seam, matching [OfficeOrientationGate]'s: production reads the app's
  /// own `SharedPreferences`, a test hands in a map.
  static Map<String, String>? debugStore;

  static String _key(String uid) => '$_prefix.$uid';

  static String? _read(String uid) => debugStore != null
      ? debugStore![_key(uid)]
      : appPrefs?.getString(_key(uid));

  static void _write(String uid, String v) {
    if (debugStore != null) {
      debugStore![_key(uid)] = v;
      return;
    }
    // Fire and forget: a failed write costs one repeated greeting, never
    // correctness.
    unawaited(appPrefs?.setString(_key(uid), v) ?? Future<bool>.value(false));
  }

  /// The signature of "this season, this year".
  static String signatureOf(IslamicSeason season, int hijriYear) =>
      '${season.name}:$hijriYear';

  /// True at most once for a given season in a given year. Claims it in the
  /// same breath, so two callers in one frame cannot both win.
  static bool claim(IslamicSeason season, int hijriYear, {String? uid}) {
    final who = uid ?? currentUserIdOrNull;
    if (who == null) return false;
    if (season == IslamicSeason.none) return false;

    final sig = signatureOf(season, hijriYear);
    if (_read(who) == sig) return false;
    _write(who, sig);
    return true;
  }
}

/// `currentUserId` reaches through `Supabase.instance.client`, which raises
/// when the client is not up. Nothing on this path should crash a launch.
String? get currentUserIdOrNull {
  try {
    return currentUserId;
  } catch (_) {
    return null;
  }
}

/// The greeting.
///
/// ── ⚠️ THE MOTION IS THE FEATURE, AND THAT IS THE OWNER'S BRIEF ───────────
///
/// "Every single thing should be really animated to the point it feels like
/// everything is in a movie" — fluid, smooth, decorative, elegant, graceful,
/// and clean in a way that feels good to look at, with a wow to it. He also
/// said "minimal", and defined it himself so it could not be misread: minimal
/// means UNCLUTTERED, not held back.
///
/// So: three lanterns rather than a fringe of seven, one crescent, one line of
/// Arabic and one of English — and every one of them arrives in sequence and
/// then keeps moving. The scene behind this is [SeasonScene]; this file is
/// only the type and the way out.
///
/// This is the one screen in Muqaddim that spends motion freely. Everywhere
/// else the app is deliberately still, and the contrast is the point: it
/// happens once a year, and the restraint the other 364 days is what buys it.
class SeasonGreetingScreen extends ConsumerWidget {
  final IslamicSeason season;

  const SeasonGreetingScreen({required this.season, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final still = context.reducedMotion;

    // ⚠️ ONE PLACE THE THEME DOES NOT REACH. This screen is its own world and
    // is always dark, in every palette and whatever the reader's theme says —
    // it is a night sky, and a "light mode" night sky is not a thing. The
    // scrim below is what keeps the status bar icons legible over it.
    return Scaffold(
      backgroundColor: colorRamadanNightBg,
      body: SeasonScene(
        season: season,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Column(
              children: [
                const Spacer(flex: 4),
                _Titles(season: season, still: still),
                const Spacer(flex: 4),
                _Dismiss(season: season, still: still),
                // ⚠️ CLEARS THE SKYLINE. The city is drawn from the bottom
                // edge up; this is the air between its rooftops and the only
                // control on the screen. Without it the button sits among the
                // minarets and both stop reading.
                const SizedBox(height: 64),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Titles extends StatelessWidget {
  final IslamicSeason season;
  final bool still;

  const _Titles({required this.season, required this.still});

  /// The Arabic is not a translation of the English — it is the greeting, and
  /// the English line under it is the gloss. Set right-to-left, larger, first.
  String get _arabic => switch (season) {
        IslamicSeason.ramadan => 'رَمَضان مُبارَك',
        _ => 'عيد مُبارَك',
      };

  String get _latin => season.greeting;

  String get _line => switch (season) {
        IslamicSeason.ramadan =>
          'May this month find you well, and leave you better.',
        IslamicSeason.eidUlFitr => 'The fasts are complete. Eat, and be glad.',
        IslamicSeason.eidUlAdha => 'Taqabbal Allahu minna wa minkum.',
        IslamicSeason.none => '',
      };

  @override
  Widget build(BuildContext context) {
    // Reduced motion keeps the sequence and drops the travel: things still
    // arrive in order, they simply fade rather than rise. Order carries
    // meaning — the greeting before its gloss — and that survives.
    final rise = still ? 0.0 : 18.0;

    return Column(
      children: [
        Text(
          _arabic,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: AppTextStyles.displayLarge.copyWith(
            color: colorRamadanGoldSoft,
            fontSize: 40,
            height: 1.4,
            shadows: const [
              Shadow(color: Color(0x66D9A441), blurRadius: 26),
            ],
          ),
        )
            .animate()
            .fadeIn(delay: 1100.ms, duration: 900.ms)
            .moveY(begin: rise, end: 0, curve: Curves.easeOutCubic),

        const SizedBox(height: spaceMedium),

        Text(
          _latin,
          textAlign: TextAlign.center,
          style: AppTextStyles.headlineLarge.copyWith(
            color: colorWhite,
            letterSpacing: 0.4,
          ),
        )
            .animate()
            .fadeIn(delay: 1400.ms, duration: 800.ms)
            .moveY(begin: rise, end: 0, curve: Curves.easeOutCubic),

        const SizedBox(height: spaceStandard),

        // A hairline that draws itself outward from the centre — the one piece
        // of pure ornament here, and it earns its place by separating the
        // greeting from its gloss without a line of copy.
        _GoldRule(still: still),

        const SizedBox(height: spaceStandard),

        Text(
          _line,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyLarge.copyWith(
            color: colorRamadanGoldSoft.withValues(alpha: 0.85),
            height: 1.5,
          ),
        )
            .animate()
            .fadeIn(delay: 1850.ms, duration: 900.ms)
            .moveY(begin: rise * 0.6, end: 0, curve: Curves.easeOutCubic),
      ],
    );
  }
}

class _GoldRule extends StatelessWidget {
  final bool still;
  const _GoldRule({required this.still});

  @override
  Widget build(BuildContext context) {
    final rule = Container(
      height: 1,
      width: 120,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [
          Color(0x00D9A441),
          colorRamadanGold,
          Color(0x00D9A441),
        ]),
      ),
    );

    if (still) return rule.animate().fadeIn(delay: 1650.ms, duration: 600.ms);

    return rule
        .animate()
        .fadeIn(delay: 1650.ms, duration: 500.ms)
        .scaleX(begin: 0, end: 1, duration: 900.ms, curve: Curves.easeOutCubic);
  }
}

class _Dismiss extends StatelessWidget {
  final IslamicSeason season;
  final bool still;

  const _Dismiss({required this.season, required this.still});

  @override
  Widget build(BuildContext context) {
    // Plain words, not "Get Started". The reference's button belongs to an
    // onboarding flow; this is a greeting, and the only thing after it is the
    // app the person was already using.
    final label = season == IslamicSeason.ramadan ? 'Begin' : 'Ameen';

    final button = TextButton(
      onPressed: () {
        AppFeedback.tap();
        Navigator.of(context).maybePop();
      },
      style: TextButton.styleFrom(
        foregroundColor: colorRamadanGoldSoft,
        padding:
            const EdgeInsets.symmetric(horizontal: spaceXL, vertical: 14),
        side: BorderSide(color: colorRamadanGold.withValues(alpha: 0.55)),
        shape: const StadiumBorder(),
        textStyle: AppTextStyles.labelLarge,
      ),
      child: Text(label),
    );

    // Last in, well after the reader has had the greeting — a way out offered
    // too early is an invitation to skip.
    final entered = button.animate().fadeIn(delay: 2400.ms, duration: 700.ms);
    if (still) return entered;

    // And then it breathes, so the eye finds it without being shouted at.
    return entered
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scaleXY(
          begin: 1,
          end: 1.035,
          delay: 3200.ms,
          duration: 2400.ms,
          curve: Curves.easeInOut,
        );
  }
}
