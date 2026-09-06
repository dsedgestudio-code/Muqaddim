import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../app/theme.dart';

/// Gold, silver or bronze — the badge a member keeps after placing in a
/// crowning.
///
/// ── ⚠️ STATIC, NOT PLAYING ────────────────────────────────────────────────
/// Owner instruction: the badge is "the badge lottie in static form". A badge
/// is a thing somebody HAS, not an event — and a profile showing three of them
/// all looping at once is a fairground. The animation belongs to the crowning,
/// which is a moment; this is the record of it.
///
/// It draws the same Lottie the celebration uses, held on its final frame,
/// rather than a separately exported still — one asset per medal means the
/// badge and the crowning cannot drift apart.
///
/// ── THE THREE ASSETS ──────────────────────────────────────────────────────
/// `achievement_badge.json` is the gold original. The silver and bronze were
/// derived from it by taking the hue and saturation straight off
/// `muqaddim_laurel_silver.json` and `muqaddim_laurel_bronze.json` — the same
/// metals the podium laurels use — and applying them to the nine warm colours
/// that make up the medal, each keeping its own lightness so the shading
/// survives. The twelve confetti colours are untouched: recolouring those
/// would turn a burst of confetti into a monochrome smear.
enum Medal {
  gold(1, 'Gold', 'assets/lottie/achievement_badge.json'),
  silver(2, 'Silver', 'assets/lottie/achievement_badge_silver.json'),
  bronze(3, 'Bronze', 'assets/lottie/achievement_badge_bronze.json');

  /// The `rank_position` this medal is stored as.
  final int position;
  final String label;
  final String asset;

  const Medal(this.position, this.label, this.asset);

  /// ⚠️ NULL RATHER THAN A DEFAULT for anything outside 1–3. `rank_position`
  /// is CHECKed to that range in the database, so a fourth value means the
  /// schema changed — and quietly showing a bronze for it would hide that.
  static Medal? fromPosition(int? p) => switch (p) {
        1 => Medal.gold,
        2 => Medal.silver,
        3 => Medal.bronze,
        _ => null,
      };
}

/// One medal, optionally with how many times it was won.
///
/// ⚠️ IT HOLDS THE LAST FRAME, NOT THE FIRST, AND THE DIFFERENCE IS THE WHOLE
/// BADGE. `Lottie.asset(animate: false)` renders progress 0 — and
/// `achievement_badge.json` is a celebration: at frame 0 the medal has not
/// been drawn yet, so the widget occupied its space and painted NOTHING. The
/// profile preview caught it: three labels, a count bubble, and blank squares
/// where the art should be.
///
/// So it drives a controller pinned at 1.0. Stateful only for that — there is
/// no animation, just a fixed position in one.
class MedalBadge extends StatefulWidget {
  final Medal medal;

  /// How many times. A count of 1 shows no number: "×1" beside a single badge
  /// is noise, and the badge already says it was won.
  final int count;

  final double size;

  /// Shows the medal's name under it. Off inside a dense row.
  final bool showLabel;

  const MedalBadge({
    required this.medal,
    this.count = 1,
    this.size = 44,
    this.showLabel = false,
    super.key,
  });

  @override
  State<MedalBadge> createState() => _MedalBadgeState();
}

class _MedalBadgeState extends State<MedalBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _held = AnimationController(vsync: this)
    // The end of the animation, where the medal is fully drawn. Never
    // forwarded — this is a position, not a playback.
    ..value = 1.0;

  @override
  void dispose() {
    _held.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final medal = widget.medal;
    final count = widget.count;
    final size = widget.size;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // `LottiePlayer` is not used here: it exists to PLAY a
              // celebration once and call back when it ends. A badge is one
              // frame of one — the LAST frame. See the class doc.
              SizedBox(
                width: size,
                height: size,
                child: Lottie.asset(
                  medal.asset,
                  width: size,
                  height: size,
                  fit: BoxFit.contain,
                  controller: _held,
                  // A missing or malformed asset must still read as the
                  // right medal rather than as a hole in the layout.
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.workspace_premium_rounded,
                    size: size * 0.8,
                    color: _fallback,
                  ),
                ),
              ),
              if (count > 1)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: context.cardSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: context.hairline),
                    ),
                    child: Text(
                      '$count',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: context.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (widget.showLabel) ...[
          const SizedBox(height: spaceMicro),
          Text(
            count > 1 ? '${medal.label} ×$count' : medal.label,
            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
          ),
        ],
      ],
    );
  }

  /// Only reached if the Lottie fails to load. Approximates each metal so a
  /// missing asset still reads as the right medal rather than as an error.
  Color get _fallback => switch (widget.medal) {
        Medal.gold => const Color(0xFFCAA24E),
        Medal.silver => const Color(0xFFB9C0CA),
        Medal.bronze => const Color(0xFF975E36),
      };
}

/// Every medal a member holds, one badge per tier with its count.
///
/// ⚠️ ONE ROW PER TIER, NOT ONE PER WIN. Owner instruction: "instead of just
/// spamming badges, it will be given as badge one, two, three combined — so
/// the badge will be there and then three." Three golds is one gold badge
/// marked ×3; a gold and two silvers is two badges, not three.
class MedalRow extends StatelessWidget {
  /// As returned by `member_medal_counts` — already gold-first and already
  /// free of zero rows.
  final List<({int medal, int count})> counts;
  final double size;
  final bool showLabels;

  const MedalRow({
    required this.counts,
    this.size = 44,
    this.showLabels = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final medals = [
      for (final c in counts)
        if (Medal.fromPosition(c.medal) case final m?) (medal: m, count: c.count),
    ];
    if (medals.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: spaceMedium,
      runSpacing: spaceSmall,
      children: [
        for (final m in medals)
          MedalBadge(
            medal: m.medal,
            count: m.count,
            size: size,
            showLabel: showLabels,
          ),
      ],
    );
  }
}
