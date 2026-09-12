import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import 'celebration_overlay.dart';
import '../core/app_feedback.dart';
import '../providers/prayer_log_provider.dart';
import 'icon_medallion.dart';

/// Today's five, and the streak they build.
///
/// ── WHY THIS IS ON EVERY ROLE'S DASHBOARD ─────────────────────────────────
/// Everything else in Muqaddim moves weekly — a programme, a wall post, a
/// monthly Rudad. This is the only thing that gives anyone a reason to open the
/// app tomorrow, and it is the same for a member, a Circle In-Charge and the
/// Nazim: holding a responsibility does not change what the day asks of you.
///
/// ── THE TONE IS THE FEATURE ───────────────────────────────────────────────
/// Nothing here counts what was missed. There is no "2 of 5" framing, no red,
/// no empty slots rendered as failures — an unticked prayer is simply untinted,
/// and the line underneath talks about what is there rather than what is not.
/// A person opening this at 9am has prayed one of five, and an app that told
/// them so in red would be technically right and would never be opened again.
///
/// ⚠️ THE DISCLOSURE LINE IS NOT OPTIONAL, AND IT NOW SAYS SOMETHING STRONGER.
/// The owner's decision has changed twice. It was: the In-Charge sees an
/// aggregate, never prayer by prayer. It is now: the In-Charge and the Nazim
/// see the full month, and prayers count toward the leaderboard (patches 165
/// and 166). Somebody ticking these boxes has to know that BEFORE they tick
/// them — logging what you believe is private when it is not is the one way
/// this feature does harm, and that is truer now, not less true.
class PrayerCheckCard extends ConsumerStatefulWidget {
  /// Shown to the person whose prayers these are. False on a screen where the
  /// viewer is not the subject.
  final bool showDisclosure;

  /// A second rhythm, below a divider inside the same card.
  ///
  /// ⚠️ ONE PROGRESS CARD, NOT TWO. The member dashboard has a daily measure
  /// and a weekly one, and stacking them as separate cards was the mistake the
  /// Finance dashboard already made and had rebuilt out of it: two cards of
  /// equal weight read as two competing scores rather than one practice.
  ///
  /// The daily half is on top because it is the half that moves today. The
  /// weekly half sits under a rule, quieter, in one line — present, but not
  /// asking to be acted on before the thing that can be.
  final Widget? footer;

  const PrayerCheckCard({
    this.showDisclosure = true,
    this.footer,
    super.key,
  });

  @override
  ConsumerState<PrayerCheckCard> createState() => _PrayerCheckCardState();
}

class _PrayerCheckCardState extends ConsumerState<PrayerCheckCard> {
  @override
  void initState() {
    super.initState();
    // ⚠️ WARMED HERE, NOT AT THE MOMENT IT PLAYS. `prayer_success.json` is
    // 508 KB — the largest asset in the app by more than double — and it is
    // 508 KB of vector path data, not an embedded image, so `lottie` has to
    // parse the whole thing before the first frame can be drawn.
    //
    // Since the flourish went full-screen it plays on the tap itself, which
    // means that parse would land in the middle of the one interaction this
    // card exists for. On a cheap Android phone that is a visible hitch at the
    // exact moment the app is trying to feel good, and the owner named that
    // failure directly: taking time is fine if it looks good, hanging is not.
    //
    // Loading it when the card mounts moves the cost to a moment nobody is
    // watching. The composition is cached by the library, so every later play
    // is instant. Failure is ignored on purpose: a warm-up that cannot warm
    // must not break the screen it was trying to help.
    CelebrationOverlay.warm('assets/lottie/prayer_success.json');
  }

