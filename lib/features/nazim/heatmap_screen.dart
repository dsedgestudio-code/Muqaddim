import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/program.dart';
import '../../providers/programs_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// Calendar heatmap of program activity across the organisation.
///
/// Density reads at a glance: a pale month means the org went quiet, a dark
/// cluster means a busy week. Tapping a day lists what was logged.
class HeatmapScreen extends ConsumerStatefulWidget {
  const HeatmapScreen({super.key});

  @override
  ConsumerState<HeatmapScreen> createState() => _HeatmapScreenState();
}

class _HeatmapScreenState extends ConsumerState<HeatmapScreen> {
  late DateTime _month;
  String? _scope; // null = all, 'circle', 'pocket'
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final byDayAsync = ref.watch(programsByDayProvider(scope: _scope));

    return Scaffold(
      appBar: const AppHeader(title: 'Activity'),
      body: byDayAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(programsByDayProvider(scope: _scope))),
        data: (byDay) {
          final selectedPrograms =
              _selected == null ? const <Program>[] : (byDay[_selected] ?? const []);

          return ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              // ── Scope filter ───────────────────────────────────────────
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  children: [
                    for (final (label, value) in const [
                      ('All', null),
                      ('Circles', 'circle'),
                      ('Pockets', 'pocket'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: spaceSmall),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _scope == value,
                          onSelected: (_) => setState(() {
                            _scope = value;
                            _selected = null;
                          }),
                        ),
                      ),
                  ],
                ),
              ),

              // ── Month navigation ───────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => setState(() {
                        _month = DateTime(_month.year, _month.month - 1);
                        _selected = null;
                      }),
                    ),
                    Expanded(
                      child: Text(
                        '${_monthName(_month.month)} ${_month.year}',
                        style: AppTextStyles.headlineMedium.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      // Never navigate past the current month — there is
                      // nothing to show and it invites confusion.
                      onPressed: _isCurrentMonth
                          ? null
                          : () => setState(() {
                                _month = DateTime(_month.year, _month.month + 1);
                                _selected = null;
                              }),
                    ),
                  ],
                ),
              ),

              _MonthGrid(
                month: _month,
                byDay: byDay,
                selected: _selected,
                onSelect: (d) => setState(
                    () => _selected = _selected == d ? null : d),
              ),

              const _Legend(),

              // ── Selected day ───────────────────────────────────────────
              if (_selected != null) ...[
                SectionHeader(
                  title:
                      '${_selected!.day} ${_monthName(_selected!.month)}  ·  '
                      '${selectedPrograms.length} program'
                      '${selectedPrograms.length == 1 ? '' : 's'}',
                ),
                if (selectedPrograms.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: Text('Nothing was logged on this day.',
                        style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                  )
                else
                  for (final p in selectedPrograms)
                    AppCard(
                      title: p.name,
                      subtitle: '${p.isCircleProgram ? 'Circle' : 'Pocket'}'
                          '  ·  logged by ${p.loggedByName}',
                      trailingText: '${p.attendance}',
                    ),
              ],
            ],
          );
        },
      ),
    );
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  static String _monthName(int m) => const [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December',
      ][m - 1];
}

/// One month of day cells, laid out Mon–Sun.
class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final Map<DateTime, List<Program>> byDay;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;

  const _MonthGrid({
    required this.month,
    required this.byDay,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // DateTime.weekday is 1=Mon..7=Sun, so this is already Monday-first.
    final leadingBlanks = DateTime(month.year, month.month, 1).weekday - 1;
    final today = DateTime.now();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      child: Column(
        children: [
          Row(
            children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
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
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
              childAspectRatio: 1,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (_, i) {
              if (i < leadingBlanks) return const SizedBox.shrink();

              final day = DateTime(month.year, month.month, i - leadingBlanks + 1);
              final count = byDay[day]?.length ?? 0;
              final isToday = day.year == today.year &&
                  day.month == today.month &&
                  day.day == today.day;
              final isSelected = selected == day;

              return _DayCell(
                day: day.day,
                count: count,
                isToday: isToday,
                isSelected: isSelected,
                onTap: () => onSelect(day),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final int day;
  final int count;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  const _DayCell({
    required this.day,
    required this.count,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  /// 0 programs is the surface colour; 5+ saturates at navy.
  static Color fillFor(int count, BuildContext context) {
    if (count <= 0) return Theme.of(context).colorScheme.surface;
    final t = (count / 5).clamp(0.0, 1.0);
    return Color.lerp(context.pillTint, context.deep, t)!;
  }

  @override
  Widget build(BuildContext context) {
    final fill = fillFor(count, context);
    // Past the midpoint the fill is dark enough that navy text disappears.
    final onFill = count >= 3 ? context.onHeader : context.textPrimary;

    return Semantics(
      label: '$day: $count program${count == 1 ? '' : 's'}',
      button: true,
      selected: isSelected,
      child: Material(
        color: fill,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected
                    ? context.highlight
                    : isToday
                        ? context.accent
                        : Theme.of(context).dividerColor,
                width: isSelected || isToday ? 2 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              '$day',
              style: AppTextStyles.labelSmall.copyWith(
                color: count > 0 ? onFill : context.textSecondary,
                fontWeight: isToday ? FontWeight.w700 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceLarge, spaceScreen, spaceSmall),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text('Less', style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
          const SizedBox(width: spaceSmall),
          for (final c in const [0, 1, 2, 3, 5])
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: _DayCell.fillFor(c, context),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
              ),
            ),
          const SizedBox(width: spaceMicro),
          Text('More', style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
        ],
      ),
    );
  }
}
