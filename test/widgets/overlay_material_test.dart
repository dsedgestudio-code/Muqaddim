import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/models/achievement.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:muqaddim/widgets/achievement_banner.dart';
import 'package:muqaddim/widgets/achievement_overlay.dart';
import 'package:muqaddim/widgets/offline_banner.dart';

/// Text in the shell's overlays must not inherit the unstyled-text fallback.
///
/// ⚠️ THIS SHIPPED, AND IT WAS VISIBLE ON EVERY BADGE EARNED.
///
/// A `Text` with no `Material` ancestor inherits Flutter's fallback style: a
/// DOUBLE YELLOW UNDERLINE under every word. `RoleShell` renders its banners
/// and the achievement overlay as siblings of the Scaffold in a `Stack`, so
/// they sat outside the only Material in the tree. The banner's own styles set
/// a colour and inherited everything else, so the colour looked correct and
/// the underline came with it — "Achievement Unlocked! / Three in a Row",
/// underlined in yellow.
///
/// Nothing failed. A missing Material is a rendering DEFAULT, not an error, so
/// there was no exception, no overflow stripe and no failing test. It was
/// found by rendering a real screen and looking at it.
///
/// This pins the property directly: given no Material at all, the widget must
/// still resolve to text with no decoration.
void main() {
  /// Every widget `RoleShell` mounts as a sibling of the Scaffold.
  ///
  /// ⚠️ ADD TO THIS LIST WHEN YOU ADD AN OVERLAY. That is the whole guard: two
  /// of the four got it right by accident and two did not, and the difference
  /// was invisible until somebody looked at a rendered screen.
  final overlays = <String, Widget>{
    'AchievementBanner': const AchievementBanner(achievement: _badge),
    'AchievementOverlay': AchievementOverlay(achievement: _major, onDismissed: () {}),
    'OfflineBanner': const OfflineBanner(),
  };

  for (final entry in overlays.entries) {
    testWidgets('${entry.key} draws no decorated text without an ancestor '
        'Material', (tester) async {
      await tester.pumpWidget(MaterialApp(
        // ⚠️ `home:` WOULD HIDE THE BUG. A Scaffold brings its own Material,
        // and that is precisely what the real tree did NOT have: these are
        // Stack siblings of the Scaffold, not children of it. So the widget is
        // mounted bare, the way `RoleShell` mounts it.
        builder: (_, __) => ProviderScope(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Align(alignment: Alignment.topCenter, child: entry.value),
          ),
        ),
        home: const SizedBox.shrink(),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      final offenders = <String>[];
      for (final element in find.byType(Text).evaluate()) {
        final widget = element.widget as Text;
        final effective = DefaultTextStyle.of(element).style.merge(widget.style);
        final decoration = effective.decoration;
        if (decoration != null && decoration != TextDecoration.none) {
          offenders.add('"${widget.data}" → $decoration '
              '(${effective.decorationColor}, ${effective.decorationStyle})');
        }
      }

      expect(offenders, isEmpty,
          reason: 'These strings resolve to decorated text, which is exactly '
              'what a missing Material ancestor looks like — Flutter '
              'underlines unstyled text in double yellow:\n'
              '  ${offenders.join("\n  ")}');

      // These overlays dismiss themselves on a timer — that is the feature —
      // and `testWidgets` fails a test that ends with one outstanding. Run the
      // clock past it rather than reaching into the widget to cancel it.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
  }
}

const _badge = Achievement(
  id: 'three-in-a-row',
  code: 'three_in_a_row',
  name: 'Three in a Row',
  description: 'Three programmes attended back to back.',
  icon: 'local_fire_department',
  points: 0,
  isMajor: false,
);

const _major = Achievement(
  id: 'champion',
  code: 'champion',
  name: 'Champion of the Year',
  description: 'Top of the organisation when the year closed.',
  icon: 'workspace_premium',
  points: 0,
  isMajor: true,
);