  @override
  Widget build(BuildContext context) {
    final logged = ref.watch(todaysPrayersProvider).valueOrNull;
    final streak = ref.watch(prayerStreakProvider).valueOrNull ?? 0;
    final done = logged?.length ?? 0;

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceStandard, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
          boxShadow: context.isDark ? null : shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconMedallion(
                  icon: Icons.self_improvement_rounded,
                  tone: done > 0 ? MedallionTone.solid : MedallionTone.ghost,
                  color: done > 0 ? context.accent : null,
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _headline(streak, done),
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _sub(streak, done),
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: spaceStandard),

            // Five equal slots. Wrap rather than Row so the labels survive
            // 320dp at 1.6 text scale, where five words do not fit a line.
            Wrap(
              spacing: spaceSmall,
              runSpacing: spaceSmall,
              children: [
                for (final p in Prayer.values)
                  _PrayerChip(
                    prayer: p,
                    // Null while loading — the chips render untinted rather
                    // than flashing every prayer as unticked and then filling
                    // in, which would read as a day being wiped.
                    done: logged?.contains(p.value) ?? false,
                    enabled: logged != null,

                    // ⚠️ WITHOUT THIS, BLUE AND RED ARE UNREACHABLE. A tick
                    // stores `mode = 'individual'` by default, so the grid
                    // would be a wall of yellow and the two states the owner
                    // asked for would exist in the database and nowhere else —
                    // built at both ends, connected at neither.
                    onLongPress: () => _askMode(context, ref, p),

                    onTap: () async {
                      AppFeedback.tap();
                      final was = logged!.contains(p.value);
                      try {
                        await ref
                            .read(prayerActionsProvider.notifier)
                            .setPrayer(p, prayed: !was);

                        // ⚠️ ON THE CONFIRMED WRITE, NOT ON THE TAP — S2.1.
                        //
                        // The tick itself is optimistic now (3C-6) and moves
                        // instantly. The flourish is the opposite: it says the
                        // server agreed, so firing it on tap would celebrate
                        // something that may still fail and roll back.
                        //
                        // Only on TICKING. Unticking is a correction — a
                        // celebration for undoing something reads as mockery.
                        // ⚠️ ON THE SCREEN, NOT ON THE CHIP. Owner,
                        // 2026-09-06. A 48px flourish inside a 48px chip
                        // is a busy tick, not a celebration. This is a
                        // large centred one that ignores pointers, so the
                        // next prayer stays tappable while it plays.
                        if (!was && context.mounted) {
                          CelebrationOverlay.play(
                            context,
                            asset: 'assets/lottie/prayer_success.json',
                          );
                        }
                      } catch (_) {
                        if (!context.mounted) return;
                        AppFeedback.showError(context,
                            message: 'Could not save that just now. It will '
                                'keep — try again in a moment.');
                      }
                    },

                  ),
              ],
            ),

            // ⚠️ THE LONG-PRESS HAD TO BE SAID OUT LOUD. Reported from
            // production: "Namaz ky option pe show nhi horha infiradi ya qaza"
            // — the three modes are not showing. They were never missing; the
            // sheet holds all three and always has. It opens on a LONG-PRESS,
            // and nothing anywhere said so, which for the person holding the
            // phone is the same as it not existing.
            //
            // The owner's call, 2026-09-12: keep the gesture, add the line.
            // A tap must stay one tap — it is the thing done five times a day —
            // so the mode cannot move onto the tap, and a second control per
            // chip would crowd a row that already wraps at 1.6 text scale.
            const SizedBox(height: spaceSmall),
            Text(
              'Hold a prayer to say how you prayed it — in congregation, '
              'alone, or qaza.',
              style:
                  AppTextStyles.labelSmall.copyWith(color: context.textMuted),
            ),

            if (widget.showDisclosure) ...[
              const SizedBox(height: spaceMedium),
              Text(
                // ⚠️ THIS SENTENCE CHANGED WHEN THE RULE DID, AND IT HAD TO.
                // It used to promise "only you can see which prayers you
                // logged". Patch 165 gives the In-Charge and the Nazim the
                // full month, and prayers now count toward your standing. A
                // disclosure that goes on describing the old rule is worse
                // than none: it is the app telling somebody their record is
                // private while it is being read.
                'Your Circle In-Charge and the Nazim can see your prayer '
                'record, day by day. It counts toward your standing on the '
                'leaderboard.',
                style:
                    AppTextStyles.labelSmall.copyWith(color: context.textMuted),
              ),
            ],

            if (widget.footer != null) ...[
              const SizedBox(height: spaceStandard),
              Divider(height: 1, color: context.hairline),
              const SizedBox(height: spaceStandard),
              widget.footer!,
            ],
          ],
        ),
      ),
    );
  }

  /// Never counts what is missing.
  ///
  /// "2 of 5" at nine in the morning is an accusation dressed as a statistic.
  /// The streak is the subject once there is one; before that, the invitation
  /// is.
  static String _headline(int streak, int done) {
    if (streak > 0) return '$streak day${streak == 1 ? '' : 's'} in a row';
    if (done == 5) return 'Today complete';
    if (done > 0) return 'Today under way';
    return "Today's prayers";
  }

  static String _sub(int streak, int done) {
    if (done == 5) {
      return streak > 1
          ? 'All five logged. The run continues.'
          : 'All five logged today.';
    }
    if (done > 0) return '$done logged so far today.';
    if (streak > 0) return 'Your run is safe until the day ends.';
    return 'Tap one as you pray it. Nobody sees which.';
  }
}

