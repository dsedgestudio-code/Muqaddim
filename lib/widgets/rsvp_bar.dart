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

  /// The gathering has already happened, so there is nothing left to answer.
  ///
  /// The answers STAY VISIBLE — they are the record of who said they were
  /// coming, and the In-Charge reads them against who actually did. What goes
  /// is the invitation.
  final bool closed;

  const RsvpBar({
    required this.tally,
    required this.mine,
    this.onRespond,
    this.inset = true,
    this.programName,
    this.onOpenAnswers,
    this.closed = false,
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

  /// Ask before the answer becomes everybody's business.
  ///
  /// Deliberately names the CONSEQUENCE rather than the action — "you will be
  /// counted in" is what the tap actually does, and it is the part somebody
  /// tapping to see what happens does not know.
  ///
  /// Withdrawing is confirmed too, and for the stronger reason: the In-Charge
  /// has already planned around the answer, and silently disappearing from a
  /// count is worse than never having given one.
  Future<bool> _confirm(
    BuildContext context,
    RsvpAnswer answer,
    bool withdrawing,
  ) async {
    final about = programName == null ? 'this gathering' : programName!;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(withdrawing ? 'Withdraw your answer?' : answer.label),
        content: Text(
          withdrawing
              ? 'You will be taken out of the count for $about. The '
                  'In-Charge will not be told why.'
              : switch (answer) {
                  RsvpAnswer.yes =>
                    'You will be counted as coming to $about.',
                  RsvpAnswer.late$ =>
                    'You will be counted as coming to $about, arriving late.',
                  RsvpAnswer.maybe =>
                    'You will be shown as unsure about $about. The In-Charge '
                        'will not count on you.',
                  RsvpAnswer.no =>
                    'You will be shown as not coming to $about.',
                  RsvpAnswer.callMe =>
                    'The In-Charge will be asked to call you about $about.',
                },
        ),
        actions: [
          // Autofocus on the way out, like the sign-out dialog: the default
          // target should be the one that changes nothing.
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(withdrawing ? 'Withdraw' : 'Confirm'),
          ),
        ],
      ),
    );
    return ok ?? false;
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
          // ⚠️ A CLOSED INVITATION SAYS SO, RATHER THAN SHOWING DEAD CHIPS.
          //
          // The owner found this by opening the wall, scrolling to old posts
          // and tapping "I'll be there" at random — every tap recorded a real
          // answer against a gathering that had already happened, into the
          // tally the In-Charge reads as expected attendance.
          //
          // The tally above stays: it is the record of who said they were
          // coming, which is exactly what the In-Charge checks against who
          // actually did.
          if (closed)
            Padding(
              padding: const EdgeInsets.only(top: spaceMicro),
              child: Text(
                'This gathering has passed.',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textMuted),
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
                    //
                    // ⚠️ CONFIRMED, NOT COMMITTED ON THE TAP — the owner's
                    // call. He opened the wall, tapped chips at random to see
                    // what they did, and every tap became a public commitment
                    // somebody was going to plan around. An answer here is not
                    // a private preference; it is a number the In-Charge cooks
                    // for.
                    //
                    // The confirmation lives HERE rather than at the two call
                    // sites, because there are two — the wall card and the
                    // member dashboard's "Coming up" — and this widget already
                    // knows the answer's wording and the programme's name. One
                    // place, or it drifts.
                    onSelected: (_) async {
                      final withdrawing = mine == a.value;
                      if (!await _confirm(context, a, withdrawing)) return;
                      onRespond!(withdrawing ? null : a.value);
                    },
                    avatar: Icon(a.icon,
                        size: 16,
                        color: mine == a.value
                            ? context.onHeader
                            : context.textSecondary),
                    label: Text(a.label),
                    labelStyle: AppTextStyles.labelSmall.copyWith(
                      color: mine == a.value ? context.onHeader : context.textPrimary,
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
