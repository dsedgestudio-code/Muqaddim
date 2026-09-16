import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../providers/audit_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/shimmer_list.dart';

/// The audit log. Nazim only — BUILD_16 §2.
///
/// ⚠️ THIS SCREEN WAS UNREACHABLE. It was written, complete, and registered on
/// no route and linked from nowhere. It now hangs off the Nazim's More tab,
/// which is where BUILD_16 puts it.
///
/// Read-only by design: there is no delete, and the RLS grants none either. An
/// audit trail somebody can edit is not an audit trail.
class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  /// Value → label. The value is one or more real `audit_log.action` strings
  /// joined with a comma, grouped the way a Nazim actually thinks about them.
  ///
  /// ⚠️ THESE USED TO BE 'role_change', 'expense' AND 'login' — none of which
  /// any trigger has EVER written to `action`. Every non-'all' chip matched
  /// nothing, always: not "no results yet", structurally empty forever. The
  /// real, complete set of values written across the SQL patches (grep
  /// `INSERT INTO audit_log` — `role_assigned`, `rank_changed`,
  /// `profile_deactivated`/`_reactivated`, `budget_set`,
  /// `budget_extension_approved`/`_rejected`, `month_closed`/`_reopened`,
  /// `yearly_rudad_acknowledged`, `monthly_rudad_swept`,
  /// `champion_title_conferred`) is eleven values, too many for one chip
  /// each — so related actions share a chip and `_fetch` below matches all of
  /// them.
  static const _filters = <String, String>{
    'all': 'All',
    'role_assigned,rank_changed': 'Roles & ranks',
    'profile_deactivated,profile_reactivated': 'Active status',
    'budget_set,budget_extension_approved,budget_extension_rejected':
        'Budgets',
    'month_closed,month_reopened': 'Month close',
    'yearly_rudad_acknowledged,monthly_rudad_swept': 'Rudad',
    'champion_title_conferred': 'Titles',
  };

  String _filter = 'all';
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final auditState = ref.watch(auditLogProvider(filter: _filter));
    final loaded = auditState.valueOrNull?.items ?? const [];

    return Scaffold(
      appBar: AppHeader(
        title: 'Audit log',
        actions: [
          CsvExportButton(
            isLoading: _exporting,
            hasData: loaded.isNotEmpty,
            onExport: _export,
          ),
        ],
      ),
      body: auditState.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
          e,
          () => ref.invalidate(auditLogProvider(filter: _filter)),
        ),
        data: (page) {
          // Precomputed once from the loaded page, not tracked across
          // `itemBuilder` calls — `PagedListView` sits on `ListView.builder`,
          // which builds only what is near the viewport and not necessarily
          // in list order, so "was the last row a different day" state kept
          // inside the builder could group a row under the wrong day on a
          // fast scroll or a jump.
          final dayBreaks = auditDayBreaks(page.items);

          return PagedListView<AuditEntry>(
            page: page,
            onLoadMore: () => ref
                .read(auditLogProvider(filter: _filter).notifier)
                .loadMore(),
            header: [_filterBar()],
            emptyState: Column(
              children: [
                _filterBar(),
                const Expanded(
                  child: EmptyState(
                    illustration: EmptyStateArt.reports,
                    title: 'Nothing recorded yet',
                    subtitle: 'Role changes, budget and Rudad actions, month '
                        'closes and title awards appear here as they happen.',
                  ),
                ),
              ],
            ),
            itemBuilder: (_, entry) {
              // The action is the headline — it is what a Nazim scans a page
              // of these FOR — with who did it and to what underneath, rather
              // than the actor's name leading a row that used to bury the
              // action in a raw, un-formatted subtitle.
              final card = AppCard(
                title: describeAuditAction(entry.action),
                subtitle: entry.targetDescription.isEmpty
                    ? entry.actorName
                    : '${entry.actorName} · ${entry.targetDescription}',
                // The day is already said once by the header below; repeating
                // it on every row is what the old `csvDate` trailing text did.
                trailingText:
                    DateFormat('h:mm a').format(entry.createdAt.toLocal()),
                // BUILD_18 item 33 — the row is a summary and the summary is
                // lossy: `_describe` picks ONE field out of `details` and
                // drops the rest. Auditing a change means seeing all of it,
                // so the row opens the whole entry rather than only the line
                // that fitted.
                onTap: () => _openEntry(entry),
              );
              if (!dayBreaks.contains(entry.id)) return card;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_DayHeader(date: entry.createdAt), card],
              );
            },
          );
        },
      ),
    );
  }

  void _openEntry(AuditEntry entry) => showModalBottomSheet<void>(
        context: context,
        // Above the floating nav capsule — see rootnav note in CHANGELOG.
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => _AuditDetailSheet(entry: entry),
      );

  Widget _filterBar() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(spaceScreen),
        child: Row(
          children: [
            for (final entry in _filters.entries) ...[
              ChoiceChip(
                label: Text(entry.value),
                selected: _filter == entry.key,
                onSelected: (on) {
                  if (on) setState(() => _filter = entry.key);
                },
              ),
              const SizedBox(width: spaceSmall),
            ],
          ],
        ),
      );

  /// Exports what is LOADED, not the whole table.
  ///
  /// Re-fetching every audit row to build a file would be an unbounded query on
  /// the one table guaranteed to be the largest in the database. The filename
  /// carries the filter so a reader knows what they are holding.
  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final rows = ref.read(auditLogProvider(filter: _filter)).valueOrNull?.items ??
          const <AuditEntry>[];
      await exportCsv(
        fileName: csvFileName('audit-$_filter'),
        rows: auditCsvRows(rows),
        shareText: 'Muqaddim audit log (${_filters[_filter]})',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

/// The whole audit entry, including every field `_describe` had to leave out.
///
/// Read-only, like the screen it opens from. There is deliberately no "undo"
/// and no link into the changed record: an audit log is evidence of what
/// happened, and a button that changes the thing being audited belongs on the
/// screen that owns it, not here.
class _AuditDetailSheet extends StatelessWidget {
  final AuditEntry entry;

  const _AuditDetailSheet({required this.entry});

  /// `previous_amount` reads as "Previous amount". The keys come from whatever
  /// each SQL trigger chose to record, so they are formatted rather than
  /// mapped — a new key added in SQL renders correctly without a Dart change.
  static String _label(String key) {
    final words = key.replaceAll('_', ' ').trim();
    if (words.isEmpty) return key;
    return words[0].toUpperCase() + words.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final entries = entry.details.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(spaceScreen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(describeAuditAction(entry.action),
                style: AppTextStyles.headlineMedium),
            const SizedBox(height: spaceSmall),
            Text(
              '${entry.actorName}  ·  '
              '${DateFormat('d MMM y, h:mm a').format(entry.createdAt.toLocal())}',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
            const Divider(height: spaceXL),

            if (entries.isEmpty)
              Text(
                entry.targetDescription.isEmpty
                    ? 'This entry recorded no further detail.'
                    : entry.targetDescription,
                style: AppTextStyles.bodyLarge,
              )
            else
              // Bounded: `details` is a small JSONB object per row, but the
              // sheet still scrolls rather than overflowing if a trigger ever
              // records a long one.
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final d in entries)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: spaceStandard),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_label(d.key),
                                style: AppTextStyles.labelSmall.copyWith(
                                    color: context.textSecondary)),
                            Text('${d.value}',
                                style: AppTextStyles.bodyLarge),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

            if (entry.targetTable != null) ...[
              const Divider(height: spaceXL),
              Text(
                entry.targetId == null
                    ? entry.targetTable!
                    : '${entry.targetTable!}  ·  ${entry.targetId!}',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// IDs of the entries that open a new calendar day, in a list already
/// ordered newest first (`created_at DESC` — see `AuditLog._fetch`).
///
/// Top-level and public so it can be tested directly — see
/// `groupExpensesByDay` in `finance_expenses_screen.dart` for the same
/// reasoning under a heavier (money-subtotalling) version of this idea.
Set<String> auditDayBreaks(List<AuditEntry> entries) {
  final out = <String>{};
  DateTime? day;
  for (final e in entries) {
    final d = DateUtils.dateOnly(e.createdAt.toLocal());
    if (day == null || d != day) {
      out.add(e.id);
      day = d;
    }
  }
  return out;
}

/// One day's heading in the grouped ledger. No subtotal — an audit log
/// counts nothing, it just says what happened — so this is the label alone,
/// unlike finance's `_DayHeaderTile`.
class _DayHeader extends StatelessWidget {
  final DateTime date;

  const _DayHeader({required this.date});

  @override
  Widget build(BuildContext context) {
    final d = DateUtils.dateOnly(date.toLocal());
    final today = DateUtils.dateOnly(DateTime.now());
    final label = d == today
        ? 'Today'
        : d == today.subtract(const Duration(days: 1))
            ? 'Yesterday'
            : DateFormat('d MMM y').format(d);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, spaceSmall),
      child: Text(
        label,
        style: AppTextStyles.overline.copyWith(color: context.textSecondary),
      ),
    );
  }
}
