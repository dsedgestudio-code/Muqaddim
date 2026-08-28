
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/paged.dart';
import '../core/storage.dart';
import '../core/supabase_service.dart';
import '../models/book.dart';
import '../models/book_loan.dart';

part 'library_provider.g.dart';

/// The library: a catalogue, who has what, and who is late.
///
/// ⚠️ THE LIBRARIAN SEES NO ORGANISATION. No circles, no pockets, no programs,
/// no reports — and no members list. BUILD_12 is explicit that the ONLY place
/// people appear to them is the borrower search inside Issue Book, which is why
/// [searchBorrowers] is an RPC returning three columns rather than a query
/// against `org_members`. There is no policy giving them that table, and there
/// should not be.

/// The catalogue, with live availability.
///
/// Read from `books_availability`, never from `books`: `copies_available` is
/// computed from open loans and has no column behind it. Querying the table
/// directly would show every book as fully available.
@riverpod
class BooksNotifier extends _$BooksNotifier {
  @override
  Future<List<Book>> build() async {
    final data = await supabase
        .from('books_availability')
        .select('*')
        .order('title');
    return (data as List)
        .map((e) => Book.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<String> add({
    required String title,
    String? author,
    int totalCopies = 1,
    String? description,
    String format = 'physical',
  }) async {
    final row = await supabase
        .from('books')
        .insert({
          'title': title,
          'author': author,
          // `total_copies` has a CHECK (>= 1) and is meaningless for a file, so
          // a PDF is stored as one copy and the view refuses to subtract from
          // it. Writing 0 would fail the constraint for no gain.
          'total_copies': format == 'pdf' ? 1 : totalCopies,
          'description': description,
          'format': format,
        })
        .select('id')
        .single();

    ref.invalidateSelf();
    return row['id'] as String;
  }

  /// Attach or replace a book's PDF.
  ///
  /// The previous file is removed only after the new one is up: the object
  /// name carries a random suffix, so a failed upload must not leave the book
  /// pointing at a file that has already been deleted.
  Future<void> setPdf(String bookId, PlatformFile file, {String? previousUrl}) async {
    // Both handed straight through: `uploadBookPdf` decides which to use from
    // `kIsWeb`, because only it knows that streaming from disk is the whole
    // point on a low-end phone.
    final url = await uploadBookPdf(
      bookId: bookId,
      bytes: file.bytes,
      sourcePath: file.path,
      previousUrl: previousUrl,
    );
    await updateBook(bookId, {'pdf_url': url});
  }

  Future<void> removePdf(String bookId, String? url) async {
    await deleteBookPdf(url);
    await updateBook(bookId, {'pdf_url': null});
  }

  /// Named `updateBook` rather than `update`: AsyncNotifier already has an
  /// `update` with a completely different meaning (transform the cached state),
  /// and shadowing it would be an invalid override.
  Future<void> updateBook(String id, Map<String, dynamic> patch) async {
    await supabase.from('books').update(patch).eq('id', id);
    ref.invalidateSelf();
  }

  /// Attach a cover, replacing any existing one.
  Future<void> setCover(String bookId, XFile file) async {
    final url = await uploadBookCover(
      bookId: bookId,
      bytes: await file.readAsBytes(),
      filename: file.name,
    );
    await updateBook(bookId, {'cover_url': url});
  }

  Future<void> removeCover(String bookId) async {
    await deleteBookCover(bookId);
    await updateBook(bookId, {'cover_url': null});
  }

  /// Remove a book from the catalogue.
  ///
  /// ⚠️ REFUSES WHILE COPIES ARE OUT. `book_loans.book_id` is ON DELETE
  /// CASCADE, so deleting a book with open loans erases the record that
  /// someone is holding it — the library would forget a book it lent out. The
  /// check is here AND the UI disables the button, because the UI can be stale
  /// by the time the tap lands.
  Future<void> delete(String id) async {
    final open = await supabase
        .from('book_loans')
        .select('id')
        .eq('book_id', id)
        .eq('is_returned', false)
        .limit(1);

    if ((open as List).isNotEmpty) {
      throw StateError('This book still has copies on loan.');
    }

    final book = (state.valueOrNull ?? const <Book>[])
        .where((b) => b.id == id)
        .firstOrNull;

    await deleteBookCover(id);
    // The PDF is named with a random suffix, so it cannot be reconstructed
    // from the id — the stored URL is the only way back to the object, and
    // deleting the row loses it. Remove the file first.
    await deleteBookPdf(book?.pdfUrl);

    await supabase.from('books').delete().eq('id', id);
    ref.invalidateSelf();
  }
}

/// Which slice of the loan book to show.
///
/// ⚠️ APPLIED IN POSTGRES, NOT IN DART. This used to be a client-side
/// `where()` over every loan ever made. Once the list is paged that is simply
/// broken — "Overdue" would search only the newest 50 rows, and overdue loans
/// are by definition the OLD ones. Each filter is now its own query.
enum LoanFilter {
  out('On loan'),
  overdue('Overdue'),
  returned('Returned'),
  all('All');

  final String label;
  const LoanFilter(this.label);
}

/// One page of the loan book, newest first, for one filter.
///
/// ⚠️ A LEDGER, NOT A ROSTER — see core/paged.dart. `book_loans` gains a row
/// every time a book is issued and never loses one; the borrowing history is
/// the point, so nothing is deleted. This used to select the lot, which
/// PostgREST silently truncates at 1000 rows: past that the librarian's list
/// quietly stopped showing older loans and nothing said so.
@riverpod
class PagedLoans extends _$PagedLoans {
  @override
  Future<Paged<BookLoan>> build(LoanFilter filter) {
    // Any write to the loan book resets every filter's paging.
    ref.watch(loanActionsProvider);
    return firstPage(_fetch, BookLoan.fromJson);
  }

  Future<List<Object?>> _fetch(int from, int to) async {
    final today = DateTime.now().toIso8601String().split('T').first;

    var q = supabase.from('book_loans').select('*, books(title, author)');

    q = switch (filter) {
      LoanFilter.out => q.eq('is_returned', false),
      LoanFilter.returned => q.eq('is_returned', true),
      LoanFilter.overdue => q
          .eq('is_returned', false)
          .not('due_date', 'is', null)
          .lt('due_date', today),
      LoanFilter.all => q,
    };

    return await q.order('issued_at', ascending: false).range(from, to);
  }

  /// Pull the next page. A no-op when everything is loaded.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      state = AsyncData(await nextPage(current, _fetch, BookLoan.fromJson));
    } catch (_) {
      // Keep what is on screen; drop the spinner so the footer can be reached
      // again and the fetch retried by scrolling.
      state = AsyncData(current.copyWith(isLoadingMore: false));
      rethrow;
    }
  }
}

