// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$loansForBookHash() => r'011ad396118ce5a21e2354df735a43a4a511a27b';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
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
///
/// Copied from [loansForBook].
@ProviderFor(loansForBook)
const loansForBookProvider = LoansForBookFamily();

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
///
/// Copied from [loansForBook].
class LoansForBookFamily extends Family<AsyncValue<List<BookLoan>>> {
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
  ///
  /// Copied from [loansForBook].
  const LoansForBookFamily();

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
  ///
  /// Copied from [loansForBook].
  LoansForBookProvider call(
    String bookId,
  ) {
    return LoansForBookProvider(
      bookId,
    );
  }

  @override
  LoansForBookProvider getProviderOverride(
    covariant LoansForBookProvider provider,
  ) {
    return call(
      provider.bookId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'loansForBookProvider';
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
///
/// Copied from [loansForBook].
class LoansForBookProvider extends AutoDisposeFutureProvider<List<BookLoan>> {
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
  ///
  /// Copied from [loansForBook].
  LoansForBookProvider(
    String bookId,
  ) : this._internal(
          (ref) => loansForBook(
            ref as LoansForBookRef,
            bookId,
          ),
          from: loansForBookProvider,
          name: r'loansForBookProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$loansForBookHash,
          dependencies: LoansForBookFamily._dependencies,
          allTransitiveDependencies:
              LoansForBookFamily._allTransitiveDependencies,
          bookId: bookId,
        );

  LoansForBookProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.bookId,
  }) : super.internal();

  final String bookId;

  @override
  Override overrideWith(
    FutureOr<List<BookLoan>> Function(LoansForBookRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: LoansForBookProvider._internal(
        (ref) => create(ref as LoansForBookRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        bookId: bookId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<BookLoan>> createElement() {
    return _LoansForBookProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is LoansForBookProvider && other.bookId == bookId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, bookId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin LoansForBookRef on AutoDisposeFutureProviderRef<List<BookLoan>> {
  /// The parameter `bookId` of this provider.
  String get bookId;
}

class _LoansForBookProviderElement
    extends AutoDisposeFutureProviderElement<List<BookLoan>>
    with LoansForBookRef {
  _LoansForBookProviderElement(super.provider);

  @override
  String get bookId => (origin as LoansForBookProvider).bookId;
}

String _$searchBorrowersHash() => r'0b7b1b054313488ae10d8739c3942795b66f3d83';

/// Search members by name, for the Issue Book sheet.
///
/// An RPC, not a query. The librarian has no SELECT on `org_members` — by
/// design — so `search_borrowers()` is the only seam, and it returns id, type
/// and name and nothing else. No phone, no address, no rank, no circle.
///
/// The function requires at least two characters, so a blank box cannot be
/// used to enumerate the roster. The empty return below saves the round trip.
///
/// Copied from [searchBorrowers].
@ProviderFor(searchBorrowers)
const searchBorrowersProvider = SearchBorrowersFamily();

/// Search members by name, for the Issue Book sheet.
///
/// An RPC, not a query. The librarian has no SELECT on `org_members` — by
/// design — so `search_borrowers()` is the only seam, and it returns id, type
/// and name and nothing else. No phone, no address, no rank, no circle.
///
/// The function requires at least two characters, so a blank box cannot be
/// used to enumerate the roster. The empty return below saves the round trip.
///
/// Copied from [searchBorrowers].
class SearchBorrowersFamily extends Family<AsyncValue<List<Borrower>>> {
  /// Search members by name, for the Issue Book sheet.
  ///
  /// An RPC, not a query. The librarian has no SELECT on `org_members` — by
  /// design — so `search_borrowers()` is the only seam, and it returns id, type
  /// and name and nothing else. No phone, no address, no rank, no circle.
  ///
  /// The function requires at least two characters, so a blank box cannot be
  /// used to enumerate the roster. The empty return below saves the round trip.
  ///
  /// Copied from [searchBorrowers].
  const SearchBorrowersFamily();

  /// Search members by name, for the Issue Book sheet.
  ///
  /// An RPC, not a query. The librarian has no SELECT on `org_members` — by
  /// design — so `search_borrowers()` is the only seam, and it returns id, type
  /// and name and nothing else. No phone, no address, no rank, no circle.
  ///
  /// The function requires at least two characters, so a blank box cannot be
  /// used to enumerate the roster. The empty return below saves the round trip.
  ///
  /// Copied from [searchBorrowers].
  SearchBorrowersProvider call(
    String query,
  ) {
    return SearchBorrowersProvider(
      query,
    );
  }

  @override
  SearchBorrowersProvider getProviderOverride(
    covariant SearchBorrowersProvider provider,
  ) {
    return call(
      provider.query,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'searchBorrowersProvider';
}

/// Search members by name, for the Issue Book sheet.
///
/// An RPC, not a query. The librarian has no SELECT on `org_members` — by
/// design — so `search_borrowers()` is the only seam, and it returns id, type
/// and name and nothing else. No phone, no address, no rank, no circle.
///
/// The function requires at least two characters, so a blank box cannot be
/// used to enumerate the roster. The empty return below saves the round trip.
///
/// Copied from [searchBorrowers].
class SearchBorrowersProvider
    extends AutoDisposeFutureProvider<List<Borrower>> {
  /// Search members by name, for the Issue Book sheet.
  ///
  /// An RPC, not a query. The librarian has no SELECT on `org_members` — by
  /// design — so `search_borrowers()` is the only seam, and it returns id, type
  /// and name and nothing else. No phone, no address, no rank, no circle.
  ///
  /// The function requires at least two characters, so a blank box cannot be
  /// used to enumerate the roster. The empty return below saves the round trip.
  ///
  /// Copied from [searchBorrowers].
  SearchBorrowersProvider(
    String query,
  ) : this._internal(
          (ref) => searchBorrowers(
            ref as SearchBorrowersRef,
            query,
          ),
          from: searchBorrowersProvider,
          name: r'searchBorrowersProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$searchBorrowersHash,
          dependencies: SearchBorrowersFamily._dependencies,
          allTransitiveDependencies:
              SearchBorrowersFamily._allTransitiveDependencies,
          query: query,
        );

  SearchBorrowersProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.query,
  }) : super.internal();

  final String query;

  @override
  Override overrideWith(
    FutureOr<List<Borrower>> Function(SearchBorrowersRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: SearchBorrowersProvider._internal(
        (ref) => create(ref as SearchBorrowersRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        query: query,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Borrower>> createElement() {
    return _SearchBorrowersProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is SearchBorrowersProvider && other.query == query;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, query.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin SearchBorrowersRef on AutoDisposeFutureProviderRef<List<Borrower>> {
  /// The parameter `query` of this provider.
  String get query;
}

class _SearchBorrowersProviderElement
    extends AutoDisposeFutureProviderElement<List<Borrower>>
    with SearchBorrowersRef {
  _SearchBorrowersProviderElement(super.provider);

  @override
  String get query => (origin as SearchBorrowersProvider).query;
}

String _$librarySummaryHash() => r'37c1d1216c518b00dc9ae331e7644573a6a0b952';

/// See also [librarySummary].
@ProviderFor(librarySummary)
final librarySummaryProvider =
    AutoDisposeFutureProvider<LibrarySummary>.internal(
  librarySummary,
  name: r'librarySummaryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$librarySummaryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef LibrarySummaryRef = AutoDisposeFutureProviderRef<LibrarySummary>;
String _$overdueLoansHash() => r'4e633973912deb667ad020e7f6082d7879c903a6';

/// Open loans past their due date, worst first.
///
/// ⚠️ A SCOPED QUERY, NOT A FILTER OVER THE PAGED LIST. Overdue loans are the
/// few rows that matter most, and they are usually the OLDEST — exactly the
/// ones a paged list has not loaded yet. Filtering the page would have shown an
/// empty overdue section on a library that was months behind.
///
/// Naturally small: only open loans past their date. No paging needed.
///
/// Copied from [overdueLoans].
@ProviderFor(overdueLoans)
final overdueLoansProvider = AutoDisposeFutureProvider<List<BookLoan>>.internal(
  overdueLoans,
  name: r'overdueLoansProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$overdueLoansHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef OverdueLoansRef = AutoDisposeFutureProviderRef<List<BookLoan>>;
String _$allLoansForExportHash() => r'0e2f1db6ecf6c5351833cdda458d9bb473dce67c';

/// Every loan matching one filter, for a CSV export.
///
/// ⚠️ THE ONE PLACE THAT DELIBERATELY LOADS EVERYTHING, AND IT PAGES TO DO IT.
/// An export is a record: handing someone the newest 50 rows and calling it
/// "All" is exactly the silent truncation this refactor exists to remove. So
/// this walks the pages until they run out rather than issuing one unbounded
/// select that PostgREST would cut at 1000.
///
/// Not watched by any screen — read once, on the export tap, and thrown away.
///
/// Copied from [allLoansForExport].
@ProviderFor(allLoansForExport)
const allLoansForExportProvider = AllLoansForExportFamily();

/// Every loan matching one filter, for a CSV export.
///
/// ⚠️ THE ONE PLACE THAT DELIBERATELY LOADS EVERYTHING, AND IT PAGES TO DO IT.
/// An export is a record: handing someone the newest 50 rows and calling it
/// "All" is exactly the silent truncation this refactor exists to remove. So
/// this walks the pages until they run out rather than issuing one unbounded
/// select that PostgREST would cut at 1000.
///
/// Not watched by any screen — read once, on the export tap, and thrown away.
///
/// Copied from [allLoansForExport].
class AllLoansForExportFamily extends Family<AsyncValue<List<BookLoan>>> {
  /// Every loan matching one filter, for a CSV export.
  ///
  /// ⚠️ THE ONE PLACE THAT DELIBERATELY LOADS EVERYTHING, AND IT PAGES TO DO IT.
  /// An export is a record: handing someone the newest 50 rows and calling it
  /// "All" is exactly the silent truncation this refactor exists to remove. So
  /// this walks the pages until they run out rather than issuing one unbounded
  /// select that PostgREST would cut at 1000.
  ///
  /// Not watched by any screen — read once, on the export tap, and thrown away.
  ///
  /// Copied from [allLoansForExport].
  const AllLoansForExportFamily();

  /// Every loan matching one filter, for a CSV export.
  ///
  /// ⚠️ THE ONE PLACE THAT DELIBERATELY LOADS EVERYTHING, AND IT PAGES TO DO IT.
  /// An export is a record: handing someone the newest 50 rows and calling it
  /// "All" is exactly the silent truncation this refactor exists to remove. So
  /// this walks the pages until they run out rather than issuing one unbounded
  /// select that PostgREST would cut at 1000.
  ///
  /// Not watched by any screen — read once, on the export tap, and thrown away.
  ///
  /// Copied from [allLoansForExport].
  AllLoansForExportProvider call(
    LoanFilter filter,
  ) {
    return AllLoansForExportProvider(
      filter,
    );
  }

  @override
  AllLoansForExportProvider getProviderOverride(
    covariant AllLoansForExportProvider provider,
  ) {
    return call(
      provider.filter,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'allLoansForExportProvider';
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
///
/// Copied from [allLoansForExport].
class AllLoansForExportProvider
    extends AutoDisposeFutureProvider<List<BookLoan>> {
  /// Every loan matching one filter, for a CSV export.
  ///
  /// ⚠️ THE ONE PLACE THAT DELIBERATELY LOADS EVERYTHING, AND IT PAGES TO DO IT.
  /// An export is a record: handing someone the newest 50 rows and calling it
  /// "All" is exactly the silent truncation this refactor exists to remove. So
  /// this walks the pages until they run out rather than issuing one unbounded
  /// select that PostgREST would cut at 1000.
  ///
  /// Not watched by any screen — read once, on the export tap, and thrown away.
  ///
  /// Copied from [allLoansForExport].
  AllLoansForExportProvider(
    LoanFilter filter,
  ) : this._internal(
          (ref) => allLoansForExport(
            ref as AllLoansForExportRef,
            filter,
          ),
          from: allLoansForExportProvider,
          name: r'allLoansForExportProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$allLoansForExportHash,
          dependencies: AllLoansForExportFamily._dependencies,
          allTransitiveDependencies:
              AllLoansForExportFamily._allTransitiveDependencies,
          filter: filter,
        );

  AllLoansForExportProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.filter,
  }) : super.internal();

  final LoanFilter filter;

  @override
  Override overrideWith(
    FutureOr<List<BookLoan>> Function(AllLoansForExportRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: AllLoansForExportProvider._internal(
        (ref) => create(ref as AllLoansForExportRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        filter: filter,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<BookLoan>> createElement() {
    return _AllLoansForExportProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is AllLoansForExportProvider && other.filter == filter;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, filter.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin AllLoansForExportRef on AutoDisposeFutureProviderRef<List<BookLoan>> {
  /// The parameter `filter` of this provider.
  LoanFilter get filter;
}

class _AllLoansForExportProviderElement
    extends AutoDisposeFutureProviderElement<List<BookLoan>>
    with AllLoansForExportRef {
  _AllLoansForExportProviderElement(super.provider);

  @override
  LoanFilter get filter => (origin as AllLoansForExportProvider).filter;
}

String _$booksNotifierHash() => r'89a8af3390a6c1e9765e398b5af84107a1a399ea';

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
///
/// Copied from [BooksNotifier].
@ProviderFor(BooksNotifier)
final booksNotifierProvider =
    AutoDisposeAsyncNotifierProvider<BooksNotifier, List<Book>>.internal(
  BooksNotifier.new,
  name: r'booksNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$booksNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$BooksNotifier = AutoDisposeAsyncNotifier<List<Book>>;
String _$pagedLoansHash() => r'f14b58db99e42f3e902d18805a364080aa729d97';

abstract class _$PagedLoans
    extends BuildlessAutoDisposeAsyncNotifier<Paged<BookLoan>> {
  late final LoanFilter filter;

  FutureOr<Paged<BookLoan>> build(
    LoanFilter filter,
  );
}

/// One page of the loan book, newest first, for one filter.
///
/// ⚠️ A LEDGER, NOT A ROSTER — see core/paged.dart. `book_loans` gains a row
/// every time a book is issued and never loses one; the borrowing history is
/// the point, so nothing is deleted. This used to select the lot, which
/// PostgREST silently truncates at 1000 rows: past that the librarian's list
/// quietly stopped showing older loans and nothing said so.
///
/// Copied from [PagedLoans].
@ProviderFor(PagedLoans)
const pagedLoansProvider = PagedLoansFamily();

/// One page of the loan book, newest first, for one filter.
///
/// ⚠️ A LEDGER, NOT A ROSTER — see core/paged.dart. `book_loans` gains a row
/// every time a book is issued and never loses one; the borrowing history is
/// the point, so nothing is deleted. This used to select the lot, which
/// PostgREST silently truncates at 1000 rows: past that the librarian's list
/// quietly stopped showing older loans and nothing said so.
///
/// Copied from [PagedLoans].
class PagedLoansFamily extends Family<AsyncValue<Paged<BookLoan>>> {
  /// One page of the loan book, newest first, for one filter.
  ///
  /// ⚠️ A LEDGER, NOT A ROSTER — see core/paged.dart. `book_loans` gains a row
  /// every time a book is issued and never loses one; the borrowing history is
  /// the point, so nothing is deleted. This used to select the lot, which
  /// PostgREST silently truncates at 1000 rows: past that the librarian's list
  /// quietly stopped showing older loans and nothing said so.
  ///
  /// Copied from [PagedLoans].
  const PagedLoansFamily();

  /// One page of the loan book, newest first, for one filter.
  ///
  /// ⚠️ A LEDGER, NOT A ROSTER — see core/paged.dart. `book_loans` gains a row
  /// every time a book is issued and never loses one; the borrowing history is
  /// the point, so nothing is deleted. This used to select the lot, which
  /// PostgREST silently truncates at 1000 rows: past that the librarian's list
  /// quietly stopped showing older loans and nothing said so.
  ///
  /// Copied from [PagedLoans].
  PagedLoansProvider call(
    LoanFilter filter,
  ) {
    return PagedLoansProvider(
      filter,
    );
  }

  @override
  PagedLoansProvider getProviderOverride(
    covariant PagedLoansProvider provider,
  ) {
    return call(
      provider.filter,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'pagedLoansProvider';
}

/// One page of the loan book, newest first, for one filter.
///
/// ⚠️ A LEDGER, NOT A ROSTER — see core/paged.dart. `book_loans` gains a row
/// every time a book is issued and never loses one; the borrowing history is
/// the point, so nothing is deleted. This used to select the lot, which
/// PostgREST silently truncates at 1000 rows: past that the librarian's list
/// quietly stopped showing older loans and nothing said so.
///
/// Copied from [PagedLoans].
class PagedLoansProvider
    extends AutoDisposeAsyncNotifierProviderImpl<PagedLoans, Paged<BookLoan>> {
  /// One page of the loan book, newest first, for one filter.
  ///
  /// ⚠️ A LEDGER, NOT A ROSTER — see core/paged.dart. `book_loans` gains a row
  /// every time a book is issued and never loses one; the borrowing history is
  /// the point, so nothing is deleted. This used to select the lot, which
  /// PostgREST silently truncates at 1000 rows: past that the librarian's list
  /// quietly stopped showing older loans and nothing said so.
  ///
  /// Copied from [PagedLoans].
  PagedLoansProvider(
    LoanFilter filter,
  ) : this._internal(
          () => PagedLoans()..filter = filter,
          from: pagedLoansProvider,
          name: r'pagedLoansProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$pagedLoansHash,
          dependencies: PagedLoansFamily._dependencies,
          allTransitiveDependencies:
              PagedLoansFamily._allTransitiveDependencies,
          filter: filter,
        );

  PagedLoansProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.filter,
  }) : super.internal();

  final LoanFilter filter;

  @override
  FutureOr<Paged<BookLoan>> runNotifierBuild(
    covariant PagedLoans notifier,
  ) {
    return notifier.build(
      filter,
    );
  }

  @override
  Override overrideWith(PagedLoans Function() create) {
    return ProviderOverride(
      origin: this,
      override: PagedLoansProvider._internal(
        () => create()..filter = filter,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        filter: filter,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<PagedLoans, Paged<BookLoan>>
      createElement() {
    return _PagedLoansProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PagedLoansProvider && other.filter == filter;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, filter.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin PagedLoansRef on AutoDisposeAsyncNotifierProviderRef<Paged<BookLoan>> {
  /// The parameter `filter` of this provider.
  LoanFilter get filter;
}

class _PagedLoansProviderElement
    extends AutoDisposeAsyncNotifierProviderElement<PagedLoans, Paged<BookLoan>>
    with PagedLoansRef {
  _PagedLoansProviderElement(super.provider);

  @override
  LoanFilter get filter => (origin as PagedLoansProvider).filter;
}

String _$loanActionsHash() => r'0baa74785bbcb93ac57da270394e73e6a39562ae';

/// Writes to the loan book.
///
/// Separate from [PagedLoans] because that one is keyed by filter, and issuing
/// a book has nothing to do with which tab the librarian is looking at. Its
/// state is a counter every read provider watches, so one write refreshes them
/// all without any of them knowing about each other.
///
/// Copied from [LoanActions].
@ProviderFor(LoanActions)
final loanActionsProvider =
    AutoDisposeNotifierProvider<LoanActions, int>.internal(
  LoanActions.new,
  name: r'loanActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$loanActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$LoanActions = AutoDisposeNotifier<int>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
