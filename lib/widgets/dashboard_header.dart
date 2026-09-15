import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';

import 'nazim_insignia.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';

import '../app/theme.dart';
import '../core/prayer_schedule.dart';
import 'avatar.dart';
import 'geometric_pattern_overlay.dart';
import 'icon_medallion.dart';

/// The signature header every dashboard opens with.
///
/// Navy → ocean gradient, khatam pattern at 8% (rule 7), Hijri pill, the
/// Bismillah, the greeting, and today's prayer strip with the current prayer
/// lit in cyan. It is the first thing anyone sees on opening the app, so it is
/// the piece that has to feel expensive.
///
/// The prayer strip is computed on-device by `adhan` and needs no network
/// (rule 14) — the header renders identically in airplane mode.
///
/// Every role uses this. The parts that differ per role are [subtitle] and the
/// optional [trailing] stat, so a Nazim's header and a member's header are the
/// same object with different words in them.
class DashboardHeader extends StatelessWidget {
  /// The person's name, large.
  final String name;

  /// One line under the name — the role, the circle, whatever grounds them.
  final String? subtitle;

  /// Where prayer times are computed for. Karachi by default.
  final double latitude;
  final double longitude;

  /// Shown at the bottom-right of the gradient, above the prayer strip. A
  /// headline number the role cares about most.
  final Widget? trailing;

  /// Their profile picture, or null for the initial.
  final String? avatarUrl;

  /// Off by default, so every existing caller renders exactly as before and
  /// each role opts in deliberately. A Nazim's header is a command surface and
  /// does not need their own face on it; a member's is personal and does.
  final bool showAvatar;

  /// Usually "go to my profile". Null leaves the avatar inert rather than
  /// tappable-looking-and-dead.
  final VoidCallback? onAvatarTap;

  /// The signed-in person, so the header can show the office insignia beside
  /// their name when they hold it. Null on the guest and waiting dashboards,
  /// which have no profile to be the Nazim of.
  final String? profileId;

  const DashboardHeader({
    required this.name,
    this.profileId,
    this.subtitle,
    this.latitude = 24.8607,
    this.longitude = 67.0011,
    this.trailing,
    this.avatarUrl,
    this.showAvatar = false,
    this.onAvatarTap,
    this.now,
    super.key,
  });

  /// The instant the prayer strip is read against. Null means the real clock,
  /// which is what the app always passes.
  ///
  /// ⚠️ EXISTS FOR THE PREVIEW GOLDENS, AND THAT IS A REAL BUG IT FIXES. Six
  /// goldens contain this header, the strip highlights whichever prayer is
  /// next, and `DateTime.now()` made all six fail every time the day moved
  /// past a prayer — a suite that goes red on its own overnight teaches people
  /// to re-baseline goldens without looking, which is how a genuine visual
  /// regression gets waved through.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    // ⚠️ ALL THREE READ THE SAME INSTANT. Pinning only `currentPrayer` was
    // half a fix: `HijriCalendar.now()` rolls at midnight and the prayer times
    // themselves shift a minute or two a day, so six preview goldens still
    // went red overnight — just for a different reason than before.
    final at = now ?? DateTime.now();
    final hijri = HijriCalendar.fromDate(at);
    final times = prayerTimesFor(latitude, longitude, date: at);
    final slots = slotsOf(times);
    final current = currentPrayer(times, at);

