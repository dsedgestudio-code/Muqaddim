import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../models/book.dart';
import '../../models/book_loan.dart';
import '../../providers/library_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';

/// The Nazim's Library overlay — BUILD_06, "View all Library data (read-only)".
///
/// ⚠️ THERE WAS NO ROUTE TO THIS AT ALL. BUILD_05's own acceptance criteria say
/// "Nazim has separate /nazim/finance and /nazim/library views", and neither
/// existed — the guard bounced the Nazim off `/library`, so the catalogue was
/// invisible to the one role that is supposed to see everything.
///
/// Read-only in the strict sense: no issue, no return, no edit, no delete. The
/// librarian runs the library. This is oversight, and the providers it reads
/// are the same ones the librarian's screens use, so the two can never
/// disagree.
class NazimLibraryScreen extends ConsumerStatefulWidget {
  const NazimLibraryScreen({super.key});

  @override
  ConsumerState<NazimLibraryScreen> createState() =>
      _NazimLibraryScreenState();
}

class _NazimLibraryScreenState extends ConsumerState<NazimLibraryScreen> {
  LoanFilter _filter = LoanFilter.out;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final summary =
        ref.watch(librarySummaryProvider).valueOrNull ?? LibrarySummary.empty;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppHeader(
          title: 'Library',
          bottom: const TabBar(tabs: [
            Tab(text: 'Books'),
            Tab(text: 'Loans'),
          ]),
          actions: [
            CsvExportButton(
              isLoading: _exporting,
              hasData: summary.titles > 0,
              onExport: _exportBooks,
            ),
          ],
        ),
        body: Column(
          children: [
            _SummaryStrip(summary: summary),
            Expanded(
              child: TabBarView(
                children: [_booksTab(), _loansTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _booksTab() {
    final async = ref.watch(booksNotifierProvider);

    return async.when(
      loading: () => const ShimmerList(),
      error: (e, _) =>
          ErrorState.fromError(e, () => ref.invalidate(booksNotifierProvider)),
      data: (books) {
        if (books.isEmpty) {
          return const EmptyState(
            illustration: EmptyStateArt.books,
            title: 'No books yet',
            subtitle: 'The catalogue fills up as the librarian adds titles.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 96),
          itemCount: books.length,
          itemBuilder: (_, i) {
            final b = books[i];
            return AppCard(
              title: b.title,
              subtitle: b.author,
              trailingText: b.availabilityLabel,
            );
          },
        );
      },
    );
  }

  Widget _loansTab() {
    final async = ref.watch(pagedLoansProvider(_filter));

    return async.when(
      loading: () => const ShimmerList(),
      error: (e, _) => ErrorState.fromError(
          e, () => ref.invalidate(pagedLoansProvider(_filter))),
      data: (page) => PagedListView<BookLoan>(
        page: page,
        onLoadMore: () =>
            ref.read(pagedLoansProvider(_filter).notifier).loadMore(),
        header: [_filterBar()],
        emptyState: Column(
          children: [
            _filterBar(),
            Expanded(
              child: EmptyState(
                illustration: EmptyStateArt.loans,
                title: 'Nothing ${_filter.label.toLowerCase()}',
                subtitle: 'Loans appear here as the librarian issues them.',
              ),
            ),
          ],
        ),
        itemBuilder: (_, loan) => AppCard(
          title: loan.bookTitle,
          subtitle: loan.borrowerName,
          trailing: StatusBadge(
            status: loan.isReturned
                ? BadgeStatus.returned
                : (loan.dueDate != null &&
                        loan.dueDate!.isBefore(DateTime.now())
                    ? BadgeStatus.overdue
                    : BadgeStatus.active),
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
            for (final f in LoanFilter.values) ...[
              ChoiceChip(
                label: Text(f.label),
                selected: _filter == f,
                onSelected: (on) {
                  if (on) setState(() => _filter = f);
                },
              ),
              const SizedBox(width: spaceSmall),
            ],
          ],
        ),
      );

  Future<void> _exportBooks() async {
    setState(() => _exporting = true);
    try {
      final books = ref.read(booksNotifierProvider).valueOrNull ?? const <Book>[];
      await exportCsv(
        fileName: csvFileName('library-books'),
        rows: [
          ['Title', 'Author', 'Total copies', 'Available', 'On loan'],
          for (final b in books)
            [
              b.title,
              b.author,
              b.totalCopies,
              b.copiesAvailable,
              b.copiesOnLoan,
            ],
        ],
        shareText: 'Muqaddim library catalogue',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

/// Titles / available / on loan / overdue, in one row.
class _SummaryStrip extends StatelessWidget {
  final LibrarySummary summary;

  const _SummaryStrip({required this.summary});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, spaceMedium, spaceScreen, spaceSmall),
        child: Row(
          children: [
            _stat(context, 'Titles', '${summary.titles}'),
            _stat(context, 'Available', '${summary.available}'),
            _stat(context, 'On loan', '${summary.onLoan}'),
            if (summary.hasOverdue)
              _stat(context, 'Overdue', '${summary.overdue}', colorRed),
          ],
        ),
      );

  Widget _stat(BuildContext context, String label, String value,
          [Color? colour]) =>
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: AppTextStyles.headlineLarge
                    .copyWith(color: colour ?? context.accent)),
            Text(label, style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
          ],
        ),
      );
}
