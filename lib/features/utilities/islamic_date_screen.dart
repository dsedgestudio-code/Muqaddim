import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/day_notes.dart';
import '../../core/islamic_calendar.dart';
import '../../core/plural.dart';
import '../../widgets/app_card.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/geometric_pattern_overlay.dart';

/// Today's Hijri date, and the month around it.
///
/// ⚠️ OFFLINE (rule 14). `hijri` is a lookup over the Umm al-Qura tables — no
/// network call, and no permission either, which makes this the one utility
/// that can never fail to load.
class IslamicDateScreen extends StatefulWidget {
  const IslamicDateScreen({super.key});

  @override
  State<IslamicDateScreen> createState() => _IslamicDateScreenState();
}

class _IslamicDateScreenState extends State<IslamicDateScreen> {
  final _today = HijriCalendar.now();
  late int _year = _today.hYear;
  late int _month = _today.hMonth;

  /// The Eid greeting shows once a day, so the gate is decided on first build
  /// and not re-read — otherwise a rebuild mid-fade would re-arm it.
  late final bool _showGreeting = _claimGreetingForToday();

  /// True at most once per calendar day.
  ///
  /// The spec asks for the greeting on first open of the day; without a stored
  /// marker it would replay on every visit and become something to dismiss
  /// rather than something to enjoy.
  bool _claimGreetingForToday() {
    if (seasonToday().isEid == false) return false;

    final box = Hive.box('settings');
    final today = DateTime.now().toIso8601String().split('T').first;
    if (box.get('eid_greeting_shown') == today) return false;

    box.put('eid_greeting_shown', today);
    return true;
  }

  /// Tap a day to write a line against it; tap it again to change or clear it.
  ///
  /// The owner's ask, 2026-09-13. Deliberately the smallest version of the
  /// idea: one line of text, on this device, private — see [DayNotes] for what
  /// that costs and when it should become a table instead.
  Future<void> _editNote(int day) async {
    final existing = DayNotes.read(_year, _month, day) ?? '';
    final cal = HijriCalendar()
      ..hYear = _year
      ..hMonth = _month
      ..hDay = day;

    final result = await showDayNoteSheet(
      context: context,
      title: '$day ${cal.getLongMonthName()} $_year AH',
      // The grid marks an observance but cannot name it — a 34px circle has
      // no room for "Day of Arafah". Opening the day is where the name lives,
      // which also means the mark is never a symbol somebody has to guess at.
      occasion: hijriDayMarks(_year, _month)[day],
      initial: existing,
    );
    if (result == null) return; // cancelled — leave whatever was there

    await DayNotes.write(_year, _month, day, result);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final season = seasonToday();
    final gregorianToday = DateTime.now();
    final cells = hijriMonthGrid(_year, _month);
    final monthCal = HijriCalendar()
      ..hYear = _year
      ..hMonth = _month
      ..hDay = 1;

    return Scaffold(
      appBar: const AppHeader(title: 'Islamic Date'),
      body: Stack(
        children: [
          // ⚠️ THE PAGE-WIDE PATTERN IS GONE, AND IT WAS THE WHOLE PROBLEM.
          //
          // This screen drew `GeometricPatternOverlay` at **0.22** across the
          // entire background, behind the calendar. Every other screen in the
          // app draws it at 0.06–0.08 and always on a HERO SURFACE — login,
          // splash, onboarding, the role placeholder — and `dashboard_header`
          // states the rule in its own comment: "Rule 7: 8% on hero surfaces.
          // Any louder and the numbers on top of it stop being the thing you
          // read first."
          //
          // Three times the app's next-loudest, under a grid of numbers, is
          // exactly that failure. The owner's report — "it's different from the
          // rest of the screens and is dogshit" — was this one value. Worse, it
          // destroyed a real signal: the Friday rings in the grid below became
          // indistinguishable from the wallpaper's own stars, so a deliberate
          // mark read as decoration.
          //
          // The pattern now lives only where it does everywhere else: inside
          // the hero card, at 8%.
          ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              _TodayCard(today: _today, gregorian: gregorianToday, season: season),
              const SizedBox(height: spaceLarge),

              // The month, on a surface of its own. It used to float directly
              // on the page — no card, no border, nothing — which no other
              // list in this app does, and which is the second half of why it
              // read as a screen from somewhere else.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                child: Container(
                  decoration: BoxDecoration(
                    color: context.cardSurface,
                    borderRadius: BorderRadius.circular(radiusCard),
                    border: Border.all(color: context.hairline),
                    boxShadow: context.isDark ? null : shadowCard,
                  ),
                  padding: const EdgeInsets.fromLTRB(
                      spaceSmall, spaceStandard, spaceSmall, spaceStandard),
                  child: Column(
                    children: [
                      _MonthHeader(
                        label: '${monthCal.getLongMonthName()} $_year AH',
                        arabic: hijriMonthArabic[_month] ?? '',
                        onPrevious: () => setState(() {
                          final (y, m) = previousHijriMonth(_year, _month);
                          _year = y;
                          _month = m;
                        }),
                        onNext: () => setState(() {
                          final (y, m) = nextHijriMonth(_year, _month);
                          _year = y;
                          _month = m;
                        }),
                      ),
                      _MonthGrid(
                        cells: cells,
                        year: _year,
                        month: _month,
                        todayHijriDay:
                            (_year == _today.hYear && _month == _today.hMonth)
                                ? _today.hDay
                                : null,
                        onDayTap: _editNote,
                        marks: hijriDayMarks(_year, _month),
                      ),
                      const SizedBox(height: spaceSmall),
                      const _GridLegend(),
                    ],
                  ),
                ),
              ),

              // What used to be a third of a screen of wallpaper.
              const SizedBox(height: spaceLarge),
              _Upcoming(from: gregorianToday),
            ],
          ),

