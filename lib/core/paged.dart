/// Pagination for the tables that grow with time.
///
/// ⚠️ TWO KINDS OF TABLE IN THIS APP, AND ONLY ONE NEEDS THIS.
///
/// ROSTER tables are bounded by how big the organisation IS — `circles`,
/// `pockets`, `org_members`, `profiles`, `finance_members`. A branch of Islami
/// Jamiyat Talaba has hundreds of members, not millions, and that number does
/// not grow just because time passes. Those load whole and filter in Dart: no
/// round trip per keystroke, and they still work with no signal, which rule 14
/// cares about. Do NOT paginate them.
///
/// ⚠️ `books` USED TO BE ON THAT LIST AND NO LONGER BELONGS THERE.
///
/// It was a roster while the library was a shelf in one office: bounded by
/// what the branch physically owned. `103` made the catalogue universal —
/// every signed-in person browses it, PDFs are added without a shelf to put
/// them on, and BUILD_17's acquisition list exists to make it grow. What
/// bounds it now is how many books exist, not how many members do.
///
/// `booksNotifier` still loads the whole catalogue and filters in Dart, which
/// is correct TODAY at seven titles and will not survive the library being
/// used. It is not yet a bug and must not be "fixed" with a bare `.limit()` —
/// that would silently hide books from search, which is worse than a slow
/// load. The real answer is BUILD_17 phase 2: `search_text` with a GIN trigram
/// index, and search moved into Postgres where it belongs.
///
/// LEDGER tables grow with TIME and never shrink — `programs`,
/// `attendance_records`, `book_loans`, `wall_posts`, `rudad_reports`, `tasks`,
/// the collection tables, `audit_log`. Five years of weekly programs across a
/// dozen circles is tens of thousands of rows. These MUST be bounded.
///
/// ⚠️ WHY THIS IS A CORRECTNESS BUG AND NOT A SPEED ONE. PostgREST caps a
/// response at `db.max_rows` (1000 by default) and TRUNCATES SILENTLY — no
/// error, no flag, just a short list. Every client-side filter then searches a
/// list that is already missing rows, so a loan that exists cannot be found and
/// a total computed in Dart is quietly wrong. The app would look fine.
///
/// TWO WAYS TO BOUND A LEDGER, AND PERIOD SCOPE IS THE BETTER ONE:
///   1. Period scope — `aanatForMonth(year, month)`. A month of one branch is
///      small forever. Finance already does this and should not change.
///   2. This, for lists with no natural period: loans, walls, tasks.
library;

import 'package:flutter/foundation.dart';

/// Rows per page.
///
/// 50 fills more than a phone screen, so [Paged.hasMore] triggers on scroll
/// rather than immediately, and stays far under the 1000-row API cap.
const int kPageSize = 50;

/// A ledger list that is only partly loaded.
@immutable
class Paged<T> {
  final List<T> items;

  /// Whether another page is likely behind this one.
  final bool hasMore;

  /// A page is in flight. Guards the load-more trigger against firing twice
  /// for the same page when several list items build in one frame.
  final bool isLoadingMore;

  const Paged({
    this.items = const [],
    this.hasMore = false,
    this.isLoadingMore = false,
  });

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;
  int get length => items.length;

  Paged<T> copyWith({List<T>? items, bool? hasMore, bool? isLoadingMore}) =>
      Paged(
        items: items ?? this.items,
        hasMore: hasMore ?? this.hasMore,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      );
}

/// Fetches rows `[from, to]` inclusive — the shape of PostgREST's `.range()`.
typedef RangeFetch = Future<List<Object?>> Function(int from, int to);

/// Load the first page of a ledger.
Future<Paged<T>> firstPage<T>(
  RangeFetch fetch,
  T Function(Map<String, dynamic>) parse, {
  int size = kPageSize,
}) =>
    _page(const [], fetch, parse, size);

/// Load the next page and fold it onto what is already there.
///
/// Returns [current] untouched when there is nothing more to fetch or a page is
/// already in flight, so a caller may fire this freely on scroll.
Future<Paged<T>> nextPage<T>(
  Paged<T> current,
  RangeFetch fetch,
  T Function(Map<String, dynamic>) parse, {
  int size = kPageSize,
}) {
  if (!current.hasMore || current.isLoadingMore) return Future.value(current);
  return _page(current.items, fetch, parse, size);
}

Future<Paged<T>> _page<T>(
  List<T> existing,
  RangeFetch fetch,
  T Function(Map<String, dynamic>) parse,
  int size,
) async {
  final from = existing.length;
  final rows = await fetch(from, from + size - 1);

  return Paged(
    items: [
      ...existing,
      for (final r in rows) parse(r! as Map<String, dynamic>),
    ],
    // A full page means there is probably another. Costs one empty request
    // when the total is an exact multiple of the page size — cheaper than
    // a COUNT on every page to avoid it.
    hasMore: rows.length == size,
  );
}
