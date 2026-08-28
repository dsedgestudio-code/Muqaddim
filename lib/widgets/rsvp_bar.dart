import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../providers/wall_provider.dart';

/// Answering an invitation: the tally, and the three chips.
///
/// Shared by the wall post card and the member's "Coming up" card, because
/// they are the same decision reached from two directions — the announcement,
/// and the calendar entry it announced. Two copies would be two places for the
/// withdraw rule to drift.
///
/// [onRespond] null means this viewer does not get to answer: the post did not
/// ask, or they wrote it. The tally still shows, which is the whole reason the
/// In-Charge ticked the box.
class RsvpBar extends StatelessWidget {
  final RsvpTally? tally;

  /// This viewer's answer — `yes`, `no`, `maybe`, or null for unanswered.
  final String? mine;

  final ValueChanged<String?>? onRespond;

  /// Fills its own recessed band on a wall post; sits transparent inside a card
  /// that already has a surface of its own.
  final bool inset;

  const RsvpBar({
    required this.tally,
    required this.mine,
    this.onRespond,
    this.inset = true,
    super.key,
  });

  static const _options = [
    ('yes', "I'll be there", Icons.check_rounded),
    ('maybe', 'Maybe', Icons.help_outline_rounded),
    ('no', "Can't make it", Icons.close_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final t = tally;

    return Container(
      width: double.infinity,
      // A groove, not a hairline. `context.hairline` is a saturated blue in
      // dark mode and would read as a filled band rather than a recess.
      color: inset ? context.insetSurface : null,
      padding: EdgeInsets.fromLTRB(
        inset ? spaceStandard : 0,
        spaceMedium,
        inset ? spaceStandard : 0,
        inset ? spaceMedium : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // Never "0 coming". The state every invitation starts in should
            // not read as a failed one.
            t == null || t.total == 0
                ? 'No answers yet'
                : '${t.yes} coming'
                    '${t.maybe > 0 ? '  ·  ${t.maybe} maybe' : ''}'
                    '${t.no > 0 ? '  ·  ${t.no} cannot' : ''}',
            style: AppTextStyles.labelSmall
                .copyWith(color: context.textSecondary),
          ),
          if (onRespond != null) ...[
            const SizedBox(height: spaceSmall),
            Wrap(
              spacing: spaceSmall,
              runSpacing: spaceSmall,
              children: [
                for (final (value, label, icon) in _options)
                  ChoiceChip(
                    selected: mine == value,
                    // Tapping your current answer withdraws it. Withdrawing is
                    // not the same as answering "no" — one is silence, the
                    // other is information the In-Charge can plan around.
                    onSelected: (_) =>
                        onRespond!(mine == value ? null : value),
                    avatar: Icon(icon,
                        size: 16,
                        color: mine == value
                            ? colorWhite
                            : context.textSecondary),
                    label: Text(label),
                    labelStyle: AppTextStyles.labelSmall.copyWith(
                      color: mine == value ? colorWhite : context.textPrimary,
                    ),
                    selectedColor: context.accent,
                    backgroundColor: context.cardSurface,
                    showCheckmark: false,
                    side: BorderSide(color: context.hairline),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
