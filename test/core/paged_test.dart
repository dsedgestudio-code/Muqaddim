import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/paged.dart';

/// Paging exists to stop PostgREST truncating a ledger at 1000 rows without
/// saying so. The parts that can go wrong quietly are the range arithmetic
/// (an off-by-one drops or repeats a loan) and [Paged.hasMore] (wrong once and
/// the list either stops early or never stops).

/// A fake table of [total] rows that records the ranges asked of it.
class _Table {
  final int total;
  final ranges = <(int, int)>[];

  _Table(this.total);

  Future<List<Object?>> fetch(int from, int to) async {
    ranges.add((from, to));
    return [
      // `to` is INCLUSIVE, as PostgREST's .range() is. Treating it as
      // exclusive would silently skip one row per page.
      for (var i = from; i <= to && i < total; i++) {'id': 'row-$i'},
    ];
  }
}

String _parse(Map<String, dynamic> row) => row['id'] as String;

void main() {
  test('the first page asks for rows 0..size-1, inclusive', () async {
    final t = _Table(500);
    final page = await firstPage(t.fetch, _parse, size: 50);

    expect(t.ranges, [(0, 49)]);
    expect(page.length, 50);
    expect(page.items.first, 'row-0');
    expect(page.items.last, 'row-49');
    expect(page.hasMore, isTrue);
  });

  test('the next page continues without a gap or a repeat', () async {
    final t = _Table(500);
    var page = await firstPage(t.fetch, _parse, size: 50);
    page = await nextPage(page, t.fetch, _parse, size: 50);

    expect(t.ranges, [(0, 49), (50, 99)]);
    expect(page.length, 100);
    expect(page.items[49], 'row-49');
    expect(page.items[50], 'row-50', reason: 'no row skipped at the seam');
    expect(page.items.toSet().length, 100, reason: 'no row fetched twice');
  });

  test('a short page is the last page', () async {
    final t = _Table(60);
    var page = await firstPage(t.fetch, _parse, size: 50);
    expect(page.hasMore, isTrue);

    page = await nextPage(page, t.fetch, _parse, size: 50);
    expect(page.length, 60);
    expect(page.hasMore, isFalse);
  });

  test('an exact multiple costs one empty request, then stops', () async {
    // The known cost of using "a full page means more" instead of a COUNT.
    final t = _Table(100);
    var page = await firstPage(t.fetch, _parse, size: 50);
    page = await nextPage(page, t.fetch, _parse, size: 50);

    expect(page.length, 100);
    expect(page.hasMore, isTrue, reason: 'cannot know yet');

    page = await nextPage(page, t.fetch, _parse, size: 50);
    expect(page.length, 100, reason: 'the empty page added nothing');
    expect(page.hasMore, isFalse);
  });

  test('an empty ledger loads once and asks for nothing more', () async {
    final t = _Table(0);
    final page = await firstPage(t.fetch, _parse, size: 50);

    expect(page.isEmpty, isTrue);
    expect(page.hasMore, isFalse);
    expect(t.ranges.length, 1);
  });

  group('nextPage refuses to fetch when it should not', () {
    test('nothing more to load', () async {
      final t = _Table(10);
      final page = await firstPage(t.fetch, _parse, size: 50);
      final again = await nextPage(page, t.fetch, _parse, size: 50);

      expect(t.ranges.length, 1, reason: 'no second request');
      expect(identical(again, page), isTrue);
    });

    test('a page is already in flight', () async {
      // PagedListView fires onLoadMore from a post-frame callback, so a fast
      // scroll can call it twice before the first answer lands. Without this
      // guard the same range is fetched twice and the rows appear twice.
      final t = _Table(500);
      final busy = (await firstPage(t.fetch, _parse, size: 50))
          .copyWith(isLoadingMore: true);

      await nextPage(busy, t.fetch, _parse, size: 50);
      expect(t.ranges.length, 1, reason: 'the in-flight page blocked it');
    });
  });

  test('the default page size is well under the 1000-row API cap', () {
    // The whole point. If this ever grew past 1000 the truncation would be
    // back, and silent again.
    expect(kPageSize, lessThan(1000));
  });
}
