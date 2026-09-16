import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../core/islamic_calendar.dart';
import '../core/prayer_location.dart';
import '../core/prayer_schedule.dart';
import '../providers/prayer_log_provider.dart';
import '../providers/settings_provider.dart';
import 'celebration_overlay.dart';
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

  /// The instant the five chips are locked against. Null means the real clock,
  /// which is what the app always passes.
  ///
  /// ⚠️ EXISTS SO THE LOCK CAN BE TESTED AT A CHOSEN HOUR. Every chip's state
  /// now depends on the time of day, so a test that read `DateTime.now()`
  /// would assert something different depending on when it ran — green all
  /// morning and red after Isha. `DashboardHeader` carries the same parameter
  /// for the same reason.
  final DateTime? now;

  const PrayerCheckCard({
    this.showDisclosure = true,
    this.footer,
    this.now,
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

  /// When each of today's five opens, keyed by the app's own [Prayer].
  ///
  /// ── ⚠️ TWO `Prayer` ENUMS, JOINED ON THE LABEL ────────────────────────────
  /// `prayer_log_provider` has one (it carries the string stored in the
  /// database) and the `adhan` package has another (it carries the times).
  /// They are not interchangeable and neither can be cast to the other. The
  /// label — 'Fajr', 'Dhuhr' … — is identical in both and is the only join
  /// key that will not silently misalign if either list is ever reordered.
  ///
  /// ── ⚠️ THE DATE IS KARACHI'S, THE COMPARISON IS THE RAW INSTANT ───────────
  ///
  /// Two different uses of the clock, and getting either backwards is a real
  /// defect. The guard test caught this one on a machine at UTC−7:
  ///
  ///   · WHICH DAY to ask for must be the day in KARACHI, because these are
  ///     Karachi's prayer times. Passing `at` straight in asks for the
  ///     DEVICE's calendar day, and the two are not the same day for most of
  ///     the clock outside PKT — for 13 September, Fajr's instant lands on 12
  ///     September on a UTC−7 phone. Keyed off the device's day, the card
  ///     fetched the wrong day's times, and at dawn in Karachi it would have
  ///     had Isha already open. That is precisely the hole this feature was
  ///     built to close.
  ///
  ///   · The COMPARISON below then uses the raw instants, untouched.
  ///     `prayer_schedule.dart` says why: `atPrayerZone` is for PRINTING a
  ///     time, and the instants were never wrong. Adjusting them before
  ///     comparing would shift every lock by five hours.
  ///
  /// So `atPrayerZone` appears here to read a DATE off the wall clock, and
  /// again at the message to print a TIME — and nowhere near the comparison.
  Map<Prayer, DateTime> _opensAt(DateTime at) {
    final karachi = atPrayerZone(at);
    final slots = slotsOf(prayerTimesFor(
      OrgLocation.latitude,
      OrgLocation.longitude,
      date: DateTime(karachi.year, karachi.month, karachi.day),
    ));
    return {
      for (final p in Prayer.values)
        p: slots.firstWhere((s) => s.name == p.label).time,
    };
  }

  @override
  Widget build(BuildContext context) {
    final logged = ref.watch(todaysPrayersProvider).valueOrNull;
    final streak = ref.watch(prayerStreakProvider).valueOrNull ?? 0;
    final done = logged?.length ?? 0;

    final at = widget.now ?? DateTime.now();
    final opensAt = _opensAt(at);

    // ⚠️ `currentSeason`, NOT `context.isRamadan`. The theme's season honours
    // the appearance opt-out, and somebody who turned the cream palette off
    // has not said they stopped fasting. These are times, not decoration.
    final isRamadan =
        ref.watch(currentSeasonProvider) == IslamicSeason.ramadan;

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceStandard, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
          boxShadow: context.isDark ? null : context.shadowCard,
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
            // Ramadan only, and above the chips: on a fasting day these two
            // times are what the card is opened for.
            if (isRamadan) ...[
              const SizedBox(height: spaceStandard),
              _FastingTimes(
                sehriEnds: opensAt[Prayer.fajr]!,
                iftar: opensAt[Prayer.maghrib]!,
                // ⚠️ THE FAST TICK LIVES HERE, WITH THE TIMES, NOT AMONG THE
                // FIVE CHIPS. A sixth chip in that row would read as a sixth
                // prayer, and it is not one — it is a different kind of thing
                // with a different rule behind it (never ranked, own table,
                // no mode). Beside the two times it belongs to, it reads as
                // what it is: today's fast.
                fasted: ref.watch(todaysFastProvider).valueOrNull ?? false,
                onFasted: (v) async {
                  AppFeedback.tap();
                  try {
                    await ref.read(todaysFastProvider.notifier).setFasted(v);
                  } catch (e) {
                    if (context.mounted) {
                      AppFeedback.showError(context,
                          message: 'Could not save that. Try again.');
                    }
                  }
                },
              ),
            ],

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

                    // A prayer already ticked is never locked. Its time has
                    // obviously come — and unticking is how somebody corrects
                    // a mistake, which must not be taken away from them.
                    locked:
                        !(logged?.contains(p.value) ?? false) &&
                            at.isBefore(opensAt[p]!),

                    // ⚠️ WITHOUT THIS, BLUE AND RED ARE UNREACHABLE. A tick
                    // stores `mode = 'individual'` by default, so the grid
                    // would be a wall of yellow and the two states the owner
                    // asked for would exist in the database and nowhere else —
                    // built at both ends, connected at neither.
                    onLongPress: () => _askMode(context, ref, p),

                    onTap: () async {
                      final was = logged!.contains(p.value);

                      // ⚠️ THE REFUSAL, AND THE WHOLE POINT OF THE FEATURE.
                      // Reported from production: "I can lie and mark all the
                      // prayers." A prayer whose time has not come cannot be
                      // ticked — and the chip says WHEN rather than simply
                      // declining, because a person who is early has done
                      // nothing wrong and should not be told off for it.
                      //
                      // `atPrayerZone` HERE, because this one PRINTS a time.
                      // The comparison above used the raw instant; showing
                      // that instant on a device outside PKT would name an
                      // hour that is correct and unrecognisable.
                      if (!was && at.isBefore(opensAt[p]!)) {
                        AppFeedback.showInfo(
                          context,
                          message: '${p.label} opens at '
                              '${DateFormat.jm().format(atPrayerZone(opensAt[p]!))}.',
                        );
                        return;
                      }

                      AppFeedback.tap();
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

  /// True while this prayer's time has not come. See [PrayerCheckCard]'s own
  /// doc for why it cannot be ticked yet.
  ///
  /// ⚠️ STILL TAPPABLE. A control that does nothing when pressed teaches the
  /// reader that the app is broken, not that they are early — so the chip
  /// keeps its tap and spends it saying when it opens.
  final bool locked;

  const _PrayerChip({
    required this.prayer,
    required this.done,
    required this.enabled,
    required this.onTap,
    required this.onLongPress,
    this.locked = false,
  });

  // ⚠️ THE FLOURISH IS NO LONGER HERE. It used to be a 48px Lottie stacked
  // over this chip; it now plays full-screen from `CelebrationOverlay`, so
  // this widget is only the chip again. The "stays tappable while it plays"
  // property that mattered here is preserved there by `IgnorePointer`.
  @override
  Widget build(BuildContext context) => _chip(context);

  Widget _chip(BuildContext context) {
    return GestureDetector(
      // No mode sheet on a prayer that cannot be ticked — there is no record
      // yet for "in congregation" or "qaza" to describe.
      onLongPress: enabled && !locked ? onLongPress : null,
      child: ChoiceChip(
      selected: done,
      // ⚠️ `onSelected` STAYS WIRED WHILE LOCKED, and the refusal happens in
      // the card. Passing null here would grey the chip out the way a disabled
      // control does and then swallow the touch, which is the treatment that
      // makes a reader tap twice and conclude nothing works.
      onSelected: enabled ? (_) => onTap() : null,
      // A tick when logged; nothing at all when not. An empty circle in each
      // slot would draw the eye to the four things undone.
      //
      // A clock while locked: the one glyph that says "not yet" rather than
      // "not allowed", which is the whole distinction this feature rests on.
      // ⚠️ `onSecondaryContainer`, NOT `colorWhite`, AND THIS FIXES A REAL
      // CONTRAST FAILURE THAT WAS ALREADY SHIPPING.
      //
      // A selected chip is filled with the scheme's `secondaryContainer`,
      // which in light mode is #90E0EF — a pale cyan. White on that measures
      // about 1.4:1. So the label on every prayer somebody HAD prayed has been
      // near-invisible in light mode, and the tick with it; it took rendering
      // the same card in a warm palette to notice, because the failure looks
      // identical in both and neither looks broken enough to question.
      //
      // `onSecondaryContainer` is the colour the scheme names for exactly this
      // — deep navy in the ordinary theme, warm ink in Ramadan — and it is
      // legible on either fill.
      avatar: done
          ? Icon(Icons.check_rounded,
              size: 16, color: Theme.of(context).colorScheme.onSecondaryContainer)
          : locked
              ? Icon(Icons.schedule_rounded,
                  size: 14, color: context.textMuted)
              : null,
      label: Text(prayer.label),
      labelStyle: AppTextStyles.labelSmall.copyWith(
        color: done
            ? Theme.of(context).colorScheme.onSecondaryContainer
            : locked
                ? context.textMuted
                : context.textPrimary,
        fontWeight: done ? FontWeight.w600 : null,
      ),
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
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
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
            leading: Icon(Icons.groups_rounded, color: context.accent),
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

/// The two times a fasting day turns on.
///
/// ── ⚠️ "SEHRI ENDS", NOT "IMSAK" ──────────────────────────────────────────
///
/// Many Pakistani calendars print an Imsak a few minutes before Fajr as a
/// precaution — stop eating early, to be safe. That is a real and widespread
/// practice, but the number of minutes is a choice somebody has to make, and
/// this app has not been told which. Inventing one would be putting a ruling in
/// the organisation's mouth.
///
/// So these are the two times the sources give and the app already computes
/// exactly: the fast begins at Fajr and ends at Maghrib. If the organisation
/// wants a precautionary Imsak, it is one subtraction and a decision — and the
/// decision is the hard part, not the subtraction.
///
/// ⚠️ `atPrayerZone` BECAUSE THESE ARE PRINTED. `prayer_schedule.dart` is
/// explicit: that helper is for showing a time, and comparing times uses the
/// raw instants. The lock above compares; this prints.
class _FastingTimes extends StatelessWidget {
  final DateTime sehriEnds;
  final DateTime iftar;
  final bool fasted;
  final ValueChanged<bool> onFasted;

  const _FastingTimes({
    required this.sehriEnds,
    required this.iftar,
    required this.fasted,
    required this.onFasted,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat.jm();

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceStandard, vertical: spaceMedium),
      decoration: BoxDecoration(
        color: context.insetSurface,
        borderRadius: BorderRadius.circular(radiusCard - 4),
        border: Border.all(color: context.hairline),
      ),
      child: Column(
        children: [
          // Two halves of one day, so they are one object with a rule between
          // them rather than two cards that happen to sit together.
          Row(
            children: [
              Expanded(
                child: _Half(
                  icon: Icons.bedtime_outlined,
                  label: 'Sehri ends',
                  time: fmt.format(atPrayerZone(sehriEnds)),
                ),
              ),
              Container(width: 1, height: 34, color: context.hairline),
              Expanded(
                child: _Half(
                  icon: Icons.wb_twilight_rounded,
                  label: 'Iftar',
                  time: fmt.format(atPrayerZone(iftar)),
                ),
              ),
            ],
          ),
          const SizedBox(height: spaceMedium),
          Divider(height: 1, color: context.hairline),
          const SizedBox(height: spaceSmall),

          // ⚠️ NO STREAK, NO COUNT, NO "X OF 30". The prayer card's own rule —
          // nothing here counts what was missed — applies with more force to
          // fasting, where a missed day is often an obligation to make up
          // rather than a failure, and sometimes a medical necessity. It asks
          // one question about today and says nothing about any other day.
          InkWell(
            onTap: () => onFasted(!fasted),
            borderRadius: BorderRadius.circular(radiusSmall),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    fasted
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 20,
                    color: fasted ? context.accent : context.textMuted,
                  ),
                  const SizedBox(width: spaceSmall),
                  Text(
                    fasted ? 'Fasted today' : 'Did you fast today?',
                    style: AppTextStyles.labelLarge.copyWith(
                      color:
                          fasted ? context.textPrimary : context.textSecondary,
                      fontWeight: fasted ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ⚠️ THIS LINE IS A PRIVACY PROMISE, NOT A CAPTION.
          //
          // The disclosure at the foot of this card says the In-Charge and the
          // Nazim can see "your prayer record" and that it counts toward the
          // leaderboard. All true — of PRAYER. The fast is the opposite on both
          // counts: own-rows-only in the database, and deliberately outside
          // every scoring function (patch 195).
          //
          // Sitting a few lines above that paragraph, the tick would inherit
          // its meaning by proximity, and somebody would reasonably conclude
          // their fasting is being watched and ranked. Saying so here costs one
          // line and removes the ambiguity at the point it arises.
          Text(
            'Only you can see this.',
            style: AppTextStyles.labelSmall.copyWith(color: context.textMuted),
          ),
        ],
      ),
    );
  }
}

class _Half extends StatelessWidget {
  final IconData icon;
  final String label;
  final String time;

  const _Half({required this.icon, required this.label, required this.time});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: context.textSecondary),
              const SizedBox(width: 5),
              Text(label,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary)),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            time,
            // Tabular figures: the two sit side by side and a ragged pair of
            // clock times reads as sloppy at a glance.
            style: AppTextStyles.numberInline.copyWith(
              color: context.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
        ],
      );
}