/// Writes to the loan book.
///
/// Separate from [PagedLoans] because that one is keyed by filter, and issuing
/// a book has nothing to do with which tab the librarian is looking at. Its
/// state is a counter every read provider watches, so one write refreshes them
/// all without any of them knowing about each other.
@riverpod
class LoanActions extends _$LoanActions {
  @override
  int build() => 0;

  /// Issue a copy.
  ///
  /// `borrower_name` is denormalised on purpose: a loan record has to stay
  /// readable after a member is deactivated or removed, and `borrower_id` is
  /// polymorphic with no foreign key to follow.
  ///
  /// `issued_by` must be the caller — `loans_insert` requires
  /// `is_library_roofka() AND issued_by = auth.uid()`, so a loan cannot be
  /// attributed to another librarian.
  Future<void> issue({
    required String bookId,
    required String borrowerId,
    required String borrowerType,
    required String borrowerName,
    DateTime? dueDate,
    String? notes,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    await supabase.from('book_loans').insert({
      'book_id': bookId,
      'borrower_type': borrowerType,
      'borrower_id': borrowerId,
      'borrower_name': borrowerName,
      'issued_by': me,
      'issued_at': DateTime.now().toIso8601String().split('T').first,
      'due_date': dueDate?.toIso8601String().split('T').first,
      'notes': notes,
    });

    _refresh();
  }

  Future<void> markReturned(String loanId, {DateTime? on}) async {
    await supabase.from('book_loans').update({
      'is_returned': true,
      'returned_at':
          (on ?? DateTime.now()).toIso8601String().split('T').first,
    }).eq('id', loanId);
    _refresh();
  }

  /// Undo a return recorded by mistake.
  Future<void> reopen(String loanId) async {
    await supabase.from('book_loans').update({
      'is_returned': false,
      'returned_at': null,
    }).eq('id', loanId);
    _refresh();
  }

  void _refresh() {
    // Bumping this rebuilds every provider that watches it: all four filter
    // pages, the per-book drill-down, the overdue list and the summary.
    state++;
    // Availability is derived from open loans, so the catalogue is stale the
    // moment a loan changes.
    ref.invalidate(booksNotifierProvider);
  }
}

/// Loans for one book, for its detail screen.
///
/// ⚠️ A DRILL-DOWN, NOT A CLIENT FILTER. This used to read the whole loan list
/// and keep the matching rows, which was wrong twice over once that list was
/// paged: it would have shown only the loans that happened to be in the first
/// 50, and before paging it depended on the book being inside the 1000 rows
/// PostgREST was willing to return.
///
/// One book's loans are few by definition, so this needs no paging of its own
/// — narrowing the query IS the bound.
@riverpod
Future<List<BookLoan>> loansForBook(LoansForBookRef ref, String bookId) async {
  // Rebuild when a loan is issued or returned; the notifier is the write path.
  ref.watch(loanActionsProvider);

  final data = await supabase
      .from('book_loans')
      .select('*, books(title, author)')
      .eq('book_id', bookId)
      .order('issued_at', ascending: false);

  return (data as List)
      .map((e) => BookLoan.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Someone a book can be issued to.
class Borrower {
  final String id;
  final String type; // 'profile' | 'org_member'
  final String name;

  const Borrower({required this.id, required this.type, required this.name});

  factory Borrower.fromJson(Map<String, dynamic> json) => Borrower(
        id: json['borrower_id'] as String,
        type: json['borrower_type'] as String,
        name: json['borrower_name'] as String,
      );
}

/// Search members by name, for the Issue Book sheet.
///
/// An RPC, not a query. The librarian has no SELECT on `org_members` — by
/// design — so `search_borrowers()` is the only seam, and it returns id, type
/// and name and nothing else. No phone, no address, no rank, no circle.
///
/// The function requires at least two characters, so a blank box cannot be
/// used to enumerate the roster. The empty return below saves the round trip.
@riverpod
Future<List<Borrower>> searchBorrowers(
    SearchBorrowersRef ref, String query) async {
  final q = query.trim();
  if (q.length < 2) return const [];

  final data = await supabase.rpc('search_borrowers', params: {'p_query': q});
  return (data as List)
      .map((e) => Borrower.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Headline numbers for the library dashboard.
///
/// ⚠️ COUNTED BY POSTGRES, NOT BY DART. These used to be folded out of the
/// fully-loaded books and loans lists. That was already wrong past the 1000-row
/// API cap, and paging the loan list made it obviously wrong — the dashboard
/// would have reported whatever happened to be in the first page.
///
/// `library_summary` (99l) computes all six in one round trip, and `overdue`
/// there is decided by the SERVER's CURRENT_DATE rather than the phone's clock.
class LibrarySummary {
  final int titles;
  final int totalCopies;
  final int onLoan;
  final int returned;
  final int totalLoans;
  final int available;
  final int overdue;

  const LibrarySummary({
    required this.titles,
    required this.totalCopies,
    required this.onLoan,
    required this.returned,
    required this.totalLoans,
    required this.available,
    required this.overdue,
  });

  /// The overdue section appears only when there is something overdue —
  /// a permanent red "0 overdue" panel teaches people to ignore red.
  bool get hasOverdue => overdue > 0;

  factory LibrarySummary.fromJson(Map<String, dynamic> json) => LibrarySummary(
        titles: (json['titles'] as num?)?.toInt() ?? 0,
        totalCopies: (json['total_copies'] as num?)?.toInt() ?? 0,
        onLoan: (json['on_loan'] as num?)?.toInt() ?? 0,
        returned: (json['returned'] as num?)?.toInt() ?? 0,
        totalLoans: (json['total_loans'] as num?)?.toInt() ?? 0,
        available: (json['available'] as num?)?.toInt() ?? 0,
        overdue: (json['overdue'] as num?)?.toInt() ?? 0,
      );

  static const empty = LibrarySummary(
    titles: 0,
    totalCopies: 0,
    onLoan: 0,
    returned: 0,
    totalLoans: 0,
    available: 0,
    overdue: 0,
  );
}

@riverpod
Future<LibrarySummary> librarySummary(LibrarySummaryRef ref) async {
  // Rebuild when the catalogue or the loan book changes.
  ref.watch(booksNotifierProvider);
  ref.watch(loanActionsProvider);

  final row = await supabase.from('library_summary').select('*').maybeSingle();

  // maybeSingle: the view returns exactly one row, but a library with no books
  // at all should render zeros rather than throw on the dashboard.
  return row == null ? LibrarySummary.empty : LibrarySummary.fromJson(row);
}

/// Open loans past their due date, worst first.
///
/// ⚠️ A SCOPED QUERY, NOT A FILTER OVER THE PAGED LIST. Overdue loans are the
/// few rows that matter most, and they are usually the OLDEST — exactly the
/// ones a paged list has not loaded yet. Filtering the page would have shown an
/// empty overdue section on a library that was months behind.
///
/// Naturally small: only open loans past their date. No paging needed.
@riverpod
Future<List<BookLoan>> overdueLoans(OverdueLoansRef ref) async {
  ref.watch(loanActionsProvider);

  final today = DateTime.now().toIso8601String().split('T').first;

  final data = await supabase
      .from('book_loans')
      .select('*, books(title, author)')
      .eq('is_returned', false)
      .not('due_date', 'is', null)
      .lt('due_date', today)
      .order('due_date'); // worst first

  return (data as List)
      .map((e) => BookLoan.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Every loan matching one filter, for a CSV export.
///
/// ⚠️ THE ONE PLACE THAT DELIBERATELY LOADS EVERYTHING, AND IT PAGES TO DO IT.
/// An export is a record: handing someone the newest 50 rows and calling it
/// "All" is exactly the silent truncation this refactor exists to remove. So
/// this walks the pages until they run out rather than issuing one unbounded
/// select that PostgREST would cut at 1000.
///
/// Not watched by any screen — read once, on the export tap, and thrown away.
@riverpod
Future<List<BookLoan>> allLoansForExport(
    AllLoansForExportRef ref, LoanFilter filter) async {
  final today = DateTime.now().toIso8601String().split('T').first;
  final out = <BookLoan>[];

  for (var from = 0;; from += kPageSize) {
    var q = supabase.from('book_loans').select('*, books(title, author)');
    q = switch (filter) {
      LoanFilter.out => q.eq('is_returned', false),
      LoanFilter.returned => q.eq('is_returned', true),
      LoanFilter.overdue => q
          .eq('is_returned', false)
          .not('due_date', 'is', null)
          .lt('due_date', today),
      LoanFilter.all => q,
    };

    final rows = await q
        .order('issued_at', ascending: false)
        .range(from, from + kPageSize - 1) as List;

    out.addAll(rows.map((e) => BookLoan.fromJson(e as Map<String, dynamic>)));

    // A short page is the last page. Also the stop condition for an empty
    // table, so this cannot spin.
    if (rows.length < kPageSize) return out;
  }
}
