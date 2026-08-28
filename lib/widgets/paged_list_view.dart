import 'package:flutter/material.dart';

import '../core/paged.dart';
import 'entrance.dart';
import 'shimmer_list.dart';

/// A ledger list that loads the next page as you reach the bottom.
///
/// No ScrollController, and therefore nothing to dispose: the trigger is the
/// footer row being BUILT. `ListView.builder` only builds what is near the
/// viewport, so the footer building is exactly the signal that the reader has
/// arrived at the end of what is loaded.
///
/// [onLoadMore] fires from a post-frame callback — calling it during build
/// would set provider state mid-build. [Paged.isLoadingMore] plus the guard in
/// `nextPage` make a duplicate call a no-op, so a fast scroll cannot stack
/// requests.
class PagedListView<T> extends StatelessWidget {
  final Paged<T> page;
  final Future<void> Function() onLoadMore;
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Shown instead of the list when nothing has loaded at all. The caller owns
  /// this because an empty loan book and an empty wall deserve different words.
  final Widget? emptyState;

  final EdgeInsetsGeometry padding;

  /// Rows to render above the ledger — a filter bar, a total, a header.
  final List<Widget> header;

  const PagedListView({
    required this.page,
    required this.onLoadMore,
    required this.itemBuilder,
    this.emptyState,
    this.padding = const EdgeInsets.only(bottom: 96),
    this.header = const [],
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (page.isEmpty && !page.hasMore && emptyState != null) {
      return emptyState!;
    }

    final footer = page.hasMore ? 1 : 0;

    return ListView.builder(
      padding: padding,
      itemCount: header.length + page.length + footer,
      itemBuilder: (context, i) {
        if (i < header.length) return header[i];

        final index = i - header.length;
        if (index < page.length) {
          // The opening screenful settles in rather than appearing all at
          // once. Entrance leaves everything past its window untouched, which
          // is what makes this safe here: appending page two rebuilds the rows
          // around the seam, and a wrapper there would replay the fade on rows
          // already on screen.
          return Entrance(
            index: index,
            child: itemBuilder(context, page.items[index]),
          );
        }

        // The footer. Reaching it means the reader is at the end of what is
        // loaded, so fetch the next page.
        WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());

        // A skeleton row, not a spinner. The reader is scrolling a ledger and
        // the next rows are about to appear exactly here — showing their shape
        // means the list keeps its rhythm through the fetch instead of ending
        // in a spinning dot and then jolting as three rows push it down.
        //
        // `pulse: false` is load-bearing, not a style choice. This footer stays
        // mounted for as long as the ledger has more pages, so a repeating
        // shimmer here would keep the engine rendering frames continuously for
        // the entire time anyone has a ledger open. See ShimmerList.pulse.
        return const ShimmerList(itemCount: 2, itemHeight: 76, pulse: false);
      },
    );
  }
}
