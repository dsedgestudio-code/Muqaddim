import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../core/debounce.dart';
import '../../core/paged.dart';
import '../../models/book.dart';
import '../../models/book_loan.dart';
import '../../providers/library_provider.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';
import '../shared/role_shell.dart';

/// Every loan the library has made.
///
/// ⚠️ THE LOAN BOOK IS A LEDGER AND IS PAGED — see core/paged.dart. Nothing on
/// this screen may count or filter by walking the loaded list: it holds one
/// page. The filter is a separate query per slice, and the chip counts come
/// from `library_summary`, which counts in Postgres.
class LoansScreen extends ConsumerStatefulWidget {
  const LoansScreen({super.key});

  @override
  ConsumerState<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends ConsumerState<LoansScreen> {
  LoanFilter _filter = LoanFilter.out;
  bool _exporting = false;
  bool _showSuccess = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final pageAsync = ref.watch(pagedLoansProvider(_filter));
    final page = pageAsync.valueOrNull ?? const Paged<BookLoan>();
    final summary = ref.watch(librarySummaryProvider).valueOrNull;

    return Stack(
      children: [
        Scaffold(
          appBar: AppHeader(
            title: 'Loans',
            actions: [
              CsvExportButton(
                hasData: page.isNotEmpty,
                isLoading: _exporting,
                // The export follows the filter, as BUILD_12 asks: exporting
                // "Overdue" should produce the overdue list, not the lot. It
                // re-queries rather than exporting the loaded page — a CSV of
                // the newest 50 rows would be a silently short record.
                onExport: _export,
              ),
            ],
          ),
          floatingActionButtonLocation: aboveNavCapsule,
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: _issue,
            icon: const Icon(Icons.outbound),
            label: const Text('Issue Book'),
          ),
          body: Column(
            children: [
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  itemCount: LoanFilter.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: spaceSmall),
                  itemBuilder: (_, i) {
                    final f = LoanFilter.values[i];
                    return ChoiceChip(
                      label: Text('${f.label}  ${_countOf(f, summary)}'),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    );
                  },
                ),
              ),
              Expanded(
                child: pageAsync.when(
                  loading: () => const ShimmerList(),
                  error: (e, _) => ErrorState.fromError(
                      e, () => ref.invalidate(pagedLoansProvider(_filter))),
                  data: (page) => PagedListView<BookLoan>(
                    page: page,
                    onLoadMore: () =>
                        ref.read(pagedLoansProvider(_filter).notifier).loadMore(),
                    emptyState: _filter == LoanFilter.all
                        ? EmptyState(
                            illustration: EmptyStateArt.loans,
                            title: 'Nothing on loan',
                            subtitle:
                                'Issue a book and it appears here until it '
                                'comes back.',
                            action: SizedBox(
                              width: 220,
                              child: PrimaryButton(
                                label: 'Issue Book',
                                icon: Icons.outbound,
                                onPressed: _issue,
                              ),
                            ),
                          )
                        : EmptyState(
                            illustration: EmptyStateArt.loans,
                            title: 'Nothing ${_filter.label.toLowerCase()}',
                            subtitle: 'Try another filter.',
                          ),
                    itemBuilder: (_, loan) => _LoanRow(
                      loan: loan,
                      onReturn: () => _markReturned(loan),
                      onReopen: () => _reopen(loan),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_showSuccess)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Book issued',
              onComplete: () {
                if (mounted) setState(() => _showSuccess = false);
              },
            ),
          ),
      ],
    );
  }

