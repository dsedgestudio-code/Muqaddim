import 'package:flutter/material.dart';
import '../app/theme.dart';

/// The rule above a section, with an optional action.
///
/// ── Rhythm ────────────────────────────────────────────────────────────────
///
/// The padding is deliberately lopsided: [spaceSection] above, [spaceSmall]
/// below. A heading belongs to what follows it, so the gap that separates it
/// from the section *above* has to be several times the gap to its own content.
/// Even padding is the most common spacing mistake in an app like this — it
/// makes every heading float equidistant between two blocks and belong to
/// neither, which is why a screen full of correctly-styled sections can still
/// read as an undifferentiated list.
///
/// The label is uppercase at [AppTextStyles.overline] tracking. Caps have no
/// ascender/descender rhythm to separate them, so at 11px they clot together
/// without the extra letterspacing — the detail that separates a set label from
/// a `.toUpperCase()` call.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Red treatment for sections that need attention.
  final bool isAlert;

  /// Tightens the space above, for a header directly under another band that
  /// already provided the separation.
  final bool tight;

  const SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    this.isAlert = false,
    this.tight = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final tone = isAlert ? colorRed : context.textSecondary;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        spaceScreen,
        tight ? spaceStandard : spaceSection - spaceSmall,
        // Less padding on the action side: a TextButton carries its own
        // horizontal padding, and stacking the two pushed the action visibly
        // further from the edge than the title was.
        actionLabel != null ? spaceSmall : spaceScreen,
        spaceSmall,
      ),
      child: Row(
        children: [
          // An alert section gets a small dot, not a red word. Colour alone
          // never carries meaning in this app — but here the label already
          // says what the section is, so the dot is a second channel rather
          // than the only one.
          if (isAlert) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: colorRed,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: spaceSmall),
          ],
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: AppTextStyles.overline.copyWith(color: tone),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (actionLabel != null)
            // TextButton, not GestureDetector: this needs a tap target of at
            // least 44dp and a visible focus state to be reachable.
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: spaceMedium),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: context.accent,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded,
                      size: 15, color: context.accent),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
