import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Jan–Dec as a scrolling chip row.
///
/// Shared by the Aanat and Fund tabs, and by anything else that files entries
/// by month. Kept in one place so the two tabs cannot end up numbering months
/// differently — an off-by-one here files December's money in November.
///
/// [selected] and the callback are 1-based, matching the `month` column's
/// `CHECK (month BETWEEN 1 AND 12)`. Dart's own month numbering is 1-based too,
/// so nothing here converts.
class MonthChips extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelected;

  /// Months with nothing recorded are still selectable — you have to open an
  /// empty month to fill it.
  final Set<int>? highlighted;

  const MonthChips({
    required this.selected,
    required this.onSelected,
    this.highlighted,
    super.key,
  });

  static const _names = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String nameOf(int month) => _names[(month - 1).clamp(0, 11)];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
        itemCount: 12,
        separatorBuilder: (_, __) => const SizedBox(width: spaceSmall),
        itemBuilder: (_, i) {
          final month = i + 1;
          final hasData = highlighted?.contains(month) ?? false;
          return ChoiceChip(
            label: Text(_names[i]),
            selected: month == selected,
            // A dot marks a month that already holds entries, so scanning for
            // "which months have I not done yet" does not mean tapping twelve.
            avatar: hasData && month != selected
                ? const Icon(Icons.circle, size: 8, color: colorAccent)
                : null,
            onSelected: (_) => onSelected(month),
          );
        },
      ),
    );
  }
}

/// A year stepper, for screens that show a whole year at once.
class YearStepper extends StatelessWidget {
  final int year;
  final ValueChanged<int> onChanged;

  const YearStepper({
    required this.year,
    required this.onChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // No upper bound beyond next year: books are kept for the current year and
    // corrected backwards, never forwards into a year that has not happened.
    final maxYear = DateTime.now().year + 1;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceSmall),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onChanged(year - 1),
            tooltip: 'Previous year',
          ),
          Expanded(
            child: Center(
              child: Text(
                '$year',
                style: AppTextStyles.headlineMedium.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: year >= maxYear ? null : () => onChanged(year + 1),
            tooltip: 'Next year',
          ),
        ],
      ),
    );
  }
}
