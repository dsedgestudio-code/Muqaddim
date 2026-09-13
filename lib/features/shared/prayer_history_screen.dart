import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../providers/prayer_log_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';

/// One person's prayers, a month at a time.
///
/// The design is the owner's reference: a row per day, a cell per prayer,
/// colour-coded, with a month and year picker above it.
///
/// ⚠️ FOUR STATES, AND THE FOURTH IS THE ABSENCE OF A ROW.
///
///   grey   — not prayed, or not logged
///   yellow — prayed alone
///   blue   — prayed in congregation
///   red    — qaza, made up late
///
/// Only yellow and blue score. Red is a record, not a credit — see
/// `member_scores()` in patch 166, which counts exactly those two modes.
///
/// ⚠️ WHO CAN OPEN THIS IS DECIDED IN THE DATABASE, NOT HERE. `prayer_month()`
/// admits the person himself, the In-Charge of the circle he is in, and his
/// halqa's Nazim, and raises 42501 for anybody else. This screen renders
/// whatever it is given and would show an error state rather than somebody
/// else's month — a client-side check would be the second wall, never the
/// first.
class PrayerHistoryScreen extends ConsumerStatefulWidget {
  final String profileId;

  /// Whose record this is, for the header. Null when it is the reader's own.
  final String? personName;

  const PrayerHistoryScreen({
    required this.profileId,
    this.personName,
    super.key,
  });

  @override
  ConsumerState<PrayerHistoryScreen> createState() =>
      _PrayerHistoryScreenState();
}

class _PrayerHistoryScreenState extends ConsumerState<PrayerHistoryScreen> {
  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;

  static const _prayers = <String, String>{
    'fajr': 'Fajr',
    'dhuhr': 'Dhuhr',
    'asr': 'Asr',
    'maghrib': 'Maghrib',
    'isha': 'Isha',
  };

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(prayerMonthProvider(
      profileId: widget.profileId,
      year: _year,
      month: _month,
    ));

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        title: widget.personName ?? 'Namaz history',
        subtitle: widget.personName == null
            ? 'Your monthly record.'
            : 'Monthly Namaz record.',
      ),
      body: Column(
        children: [
          _picker(context),
          const _Legend(),
          Expanded(
            child: month.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                  e,
                  () => ref.invalidate(prayerMonthProvider(
                        profileId: widget.profileId,
                        year: _year,
                        month: _month,
                      ))),
              data: (days) => _grid(context, days),
            ),
          ),
        ],
      ),
    );
  }

  Widget _picker(BuildContext context) {
    // Five years back is enough for a record nobody can write into more than a
    // day late, and it stops the list becoming a scroll of its own.
    final thisYear = DateTime.now().year;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, spaceSmall),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: _month,
              decoration: const InputDecoration(labelText: 'Month'),
              items: [
                for (var m = 1; m <= 12; m++)
                  DropdownMenuItem(value: m, child: Text(_months[m - 1])),
              ],
              onChanged: (v) => setState(() => _month = v ?? _month),
            ),
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: _year,
              decoration: const InputDecoration(labelText: 'Year'),
              items: [
                for (var y = thisYear - 5; y <= thisYear; y++)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (v) => setState(() => _year = v ?? _year),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, Map<DateTime, Map<String, PrayerMode>> days) {
    final total = DateUtils.getDaysInMonth(_year, _month);
    final today = DateTime.now();

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: spaceXL),
      itemCount: total,
      itemBuilder: (_, i) {
        final date = DateTime(_year, _month, i + 1);
        // ⚠️ A DAY THAT HAS NOT HAPPENED IS NOT A DAY SOMEBODY MISSED. Without
        // this the rest of the month renders as a wall of grey, which reads as
        // a record of failure rather than as a month still being lived.
        final future = date.isAfter(DateTime(today.year, today.month, today.day));
        final logged = days[date] ?? const {};

        return Container(
          color: i.isEven ? context.insetSurface.withValues(alpha: 0.5) : null,
          padding: const EdgeInsets.symmetric(
              horizontal: spaceScreen, vertical: spaceSmall),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Text('${i + 1} ${_months[_month - 1].substring(0, 3)}',
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
              for (final e in _prayers.entries)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _Cell(
                      label: e.value,
                      mode: logged[e.key],
                      future: future,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  final String label;
  final PrayerMode? mode;
  final bool future;

  const _Cell({required this.label, this.mode, required this.future});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (mode) {
      PrayerMode.congregation => (context.accent, context.onHeader),
      PrayerMode.individual => (colorWarning, context.textPrimary),
      PrayerMode.qaza => (colorRed, context.onHeader),
      // Grey, and paler still for a day that has not arrived.
      null => (
          future ? context.divider.withValues(alpha: 0.4) : context.divider,
          context.textMuted
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(spaceMicro),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: fg, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Without this the colours are a private language. Four states is one more
/// than anybody guesses from looking.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                  color: c, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: spaceMicro),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, 0, spaceScreen, spaceSmall),
      child: Wrap(
        spacing: spaceStandard,
        runSpacing: spaceMicro,
        children: [
          dot(context.accent, 'In congregation'),
          dot(colorWarning, 'Alone'),
          dot(colorRed, 'Qaza'),
          dot(context.divider, 'Not prayed'),
        ],
      ),
    );
  }
}