          // Eid only. Ramadan lasts a month and gets the card treatment above;
          // a full-screen overlay every day for thirty days would be an
          // obstacle, not a greeting.
          if (_showGreeting)
            Positioned.fill(child: _EidGreeting(season: season)),
        ],
      ),
    );
  }
}

/// The large date, with Ramadan and Eid changing its colour and its icon.
class _TodayCard extends StatelessWidget {
  final HijriCalendar today;
  final DateTime gregorian;
  final IslamicSeason season;

  const _TodayCard({
    required this.today,
    required this.gregorian,
    required this.season,
  });

  @override
  Widget build(BuildContext context) {
    final special = season != IslamicSeason.none;

    return Container(
      margin: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, 0),
      decoration: BoxDecoration(
        // ⚠️ THE GRADIENT, NOT A FLAT `colorNavy`. Two reasons, and the second
        // only appeared with the Midnight Blue rebuild:
        //
        //  * it matches the prayer screen's banner, so the two utility screens
        //    read as one place rather than two;
        //  * flat `colorNavy` (#03045E) against the new dark ground (#02060E)
        //    is a card you cannot see the edge of. `headerGradient` is
        //    theme-aware and resolves correctly in both.
        gradient: context.headerGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: shadowCard,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              // 8%, the figure every other hero surface in the app uses. It
              // was 0.22 here, on a card whose entire job is to be read.
              child: const GeometricPatternOverlay(
                opacity: 0.08,
                variant: PatternVariant.hero,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(spaceLarge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (special) ...[
                  Row(
                    children: [
                      Icon(
                        season == IslamicSeason.ramadan
                            ? Icons.nightlight_round
                            : Icons.celebration_outlined,
                        color: context.accentSoft,
                        size: 18,
                      ),
                      const SizedBox(width: spaceSmall),
                      Text(season.greeting,
                          style: AppTextStyles.labelLarge
                              .copyWith(color: context.accentSoft)),
                    ],
                  ),
                  const SizedBox(height: spaceMedium),
                ],
                // ⚠️ EXPLICIT WHITE. `AppTextStyles.displayLarge` carries
                // `color: colorTextPrimary`, which IS `colorNavy` — the exact
                // colour this card was painted. The largest element on the
                // Islamic date screen was navy on navy: a 1:1 contrast ratio,
                // invisible, and it read as a layout bug rather than a colour
                // one because the number simply was not there.
                Text('${today.hDay}',
                    style:
                        AppTextStyles.displayLarge.copyWith(color: colorWhite)),
                Text(
                  today.getLongMonthName(),
                  // context.accentSoft, not colorAccentLight: this label sits on
                  // the hero gradient, which is navy-to-blue eleven months of
                  // the year and navy-to-terracotta in Ramadan. Ice blue on
                  // terracotta was the first thing the Ramadan render showed.
                  style: AppTextStyles.headlineLarge
                      .copyWith(color: context.accentSoft),
                ),
                Text(
                  hijriMonthArabic[today.hMonth] ?? '',
                  // The Arabic name is the month's own name, so it is set
                  // right-to-left rather than dropped into a left-to-right run.
                  textDirection: TextDirection.rtl,
                  style: AppTextStyles.headlineMedium
                      .copyWith(color: colorWhite),
                ),
                const SizedBox(height: spaceSmall),
                Text('${today.hYear} AH',
                    style:
                        AppTextStyles.bodyLarge.copyWith(color: colorWhite)),

                // ⚠️ THE GREGORIAN DATE IS HALF OF WHAT THIS SCREEN IS FOR,
                // AND IT WAS THE SMALLEST TEXT ON THE CARD. It sat in
                // `labelSmall` under a larger "1448 AH" — but for most people
                // opening this, the Gregorian date is the one they already
                // know and the Hijri is the answer. A conversion where the
                // thing you are converting FROM is set in the quietest style
                // on the card reads as an afterthought.
                //
                // It now sits under a rule, at body weight, in white: clearly
                // the second line of the pair rather than a footnote to it.
                const SizedBox(height: spaceStandard),
                Divider(
                  color: colorWhite.withValues(alpha: 0.22),
                  height: 1,
                ),
                const SizedBox(height: spaceStandard),
                Text(
                  DateFormat('EEEE, d MMMM y').format(gregorian),
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: colorWhite,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final String label;
  final String arabic;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _MonthHeader({
    required this.label,
    required this.arabic,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: spaceSmall),
        child: Row(
          children: [
            IconButton(
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous month',
            ),
            Expanded(
              child: Column(
                children: [
                  Text(label,
                      style: AppTextStyles.headlineMedium
                          .copyWith(color: context.textPrimary)),
                  Text(arabic,
                      textDirection: TextDirection.rtl,
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                ],
              ),
            ),
            IconButton(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Next month',
            ),
          ],
        ),
      );
}

class _MonthGrid extends StatelessWidget {
  final List<HijriCell> cells;

  /// Highlighted when the grid is showing the current Hijri month.
  final int? todayHijriDay;

  /// Which month is on screen — needed to look a day's note up, since the
  /// cells carry only the day number.
  final int year;
  final int month;

  final ValueChanged<int> onDayTap;

  /// Day number to observance name, for the month on screen. See
  /// `hijriDayMarks` for why this is drawn quietly.
  final Map<int, String> marks;

  const _MonthGrid({
    required this.cells,
    required this.todayHijriDay,
    required this.year,
    required this.month,
    required this.onDayTap,
    required this.marks,
  });

  /// Monday-first, matching `DateTime.weekday` and the grid offset in
  /// [hijriMonthGrid].
  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
        child: Column(
          children: [
            Row(
              children: [
                for (final d in _weekdays)
                  Expanded(
                    child: Center(
                      child: Text(d, style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: spaceSmall),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 1,
              ),
              itemCount: cells.length,
              itemBuilder: (_, i) {
                final cell = cells[i];
                if (cell.day == null) return const SizedBox.shrink();

                final day = cell.day!;
                final isToday = day == todayHijriDay;
                // A Friday deserves marking; it is the congregational day.
                final isFriday = cell.gregorian?.weekday == DateTime.friday;
                final noted = DayNotes.hasNote(year, month, day);

                return Center(
                  child: InkWell(
                    onTap: () => onDayTap(day),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 40,
                      height: 40,
                      // ⚠️ A SOFT WASH, AND DELIBERATELY THE QUIETEST MARK ON
                      // THE GRID — the owner's word was "low confidence".
                      // These dates come from the Umm al-Qura tables while
                      // Pakistan follows local sighting, so an observance can
                      // land a day off the one actually kept. The strong
                      // treatments stay reserved for what the device knows for
                      // certain: which day is today, and which day is a
                      // Friday. A square rather than a circle, so it cannot be
                      // mistaken for either of those.
                      decoration: marks.containsKey(day)
                          ? BoxDecoration(
                              color: context.accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            )
                          : null,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isToday ? context.accent : null,
                              shape: BoxShape.circle,
                              border: isFriday && !isToday
                                  ? Border.all(color: context.accentSoft)
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '$day',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: isToday
                                    ? colorWhite
                                    : Theme.of(context).colorScheme.onSurface,
                                fontWeight: isToday ? FontWeight.w600 : null,
                              ),
                            ),
                          ),

                          // A day carrying a note wears a dot under its
                          // number. Not a tint or a second ring: today is
                          // already a fill and Friday is already a ring, and a
                          // third circular treatment in the same 34px would be
                          // three things competing to mean something.
                          if (noted)
                            Positioned(
                              bottom: 1,
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      isToday ? colorWhite : context.accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
}

/// Fades in, holds for two seconds, fades out. No button — the spec is
/// explicit that it should not need dismissing.
class _EidGreeting extends StatefulWidget {
  final IslamicSeason season;

  const _EidGreeting({required this.season});

  @override
  State<_EidGreeting> createState() => _EidGreetingState();
}

class _EidGreetingState extends State<_EidGreeting> {
  double _opacity = 0;

  @override
  void initState() {
    super.initState();
    // Fade in on the frame after mount — starting at 1 would skip the fade.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _opacity = 1);
    });
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        // Never blocks a tap: the greeting is decoration over a working screen,
        // and two seconds of a dead calendar would feel like a freeze.
        child: AnimatedOpacity(
          opacity: _opacity,
          duration: const Duration(milliseconds: 600),
          onEnd: () {
            if (!mounted || _opacity == 0) return;
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) setState(() => _opacity = 0);
            });
          },
          child: ColoredBox(
            color: colorNavy.withValues(alpha: 0.92),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.celebration,
                      size: 72, color: colorAccentLight),
                  const SizedBox(height: spaceLarge),
                  Text(widget.season.greeting,
                      style: AppTextStyles.displayLarge),
                  const SizedBox(height: spaceSmall),
                  Text(widget.season.subtitle,
                      style: AppTextStyles.bodyLarge
                          .copyWith(color: colorAccentLight)),
                ],
              ),
            ),
          ),
        ),
      );
}

/// What the two marks in the grid mean.
///
/// ⚠️ THE GRID HAD THREE SIGNALS AND EXPLAINED NONE OF THEM. A filled circle
/// is today, an outline is a Friday, a dot is a note — and at the old pattern
/// opacity the outline was indistinguishable from the wallpaper's own stars,
/// so the one mark that carried meaning read as decoration. The ground is
/// fixed; this says what is left, once, quietly.
class _GridLegend extends StatelessWidget {
  const _GridLegend();

  @override
  Widget build(BuildContext context) {
    final style =
        AppTextStyles.labelSmall.copyWith(color: context.textSecondary);

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: spaceMedium,
      runSpacing: spaceSmall,
      children: [
        _key(const _Ring(filled: true), 'Today', style),
        _key(const _Ring(filled: false), 'Friday', style),
        _key(
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: context.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          'Observance',
          style,
        ),
        _key(
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: context.accent),
          ),
          'Has a note',
          style,
        ),
      ],
    );
  }

