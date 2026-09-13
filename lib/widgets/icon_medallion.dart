import 'package:flutter/material.dart';

import '../app/theme.dart';

/// The app's one way of framing an icon.
///
/// ── Why this exists ───────────────────────────────────────────────────────
///
/// The cockpit tiles had a genuinely good idea in them: a solid rounded chip
/// with the icon knocked out in white and a soft glow of the chip's own colour
/// underneath. It reads as a physical, lit object and it is the single most
/// distinctive detail on the dashboards.
///
/// Its problem was that it existed *only* there. Every other icon in the app
/// was a bare glyph — a grey `Icon` in a list row, a plain circle avatar on a
/// roster, an unframed glyph on a More screen. So the cockpit did not read as
/// the app's style, it read as one screen doing something the rest did not,
/// which is exactly what makes an app feel assembled rather than designed.
///
/// This is that treatment, extracted, at three weights. The cockpit keeps the
/// loudest one; list rows and utility tiles get the quiet ones. Same geometry,
/// same corner radius, same optical relationship between chip and glyph — so
/// the family is legible even though the volume differs.
///
/// The rule of thumb: [MedallionTone.solid] for something you are meant to tap
/// and go somewhere, [MedallionTone.wash] for something you are meant to read,
/// [MedallionTone.ghost] for something that is off, empty or disabled.
enum MedallionTone {
  /// Saturated fill, white glyph, coloured glow. The loudest. Cockpit tiles
  /// and primary destinations only — a screen with six of these has none.
  solid,

  /// A soft wash of the accent with the glyph in full colour. The default for
  /// a list row, a section, a tile. Carries the hue without shouting it.
  wash,

  /// Neutral. For an inactive, empty or disabled subject, where colour would
  /// imply a state the thing does not have.
  ghost,
}

/// Size steps. Named rather than free-form so two medallions on neighbouring
/// screens cannot end up 2px apart for no reason.
enum MedallionSize {
  /// 34pt chip, 18pt glyph. Inside a dense row or a cockpit tile.
  small(34, 18, radiusSmall + 2),

  /// 44pt chip, 22pt glyph. List row leading, More tiles. The default.
  medium(44, 22, radiusSmall + 4),

  /// 68pt chip, 30pt glyph. The subject of an empty or error state.
  large(68, 30, radiusCard);

  final double box;
  final double glyph;
  final double radius;
  const MedallionSize(this.box, this.glyph, this.radius);
}

class IconMedallion extends StatelessWidget {
  final IconData icon;

  /// The hue. Defaults to the theme's accent, which is the right answer for
  /// most rows — pass a semantic colour only when the colour means something.
  final Color? color;

  final MedallionTone tone;
  final MedallionSize size;

  /// Overrides the glyph colour. Rarely needed; the tone picks it correctly.
  final Color? iconColor;

  const IconMedallion({
    required this.icon,
    this.color,
    this.tone = MedallionTone.wash,
    this.size = MedallionSize.medium,
    this.iconColor,
    super.key,
  });

  /// A person, framed the same way as everything else.
  ///
  /// Rosters used a `CircleAvatar`, which is Material's shape and not this
  /// app's — a circle next to a column of rounded squares reads as a foreign
  /// object. Same medallion, initial instead of a glyph.
  static Widget initial(
    String name, {
    Color? color,
    MedallionSize size = MedallionSize.medium,
    bool inactive = false,
  }) =>
      _InitialMedallion(
        name: name,
        color: color,
        size: size,
        inactive: inactive,
      );

  @override
  Widget build(BuildContext context) {
    final accent = color ?? context.accent;
    final isDark = context.isDark;

    final (fill, glyph, glow) = switch (tone) {
      MedallionTone.solid => (
          accent,
          iconColor ?? context.onHeader,
          // The glow is the point of this tone. It is one of the two places in
          // the app where a zero-offset halo is correct rather than decorative:
          // the chip is saturated and is meant to look like it is emitting.
          glowOf(accent, alpha: isDark ? 0.42 : 0.32, blur: 12),
        ),
      MedallionTone.wash => (
          // Dark mode needs a stronger wash to separate from a near-black
          // page; light mode needs a weaker one or the tint becomes a button.
          accent.withValues(alpha: isDark ? 0.20 : 0.12),
          iconColor ?? accent,
          null,
        ),
      MedallionTone.ghost => (
          context.insetSurface,
          iconColor ?? context.textMuted,
          null,
        ),
    };

    return Container(
      width: size.box,
      height: size.box,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(size.radius),
        boxShadow: glow,
      ),
      child: Icon(icon, size: size.glyph, color: glyph),
    );
  }
}

/// [IconMedallion.initial] — a person's first letter in the same frame.
class _InitialMedallion extends StatelessWidget {
  final String name;
  final Color? color;
  final MedallionSize size;
  final bool inactive;

  const _InitialMedallion({
    required this.name,
    required this.size,
    this.color,
    this.inactive = false,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    final accent = inactive ? context.textMuted : (color ?? context.accent);
    final isDark = context.isDark;

    return Container(
      width: size.box,
      height: size.box,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(size.radius),
      ),
      child: Text(
        letter,
        // Poppins: this is a display character, not body text, and Poppins is
        // the face that actually ships a Bold.
        style: AppTextStyles.numberInline.copyWith(
          color: accent,
          fontSize: size.glyph * 0.8,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}
