import 'package:flutter/material.dart';

/// Count-up animation for numbers on hero cards and dashboards.
///
/// Animates from the PREVIOUS value rather than always from zero, so a stat
/// that updates from 12 to 13 ticks by one instead of replaying the whole
/// count. `TweenAnimationBuilder` handles that automatically when the `end`
/// changes; the initial build is the only one that runs from 0.
class StatCounter extends StatelessWidget {
  final int value;
  final TextStyle style;
  final Duration duration;

  /// Appended to the number, e.g. a currency symbol or unit.
  final String? suffix;

  const StatCounter({
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 800),
    this.suffix,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOut,
      builder: (context, val, _) => Text(
        '${val.round()}${suffix ?? ''}',
        // Tabular figures keep every digit the same width, so the number does
        // not jitter sideways as it climbs through 9 → 10 → 11.
        style: style.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
