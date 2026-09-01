import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/book_request_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';

/// The queue of readers waiting on an answer — BUILD_18 items 13 and 42.
///
/// ⚠️ PENDING ONLY, AND THAT IS THE DESIGN. A screen that also listed every
/// answered request would grow forever and bury the two rows that need work;
/// answered requests stay in the table as evidence, and the reader sees their
/// own outcome on their own catalogue row.
///
/// Answering `Issue` does NOT create the loan. A physical copy changes hands in
/// person, and the loan is entered through Issue Book when it does — marking a
/// book as out from here would show it off the shelf while it was still on it.
class BookRequestsScreen extends ConsumerWidget {
  const BookRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(pendingBookRequestsProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Book requests',
        subtitle: 'People waiting on an answer',
      ),
      body: requestsAsync.when(
        loading: () => const ShimmerList(itemHeight: 88),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(pendingBookRequestsProvider)),
        data: (requests) => requests.isEmpty
            ? const EmptyState(
                illustration: EmptyStateArt.books,
                title: 'Nothing waiting',
                subtitle: 'When a reader asks for a book off the shelf, it '
                    'appears here.',
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: spaceXL),
                itemCount: requests.length,
                itemBuilder: (_, i) {
                  final r = requests[i];
                  return AppCard(
                    title: r.bookTitle,
                    subtitle: r.note == null
                        ? r.requesterName
                        : '${r.requesterName}  ·  ${r.note}',
                    leading: const Icon(Icons.pan_tool_alt_outlined,
                        color: colorPrimary),
                    // Two answers, both explicit. There is no third state and
                    // no silent expiry: somebody asked, so somebody replies.
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          tooltip: 'Decline',
                          color: context.textSecondary,
                          onPressed: () => _decide(context, ref, r, false),
                        ),
                        IconButton(
                          icon: const Icon(Icons.check_rounded, size: 20),
                          tooltip: 'Issue',
                          color: colorSuccess,
                          onPressed: () => _decide(context, ref, r, true),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    BookRequest request,
    bool issued,
  ) async {
    AppFeedback.tap();
    try {
      await ref
          .read(bookRequestActionsProvider.notifier)
          .decide(request.id, issued: issued);
      if (!context.mounted) return;
      AppFeedback.showInfo(context,
          message: issued
              ? 'Marked as issued. Enter the loan when the copy changes hands.'
              : 'Declined. ${request.requesterName} will see it on their '
                  'catalogue.');
    } catch (_) {
      if (!context.mounted) return;
      AppFeedback.showError(context,
          message: 'Could not save that answer. Try again in a moment.');
    }
  }
}
