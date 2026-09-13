import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app/theme.dart';
import '../models/achievement.dart';

/// Minor achievement notification. Slides in from the TOP, holds 3s, slides
/// out. No dismiss button — it leaves on its own.
///
/// CLAUDE.md rule 8: one animation at a time. This widget never decides when
/// to appear; `AchievementQueueNotifier` owns the sequence and this calls
/// [onDismissed] so the queue can advance. Major achievements
/// (`is_major = true`) use the full-screen overlay instead.
class AchievementBanner extends StatefulWidget {
  final Achievement achievement;

  /// Fired after the exit animation, so the queue advances to the next one.
  final VoidCallback? onDismissed;

  const AchievementBanner({
    required this.achievement,
    this.onDismissed,
    super.key,
  });

  @override
  State<AchievementBanner> createState() => _AchievementBannerState();
}

class _AchievementBannerState extends State<AchievementBanner> {
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    // 3s visible, then animate out and hand control back to the queue.
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _leaving = true);
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) widget.onDismissed?.call();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // ⚠️ THE MATERIAL IS NOT DECORATION — WITHOUT IT THIS BANNER SHIPPED
    //    UNDERLINED IN YELLOW.
    //
    // `RoleShell` renders this as a sibling of the Scaffold inside a `Stack`,
    // so it is OUTSIDE the only Material in the tree. A `Text` with no Material
    // ancestor inherits Flutter's unstyled-text fallback: `TextDecoration
    // .underline`, double, in yellow. The styles below set a colour and inherit
    // everything else, so the colour was right and the underline came with it —
    // "Achievement Unlocked! / Three in a Row", double-underlined in yellow,
    // for every member who earned a badge.
    //
    // Nothing failed, because a missing Material is a rendering DEFAULT rather
    // than an error: no exception, no overflow stripe, no red test. It was
    // found by rendering the member's real leaderboard and looking at it.
    // `OfflineBanner` and `NudgeBanner` already did this; this one and
    // `AchievementOverlay` did not. `test/widgets/overlay_material_test.dart`
    // now holds all four to it.
    return Material(
      type: MaterialType.transparency,
      child: _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final banner = Container(
      margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
      padding: const EdgeInsets.symmetric(
        horizontal: spaceStandard,
        vertical: spaceSmall,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [context.deep, context.accent]),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: context.deep.withValues(alpha: 0.3),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events, color: context.accentSoft, size: 24),
          const SizedBox(width: spaceSmall),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Achievement Unlocked!',
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.accentSoft),
                ),
                Text(
                  widget.achievement.name,
                  style: AppTextStyles.labelLarge.copyWith(color: context.onHeader),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // Announced to screen readers, which cannot see a banner that comes and
    // goes on its own.
    final announced = Semantics(
      liveRegion: true,
      label: 'Achievement unlocked: ${widget.achievement.name}',
      child: banner,
    );

    return _leaving
        ? announced
            .animate()
            .slideY(begin: 0, end: -1, duration: 300.ms, curve: Curves.easeIn)
            .fadeOut(duration: 300.ms)
        : announced
            .animate()
            .slideY(begin: -1, end: 0, duration: 350.ms, curve: Curves.easeOut);
  }
}