  Widget _key(Widget mark, String label, TextStyle style) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          const SizedBox(width: 5),
          Text(label, style: style),
        ],
      );
}

class _Ring extends StatelessWidget {
  final bool filled;
  const _Ring({required this.filled});

  @override
  Widget build(BuildContext context) => Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? context.accent : null,
          border: filled ? null : Border.all(color: context.accentSoft),
        ),
      );
}

/// What is coming, and how far away it is.
///
/// ⚠️ THIS IS WHAT REPLACED A THIRD OF A SCREEN OF WALLPAPER. The month grid
/// ended at 30 and the page simply carried on with pattern and nothing else —
/// a screen you open once. Six observances, the next four of them, dated in
/// both calendars.
///
/// The list itself is in `core/islamic_calendar.dart` with its own tests,
/// including the reason it looks into the next Hijri year: asking only the
/// current one empties this section exactly when somebody most wants it.
class _Upcoming extends StatelessWidget {
  final DateTime from;

  const _Upcoming({required this.from});

  @override
  Widget build(BuildContext context) {
    final list = upcomingOccasions(from);
    if (list.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Coming up'),
        for (final u in list)
          AppCard(
            title: u.occasion.name,
            subtitle: DateFormat('EEEE, d MMMM y').format(u.gregorian),
            leading: Text(
              u.occasion.arabic,
              textDirection: TextDirection.rtl,
              style: AppTextStyles.bodyLarge.copyWith(color: context.accent),
            ),
            trailingText: _away(u.daysAway),
          ),
      ],
    );
  }

  /// "Today", "Tomorrow", "in 9 days". Plain words for the near ones, because
  /// "in 0 days" is how a machine says today.
  static String _away(int days) => switch (days) {
        0 => 'Today',
        1 => 'Tomorrow',
        _ => 'in ${plural(days, 'day')}',
      };
}

