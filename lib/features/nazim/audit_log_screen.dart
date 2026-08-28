import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  static const _filters = <String, String>{
    'all': 'All',
    'role_change': 'Role changes',
    'expense': 'Expenses',
    'login': 'Logins',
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
        data: (page) => PagedListView<AuditEntry>(
          page: page,
          onLoadMore: () =>
              ref.read(auditLogProvider(filter: _filter).notifier).loadMore(),
          header: [_filterBar()],
          emptyState: Column(
            children: [
              _filterBar(),
              const Expanded(
                child: EmptyState(
                  illustration: EmptyStateArt.reports,
                  title: 'Nothing recorded yet',
                  subtitle:
                      'Role changes, expense submissions and sign-ins appear '
                      'here as they happen.',
                ),
              ),
            ],
          ),
          itemBuilder: (_, entry) => AppCard(
            title: entry.actorName,
            subtitle: '${entry.action} — ${entry.targetDescription}',
            trailingText: csvDate(entry.createdAt),
          ),
        ),
      ),
    );
  }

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
