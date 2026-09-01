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

  /// BUILD_18 item 10b — the programme this post is asking about, so the strip
  /// says what is being answered rather than only how many answered.
  final String? programName;

  /// Opens the list of who is coming and who is not. Null makes the summary
  /// line plain text — on a post nobody may drill into, an underlined line
  /// that does nothing is worse than no affordance at all.
  final VoidCallback? onOpenAnswers;

  const RsvpBar({
    required this.tally,
    required this.mine,
    this.onRespond,
    this.inset = true,
    this.programName,
    this.onOpenAnswers,
    super.key,
  });

  /// The tally, worded as the In-Charge would say it out loud.
  ///
  /// Never "0 coming" — the state every invitation starts in should not read as
  /// a failed one. Zero counts are omitted rather than printed, so a line only
  /// ever contains numbers that happened.
  static String _summary(RsvpTally? t) {
    if (t == null || t.total == 0) return 'No answers yet';
    return [
      '${t.expected} coming',
      if (t.late > 0) '${t.late} late',
      if (t.maybe > 0) '${t.maybe} unsure',
      if (t.no > 0) '${t.no} cannot',
      // Last, and always shown when non-zero: it is the only figure here that
      // is a task rather than a headcount.
      if (t.callMe > 0) '${t.callMe} asked for a call',
    ].join('  ·  ');
  }

  @override
  Widget build(BuildContext context) {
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
          // The programme first, then the count, then the chevron that says
          // there is more behind it. The owner's shape: "[programme: name
          // (4 coming)]", and tapping it opens who is coming and who is not.
          InkWell(
            onTap: onOpenAnswers,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    programName == null
                        ? _summary(tally)
                        : '$programName  ·  ${_summary(tally)}',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ),
                if (onOpenAnswers != null)
                  Icon(Icons.chevron_right,
                      size: 18, color: context.textMuted),
              ],
            ),
          ),
          if (onRespond != null) ...[
            const SizedBox(height: spaceSmall),
            // Wrap, not Row. Five chips with real labels do not fit one line on
            // a 320dp phone, let alone at 1.6 text scale — a Row here would
            // overflow rather than reflow. Covered by layout_overflow_test.
            Wrap(
              spacing: spaceSmall,
              runSpacing: spaceSmall,
              children: [
                for (final a in RsvpAnswer.values)
                  ChoiceChip(
                    selected: mine == a.value,
                    // Tapping your current answer withdraws it. Withdrawing is
                    // not the same as answering "no" — one is silence, the
                    // other is information the In-Charge can plan around.
                    onSelected: (_) =>
                        onRespond!(mine == a.value ? null : a.value),
                    avatar: Icon(a.icon,
                        size: 16,
                        color: mine == a.value
                            ? colorWhite
                            : context.textSecondary),
                    label: Text(a.label),
                    labelStyle: AppTextStyles.labelSmall.copyWith(
                      color: mine == a.value ? colorWhite : context.textPrimary,
                    ),
                    // "Please call me" is a request, not an attendance answer,
                    // so it carries the warning tone the rest of the app uses
                    // for things that need somebody to act.
                    selectedColor:
                        a == RsvpAnswer.callMe ? colorWarning : context.accent,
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
