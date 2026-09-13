import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';

/// One line in a "Recent activity" feed: who, what, when.
///
/// The avatar is initials on a tinted disc rather than a photo — this
/// organisation has no photo of anyone, and a grey silhouette placeholder in
/// every row is worse than no photo at all. Initials at least carry identity.
class ActivityRow extends StatelessWidget {
  /// The person the row is about. Drives the initials and the disc's hue.
  final String actor;

  /// What happened, in one line.
  final String description;

  /// Right-aligned, quiet: `2:00 PM`, `Yesterday`, `3 Sep`.
  final String? timestamp;

  /// Overrides the disc colour. Defaults to a hue derived from [actor], so the
  /// same person is the same colour everywhere in the app.
  final Color? color;

  final VoidCallback? onTap;

  const ActivityRow({
    required this.actor,
    required this.description,
    this.timestamp,
    this.color,
    this.onTap,
    super.key,
  });

  /// A stable tint per person, picked from the palette rather than generated.
  ///
  /// Hashing a name into full HSL space produces muddy greens and browns that
  /// belong to no palette in this app. Choosing from approved stops keeps a
  /// feed of twenty rows looking deliberate.
  ///
  /// ⚠️ These are the LIGHT palette's own steps, in order. The list used to
  /// carry violet, orange and green; after those names were repointed onto the
  /// ramp two of them collided on the same cyan and one was still an
  /// off-palette green, so a feed could show two people in an identical tint
  /// and a third in a colour from nowhere. Named directly here so the set
  /// cannot drift again behind an alias.
  ///
  /// Varying the tint per PERSON is the one place per-item colour earns its
  /// place: it is identity, not decoration, and it is what lets someone find
  /// their own row in a feed without reading it. The cockpit does not get this
  /// licence, because a tile's position is not an identity.
  /// ⚠️ AND IT DOES NOT FOLLOW THE SEASON, WHICH IS THE POINT OF THE RULE.
  ///
  /// The 2026-09-13 sweep put every surface and every ink on the theme so
  /// Ramadan could dress the whole app. This list is neither. A person's tint
  /// is their handle in a feed — if it changes when the month changes, the one
  /// thing it exists to do stops working, and a returning member finds a
  /// stranger where they used to find themselves. Identity colour is fixed
  /// colour.
  static const _palette = <Color>[
    colorNavy,         // #03045E
    colorPrimary,      // #0077B6
    colorDarkCardElev, // #0E4EB2
    colorAccent,       // #00B4D8
  ];

  static Color colorFor(String name) =>
      _palette[name.hashCode.abs() % _palette.length];

  /// First letters of the first two words: "Muhammad Adil" → "MA".
  static String initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return '?';
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final disc = color ?? colorFor(actor);

    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              AppFeedback.tap();
              onTap!();
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: disc.withValues(alpha: context.isDark ? 0.26 : 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: disc.withValues(alpha: 0.32)),
              ),
              child: Text(
                initialsOf(actor),
                style: AppTextStyles.labelSmall.copyWith(
                  color: context.isDark ? context.onHeader : disc,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyLarge.copyWith(
                      color: context.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    actor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: context.textSecondary),
                  ),
                ],
              ),
            ),
            if (timestamp != null) ...[
              const SizedBox(width: spaceSmall),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  timestamp!,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