  Future<void> _issue() async {
    final books = ref.read(booksNotifierProvider).valueOrNull ?? const <Book>[];
    final available = books.where((b) => b.hasAvailableCopies).toList();

    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Every copy is already out.'),
      ));
      return;
    }

    final draft = await showModalBottomSheet<_IssueDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _IssueSheet(books: available),
    );
    if (draft == null || !mounted) return;

    try {
      await ref.read(loanActionsProvider.notifier).issue(
            bookId: draft.bookId,
            borrowerId: draft.borrower.id,
            borrowerType: draft.borrower.type,
            borrowerName: draft.borrower.name,
            dueDate: draft.dueDate,
            notes: draft.notes,
          );
      if (mounted) setState(() => _showSuccess = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not issue the book.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _markReturned(BookLoan loan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark returned?'),
        content: Text(
          '${loan.bookTitle} — ${loan.borrowerName}.\n\n'
          'The copy goes back into circulation today.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Returned'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      await ref.read(loanActionsProvider.notifier).markReturned(loan.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not update the loan.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _reopen(BookLoan loan) async {
    try {
      await ref.read(loanActionsProvider.notifier).reopen(loan.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${loan.bookTitle} is out on loan again.'),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not reopen the loan.'),
        backgroundColor: colorRed,
      ));
    }
  }

  /// Chip counts come from Postgres, never from the loaded page.
  ///
  /// The page holds 50 rows; counting it would have shown "On loan 50" for a
  /// library with three hundred out. Null while the summary loads — an em dash
  /// reads as "not known yet", where a 0 would read as "none".
  String _countOf(LoanFilter f, LibrarySummary? s) {
    if (s == null) return '—';
    return switch (f) {
      LoanFilter.out => '${s.onLoan}',
      LoanFilter.overdue => '${s.overdue}',
      LoanFilter.returned => '${s.returned}',
      LoanFilter.all => '${s.totalLoans}',
    };
  }

  /// ⚠️ RE-QUERIES THE WHOLE FILTER, DOES NOT EXPORT THE PAGE. An export is a
  /// record; handing someone a CSV of the newest 50 loans while calling it
  /// "All" is the silent-truncation bug wearing a different hat.
  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final loans = await ref.read(allLoansForExportProvider(_filter).future);
      await exportCsv(
        fileName: csvFileName('library-loans-${_filter.name}'),
        shareText: 'Library loans — ${_filter.label}',
        rows: [
          const [
            'Book Title', 'Borrower Name', 'Issue Date', 'Due Date',
            'Return Date', 'Status', 'Days On Loan',
          ],
          for (final l in loans)
            [
              l.bookTitle,
              l.borrowerName,
              csvDate(l.issuedAt),
              csvDate(l.dueDate),
              csvDate(l.returnedAt),
              l.isReturned
                  ? 'Returned'
                  : (l.isOverdue ? 'Overdue' : 'On loan'),
              l.daysOnLoan,
            ],
        ],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not build the export.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

class _LoanRow extends StatelessWidget {
  final BookLoan loan;
  final VoidCallback onReturn;
  final VoidCallback onReopen;

  const _LoanRow({
    required this.loan,
    required this.onReturn,
    required this.onReopen,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: loan.isOverdue ? colorRed : Theme.of(context).dividerColor,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loan.bookTitle,
                      style: AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                  Text(loan.borrowerName, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                  const SizedBox(height: spaceMicro),
                  Text(
                    _line(loan),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: loan.isOverdue ? colorRed : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: spaceMedium),
            if (loan.isReturned)
              TextButton(
                onPressed: onReopen,
                child: const Text('Undo'),
              )
            else
              FilledButton(
                onPressed: onReturn,
                child: const Text('Return'),
              ),
          ],
        ),
      ),
    );
  }

  static String _line(BookLoan l) {
    if (l.isReturned) {
      final d = l.returnedAt;
      return d == null
          ? 'Returned'
          : 'Returned ${d.day}/${d.month}/${d.year}';
    }
    if (l.isOverdue) {
      return '${l.daysOverdue} day${l.daysOverdue == 1 ? '' : 's'} overdue';
    }
    final due = l.dueDate;
    return due == null
        ? 'Out ${l.daysOnLoan} day${l.daysOnLoan == 1 ? '' : 's'} — no due date'
        : 'Due ${due.day}/${due.month}/${due.year}';
  }
}

class _IssueDraft {
  final String bookId;
  final Borrower borrower;
  final DateTime? dueDate;
  final String? notes;

  const _IssueDraft({
    required this.bookId,
    required this.borrower,
    this.dueDate,
    this.notes,
  });
}

/// Issue a book — and the only screen in the library where a person appears.
///
/// The borrower search is an RPC (`search_borrowers`), not a members list: the
/// librarian has no read on `org_members` and should not. Typing at least two
/// characters returns matching names and nothing else — no phone, no circle,
/// no rank. A blank box returns nothing, so the roster cannot be enumerated.
class _IssueSheet extends ConsumerStatefulWidget {
  final List<Book> books;

  const _IssueSheet({required this.books});

  @override
  ConsumerState<_IssueSheet> createState() => _IssueSheetState();
}

class _IssueSheetState extends ConsumerState<_IssueSheet> {
  late String _bookId = widget.books.first.id;
  final _search = TextEditingController();
  final _notes = TextEditingController();
  Borrower? _borrower;
  String _query = '';
  // AUDIT FIX [PASS 2]: the borrower search is an RPC, and it fired once per
  // keystroke — typing "Muhammad" sent seven round trips and used one answer.
  final _debounce = Debouncer();
  // Two weeks is the library's habit; the picker changes it per loan.
  late DateTime _due = DateTime.now().add(const Duration(days: 14));

  @override
  void dispose() {
    // AUDIT FIX [PASS 8]: a pending timer that fires after this sheet is gone
    // calls setState on a dead State.
    _debounce.dispose();
    _search.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Cleared boxes take effect at once — waiting 350ms to show "type a name"
  /// reads as the app having missed the keystroke.
  void _onSearchChanged(String v) {
    if (v.trim().isEmpty) {
      _debounce.cancel();
      setState(() => _query = '');
      return;
    }
    _debounce(() {
      if (mounted) setState(() => _query = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(searchBorrowersProvider(_query)).valueOrNull
        ?? const <Borrower>[];

    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Issue book', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceLarge),

            DropdownButtonFormField<String>(
              initialValue: _bookId,
              decoration: const InputDecoration(labelText: 'Book'),
              items: [
                for (final b in widget.books)
                  DropdownMenuItem(
                    value: b.id,
                    // "1 free" on a file is the same nonsense the view
                    // refuses to compute — a PDF does not run out.
                    child: Text('${b.title}  ·  '
                        '${b.isPdf ? 'PDF' : '${b.copiesAvailable} free'}'),
                  ),
              ],
              onChanged: (v) => setState(() => _bookId = v ?? _bookId),
            ),
            const SizedBox(height: spaceStandard),

            // ── Borrower ────────────────────────────────────────────────
            if (_borrower != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.person, color: context.accent),
                title: Text(_borrower!.name),
                trailing: TextButton(
                  onPressed: () => setState(() {
                    _borrower = null;
                    _search.clear();
                    _query = '';
                  }),
                  child: const Text('Change'),
                ),
              )
            else ...[
              TextField(
                controller: _search,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Borrower',
                  hintText: 'Type at least two letters of their name',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _onSearchChanged,
              ),
              if (_query.trim().length >= 2 && results.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: spaceSmall),
                  child: Text('Nobody matches that name.',
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                ),
              for (final b in results)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.person_outline,
                      color: context.textSecondary),
                  title: Text(b.name),
                  onTap: () => setState(() => _borrower = b),
                ),
            ],
            const SizedBox(height: spaceStandard),

            InkWell(
              onTap: _pickDue,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Due back',
                  prefixIcon: Icon(Icons.event, size: 18),
                ),
                child: Text('${_due.day}/${_due.month}/${_due.year}'),
              ),
            ),
            const SizedBox(height: spaceStandard),

            TextField(
              controller: _notes,
              // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: spaceLarge),

            PrimaryButton(
              label: 'Issue',
              // Disabled until somebody is chosen: a loan with no borrower is
              // a lost book with paperwork.
              onPressed: _borrower == null ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDue() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _due = picked);
  }

  void _submit() {
    final notes = _notes.text.trim();
    Navigator.of(context).pop(_IssueDraft(
      bookId: _bookId,
      borrower: _borrower!,
      dueDate: _due,
      notes: notes.isEmpty ? null : notes,
    ));
  }
}
