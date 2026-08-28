import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/csv_export.dart';
import '../../providers/collection_provider.dart';
import '../../widgets/month_chips.dart';

/// The Collection tab's CSV exports — the Finance spec names four of them and
/// none existed.
///
/// One file, four row-builders, because the four sub-tabs share a scope
/// selector and a share sheet and differ only in their columns. Splitting them
/// across four tab files would put the same twelve lines in four places.
///
/// ⚠️ SCOPED, NOT COMPLETE. Aanat and Fund export the SELECTED MONTH; Zaati
/// exports the selected YEAR, because its provider already loads a year grid.
/// The spec's Aanat table lists "Jan–Dec" columns, which would need twelve
/// round trips against a per-month provider — a year sheet is worth having, but
/// it belongs behind a deliberate "export year" action rather than making the
/// ordinary button twelve times slower. The filename always carries the period
/// so a reader knows what they are holding.
class CollectionCsv {
  const CollectionCsv._();

  /// Aanat for one month: who was asked, what came in, and from which circle.
  ///
  /// Every ACTIVE Muawein appears, including those who have not paid — a
  /// collection sheet that lists only the payers cannot be used to chase the
  /// people who have not, which is the actual job.
  static Future<bool> aanat(WidgetRef ref, int year, int month) async {
    final people = (ref.read(muawineenProvider).valueOrNull ?? const [])
        .where((m) => m.collectsAanat)
        .toList()
      ..sort((a, b) => a.circleName.compareTo(b.circleName));

    final entries =
        ref.read(aanatForMonthProvider(year, month)).valueOrNull ?? const {};

    return exportCsv(
      fileName: csvFileName('aanat-$year-${_two(month)}'),
      rows: [
        ['Circle', 'Muawein', 'Month', 'Amount', 'Collected on', 'Notes'],
        for (final m in people)
          [
            m.circleName,
            m.name,
            '${MonthChips.nameOf(month)} $year',
            entries[m.id]?.amount ?? 0,
            csvDate(entries[m.id]?.collectedOn),
            entries[m.id]?.notes ?? '',
          ],
      ],
      shareText: 'Aanat — ${MonthChips.nameOf(month)} $year',
    );
  }

  /// Fund for one month, in the spec's column order.
  static Future<bool> fund(WidgetRef ref, int year, int month) async {
    final entries =
        ref.read(fundForMonthProvider(year, month)).valueOrNull ?? const [];

    return exportCsv(
      fileName: csvFileName('fund-$year-${_two(month)}'),
      rows: [
        ['Donor', 'Month', 'Amount', 'Description', 'Date', 'Notes'],
        for (final e in entries)
          [
            e.donorName,
            '${MonthChips.nameOf(e.month)} ${e.year}',
            e.amount,
            e.description ?? '',
            csvDate(e.collectedOn),
            e.notes ?? '',
          ],
      ],
      shareText: 'Fund — ${MonthChips.nameOf(month)} $year',
    );
  }

  /// Zaati Aanat for a whole year: Member, Type, Jan–Dec, Total — exactly the
  /// spec's shape, and cheap because `zaatiForYear` already holds the grid.
  static Future<bool> zaati(WidgetRef ref, int year) async {
    final members = (ref.read(financeMembersProvider).valueOrNull ?? const [])
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    final grid = ref.read(zaatiForYearProvider(year)).valueOrNull ?? const {};

    return exportCsv(
      fileName: csvFileName('zaati-aanat-$year'),
      rows: [
        [
          'Member',
          'Type',
          for (var m = 1; m <= 12; m++) MonthChips.nameOf(m),
          'Total',
        ],
        for (final member in members)
          () {
            final months = grid[member.id] ?? const <int, double>{};
            return [
              member.name,
              member.isRufaqa ? 'Rufaqa' : 'Karkunan',
              for (var m = 1; m <= 12; m++) months[m] ?? 0,
              months.values.fold<double>(0, (t, v) => t + v),
            ];
          }(),
      ],
      shareText: 'Zaati Aanat — $year',
    );
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