/// One line against one Hijri day.
///
/// Returns the text to save — **empty means clear it** — or null when the
/// reader backed out without deciding. That is the difference from
/// `showRenameSheet`, which folds "cleared" and "cancelled" into the same null
/// because a name may not be blank. A note may: erasing one is how you delete
/// it, and it must not be mistaken for changing your mind.
Future<String?> showDayNoteSheet({
  required BuildContext context,
  required String title,
  required String initial,
  String? occasion,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _DayNoteSheet(title: title, initial: initial, occasion: occasion),
    );

class _DayNoteSheet extends StatefulWidget {
  final String title;
  final String initial;

  /// The observance on this day, if any. The grid can only wash the cell;
  /// this is where it gets a name.
  final String? occasion;

  const _DayNoteSheet({
    required this.title,
    required this.initial,
    this.occasion,
  });

  @override
  State<_DayNoteSheet> createState() => _DayNoteSheetState();
}

class _DayNoteSheetState extends State<_DayNoteSheet> {
  /// ⚠️ OWNED BY THE STATE, NOT BY THE CALLING FUNCTION — the lesson
  /// `rename_sheet.dart` records: `showModalBottomSheet`'s future resolves the
  /// moment the pop STARTS, while the field is still rebuilding, so a
  /// controller disposed beside the `await` throws on every save.
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(
          left: spaceScreen,
          right: spaceScreen,
          top: spaceLarge,
          // Above the keyboard, not behind it.
          bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title,
                style: AppTextStyles.headlineMedium
                    .copyWith(color: context.textPrimary)),
            if (widget.occasion != null) ...[
              const SizedBox(height: 2),
              Text(widget.occasion!,
                  style:
                      AppTextStyles.labelLarge.copyWith(color: context.accent)),
            ],
            const SizedBox(height: spaceStandard),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 120,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'Circle meeting after Maghrib',
              ),
              onSubmitted: (v) => Navigator.of(context).pop(v),
            ),
            const SizedBox(height: spaceSmall),
            Row(
              children: [
                // Only offered when there is something to clear — a delete
                // button on an empty field is a control that cannot do
                // anything.
                if (widget.initial.trim().isNotEmpty)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(''),
                    child: const Text('Clear',
                        style: TextStyle(color: colorRed)),
                  ),
                const Spacer(),
                Expanded(
                  child: PrimaryButton(
                    label: 'Save',
                    onPressed: () =>
                        Navigator.of(context).pop(_controller.text),
                  ),
                ),
              ],
            ),
            // The private-by-design note, said once where it matters. See
            // `DayNotes` for why this is not a table.
            const SizedBox(height: spaceSmall),
            Text(
              'Only you can see this, and only on this phone.',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary),
            ),
          ],
        ),
      );
}