class _PrayerChip extends StatelessWidget {
  final Prayer prayer;
  final bool done;
  final bool enabled;
  final VoidCallback onTap;

  /// Opens the how-was-it-prayed sheet. Long-press, so the five-times-a-day
  /// tap keeps its meaning and its speed.
  final VoidCallback onLongPress;


  const _PrayerChip({
    required this.prayer,
    required this.done,
    required this.enabled,
    required this.onTap,
    required this.onLongPress,
  });

  // ⚠️ THE FLOURISH IS NO LONGER HERE. It used to be a 48px Lottie stacked
  // over this chip; it now plays full-screen from `CelebrationOverlay`, so
  // this widget is only the chip again. The "stays tappable while it plays"
  // property that mattered here is preserved there by `IgnorePointer`.
  @override
  Widget build(BuildContext context) => _chip(context);

  Widget _chip(BuildContext context) {
    return GestureDetector(
      onLongPress: enabled ? onLongPress : null,
      child: ChoiceChip(
      selected: done,
      onSelected: enabled ? (_) => onTap() : null,
      // A tick when logged; nothing at all when not. An empty circle in each
      // slot would draw the eye to the four things undone.
      avatar: done
          ? const Icon(Icons.check_rounded, size: 16, color: colorWhite)
          : null,
      label: Text(prayer.label),
      labelStyle: AppTextStyles.labelSmall
          .copyWith(color: done ? colorWhite : context.textPrimary),
      selectedColor: context.accent,
      backgroundColor: context.insetSurface,
      showCheckmark: false,
      side: BorderSide(color: context.hairline),
      ),
    );
  }
}

/// "How did you pray it?" — the sheet behind a long-press on a prayer chip.
///
/// Tapping a chip records the prayer and leaves the mode at 'individual',
/// which is the common case and must stay one tap. This is the correction, and
/// the only way to say "in congregation" or "qaza".
///
/// ⚠️ ALONE AND IN CONGREGATION SCORE THE SAME. The colour tells a member's
/// In-Charge the story; it does not move the ranking. QAZA SCORES NOTHING —
/// `member_scores()` counts the other two — so the sheet says so rather than
/// letting somebody discover it from a standing that did not move.
Future<void> _askMode(BuildContext context, WidgetRef ref, Prayer prayer) async {
  AppFeedback.tap();
  final chosen = await showModalBottomSheet<PrayerMode>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(spaceStandard),
            child: Text('How did you pray ${prayer.label}?',
                style: Theme.of(ctx).textTheme.titleMedium),
          ),
          ListTile(
            leading: const Icon(Icons.groups_rounded, color: colorPrimary),
            title: const Text('In congregation'),
            onTap: () => Navigator.of(ctx).pop(PrayerMode.congregation),
          ),
          ListTile(
            leading: const Icon(Icons.person_rounded, color: colorWarning),
            title: const Text('Alone'),
            onTap: () => Navigator.of(ctx).pop(PrayerMode.individual),
          ),
          ListTile(
            leading: const Icon(Icons.history_rounded, color: colorRed),
            title: const Text('Qaza — made up late'),
            subtitle: const Text('Recorded, but does not count toward your '
                'standing.'),
            onTap: () => Navigator.of(ctx).pop(PrayerMode.qaza),
          ),
          const SizedBox(height: spaceSmall),
        ],
      ),
    ),
  );
  if (chosen == null || !context.mounted) return;

  try {
    await ref.read(prayerActionsProvider.notifier).setMode(prayer, chosen);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text('${prayer.label} — ${chosen.label.toLowerCase()}.')));
  } catch (_) {
    if (!context.mounted) return;
    AppFeedback.showError(context,
        message: 'Could not save that just now. Try again.');
  }
}