    return Container(
      // Bleeds to the top edge and under the status bar — the gradient should
      // meet the notch, not float below it in a box.
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + spaceStandard,
        bottom: spaceLarge,
      ),
      decoration: BoxDecoration(
        gradient: context.headerGradient,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(spaceXL),
        ),
        boxShadow: context.shadowFloat,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(spaceXL),
        ),
        child: Stack(
          children: [
            // Rule 7: 8% on hero surfaces. Any louder and the numbers on top of
            // it stop being the thing you read first.
            const Positioned.fill(
              child: GeometricPatternOverlay(
                opacity: 0.08,
                variant: PatternVariant.hero,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date pill first and centred, Bismillah beneath it — the
                // arrangement in the reference. Side by side, 22pt Arabic and a
                // date capsule fight for the same row and the Bismillah wraps
                // onto a second line, which is not something to let happen to
                // this particular sentence.
                // ⚠️ NOTHING SHARES THIS ROW WITH THE DATE. A notification bell
                // was put at the right margin here and taken out again: even
                // floated over a Stack rather than sitting in a Row, it reads
                // as weight on one side of a capsule the whole header is
                // balanced around. The owner's word for the result was that it
                // disturbed the geometry of the dashboard, and he is right.
                // The inbox is reached from a cockpit tile instead.
                Center(child: _HijriPill(hijri: hijri)),
                const SizedBox(height: spaceStandard),
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: Text(
                      'بِسْمِ ٱللَّٰهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                      style: AppTextStyles.bismillah,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                    ),
                  ),
                ),

                const SizedBox(height: spaceLarge),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Row(
                    children: [
                      // Leading, not trailing: a face belongs beside the name
                      // it names. `trailing` is the role's headline figure and
                      // putting both on the right would make them compete.
                      if (showAvatar) ...[
                        GestureDetector(
                          onTap: onAvatarTap,
                          child: Avatar(
                            url: avatarUrl,
                            name: name,
                            size: MedallionSize.medium,
                          ),
                        ),
                        const SizedBox(width: spaceMedium),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Assalamu Alaikum,',
                                style: AppTextStyles.heroGreeting),
                            const SizedBox(height: spaceMicro),
                            // 26a0Fe0f THE INSIGNIA SITS BESIDE THE NAME, NOT ON A
                            // FACE. The Nazim's header deliberately shows no
                            // avatar — "a command surface does not need their
                            // own face on it" — so there is nothing here to
                            // notch. Beside the name is where the owner asked
                            // for it and, on this screen, the only place it
                            // can be.
                            //
                            // `Flexible`, so a long name ellipsizes and the
                            // shield keeps its size rather than the row
                            // overflowing.
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    style: AppTextStyles.heroName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (profileId != null) ...[
                                  const SizedBox(width: spaceSmall),
                                  NazimNameMark(
                                    profileId: profileId!,
                                    fontSize:
                                        AppTextStyles.heroName.fontSize!,
                                  ),
                                ],
                              ],
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: spaceMicro),
                              Text(
                                subtitle!,
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: context.onHeaderSoft),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (trailing != null) trailing!,
                    ],
                  ),
                ),
                const SizedBox(height: spaceLarge),
                _PrayerStrip(slots: slots, current: current?.prayer),
              ],
            ),
          ],
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 420.ms)
        .slideY(begin: -0.06, end: 0, curve: Curves.easeOutCubic);
  }
}

/// `14 Rabi al-Thani 1446 AH`, in a frosted capsule.
class _HijriPill extends StatelessWidget {
  final HijriCalendar hijri;

  const _HijriPill({required this.hijri});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceMedium, vertical: spaceSmall - 2),
        decoration: BoxDecoration(
          color: context.onHeader.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(radiusPill),
          border: Border.all(color: context.onHeader.withValues(alpha: 0.18)),
        ),
        child: Text(
          '${hijri.hDay} ${hijri.longMonthName} ${hijri.hYear} AH',
          style: AppTextStyles.hijriPill,
        ),
      );
}

/// Today's five prayers, the current one lit.
///
/// Horizontally scrollable rather than five squeezed columns: on a 320pt phone
/// five equal columns clip `Maghrib` to `Magh…`, and a prayer name is not
/// something to abbreviate.
class _PrayerStrip extends StatelessWidget {
  final List<PrayerSlot> slots;
  final Prayer? current;

  const _PrayerStrip({required this.slots, this.current});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat.jm();

    return SizedBox(
      height: 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
        itemCount: slots.length,
        separatorBuilder: (_, __) => const SizedBox(width: spaceSmall),
        itemBuilder: (_, i) {
          final slot = slots[i];
          final isNow = slot.prayer == current;

          return AnimatedContainer(
            duration: 240.ms,
            padding: const EdgeInsets.symmetric(
                horizontal: spaceStandard, vertical: spaceSmall),
            decoration: BoxDecoration(
              color: isNow
                  ? context.highlight.withValues(alpha: 0.22)
                  : context.onHeader.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(radiusSmall + 4),
              border: Border.all(
                color: isNow
                    ? context.highlight.withValues(alpha: 0.55)
                    : context.onHeader.withValues(alpha: 0.10),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.name,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: isNow ? context.highlight : context.onHeaderSoft,
                    fontWeight: isNow ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  fmt.format(atPrayerZone(slot.time)),
                  style: AppTextStyles.labelLarge.copyWith(color: context.onHeader),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
