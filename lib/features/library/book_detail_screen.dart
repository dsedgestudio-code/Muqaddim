import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/book_download.dart';
import '../../models/book.dart';
import '../../providers/library_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import 'books_screen.dart';

/// One book: its details, its copies, and everyone who has borrowed it.
class BookDetailScreen extends ConsumerStatefulWidget {
  final String bookId;

  const BookDetailScreen({required this.bookId, super.key});

  @override
  ConsumerState<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends ConsumerState<BookDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final books = ref.watch(booksNotifierProvider);
    final book = (books.valueOrNull ?? const <Book>[])
        .where((b) => b.id == widget.bookId)
        .firstOrNull;
    final loansAsync = ref.watch(loansForBookProvider(widget.bookId));
    final onSurface = Theme.of(context).colorScheme.onSurface;

    // ⚠️ AppHeader, not a bare AppBar — including on the error and loading
    // paths. These two were the easiest kind of inconsistency to ship: nobody
    // designs the error state, so it keeps stock Material chrome while the
    // screen beside it wears the gradient band, and the app looks half-built
    // exactly when something has already gone wrong.
    if (books.hasError) {
      return Scaffold(
        appBar: const AppHeader(title: 'Book'),
        body: ErrorState.fromError(
            books.error!, () => ref.invalidate(booksNotifierProvider)),
      );
    }
    if (book == null) {
      return Scaffold(
        appBar: const AppHeader(title: 'Book'),
        body: books.isLoading
            ? const ShimmerList()
            : const EmptyState(
                illustration: EmptyStateArt.books,
                title: 'No longer in the catalogue',
                subtitle: 'This book was removed while you had it open.',
              ),
      );
    }

    final loans = loansAsync.valueOrNull ?? const [];
    final open = loans.where((l) => !l.isReturned).toList();

    return Scaffold(
      // Generic title, not the book's own. The body already carries the title
      // and author beside the cover at full size — repeating them here would
      // say the same thing twice and truncate the long ones while doing it.
      // Same shape as the expense detail screen.
      appBar: AppHeader(
        title: 'Book',
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.menu_rounded, color: context.onHeader),
            onSelected: (choice) => switch (choice) {
              'edit' => _edit(book),
              _ => _delete(book),
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit book')),
              PopupMenuItem(
                value: 'delete',
                // Disabled rather than hidden: a librarian who cannot find
                // Delete assumes it is missing, not that a copy is still out.
                enabled: open.isEmpty,
                child: Text(
                  open.isEmpty
                      ? 'Delete book'
                      : 'Delete — ${open.length} still out',
                  style: TextStyle(
                      color: open.isEmpty ? colorRed : context.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          Padding(
            padding: const EdgeInsets.all(spaceScreen),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCover(url: book.coverUrl, width: 92, height: 126),
                const SizedBox(width: spaceStandard),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(book.title,
                          style: AppTextStyles.headlineLarge
                              .copyWith(color: onSurface)),
                      if (book.author?.isNotEmpty == true) ...[
                        const SizedBox(height: spaceMicro),
                        Text(book.author!, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                      ],
                      const SizedBox(height: spaceMedium),
                      Text(
                        book.availabilityLabel,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: book.isFullyLoaned
                              ? colorRed
                              : (book.isPdfWithoutFile
                                  ? context.textSecondary
                                  : context.highlight),
                        ),
                      ),
                      if (book.copiesOnLoan > 0)
                        Text(
                          // For a PDF this is a count of who has been given
                          // it, not copies missing from a shelf.
                          book.isPdf
                              ? '${book.copiesOnLoan} lent'
                              : '${book.copiesOnLoan} on loan',
                          style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                        ),
                      if (book.isPdf && !book.isPdfWithoutFile) ...[
                        const SizedBox(height: spaceMedium),
                        Wrap(
                          spacing: spaceSmall,
                          children: [
                            FilledButton.icon(
                              onPressed: () => _openPdf(book),
                              icon: const Icon(Icons.menu_book, size: 18),
                              label: const Text('Read'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _downloadPdf(book),
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: const Text('Download'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _sharePdf(book),
                              icon: const Icon(Icons.ios_share, size: 18),
                              label: const Text('Send'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (book.description?.isNotEmpty == true) ...[
            const SectionHeader(title: 'About'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              child: Text(book.description!, style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
            ),
          ],

          SectionHeader(title: 'Currently out  ·  ${open.length}'),
          if (open.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              child: Text('Every copy is on the shelf.',
                  style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
            )
          else
            for (final l in open)
              ListTile(
                // IconMedallion, not a bare Icon — the design system's rule is
                // that an icon in a row is always framed, and an overdue loan
                // is exactly the row where the marker needs to carry weight.
                leading: IconMedallion(
                  icon: l.isOverdue
                      ? Icons.schedule_rounded
                      : Icons.person_outline_rounded,
                  tone: l.isOverdue ? MedallionTone.wash : MedallionTone.ghost,
                  color: l.isOverdue ? colorRed : null,
                  size: MedallionSize.small,
                ),
                title: Text(l.borrowerName),
                subtitle: Text(
                  l.isOverdue
                      ? '${l.daysOverdue} day${l.daysOverdue == 1 ? '' : 's'} overdue'
                      : 'Out ${l.daysOnLoan} day${l.daysOnLoan == 1 ? '' : 's'}',
                  style: AppTextStyles.labelSmall.copyWith(
                      color: l.isOverdue ? colorRed : null),
                ),
              ),

          // ── History ──────────────────────────────────────────────────
          // Kept because a book's borrowing history is the only evidence of
          // whether the library is used, and it survives the borrower being
          // deactivated — `borrower_name` is denormalised for exactly this.
          SectionHeader(
              title: 'Previously borrowed  ·  ${loans.length - open.length}'),
          for (final l in loans.where((l) => l.isReturned).take(20))
            ListTile(
              dense: true,
              leading: Icon(Icons.history, color: context.textSecondary),
              title: Text(l.borrowerName),
              subtitle: Text(
                'Returned ${l.returnedAt?.day}/${l.returnedAt?.month}/'
                '${l.returnedAt?.year}',
                style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
              ),
            ),
        ],
      ),
    );
  }

  /// Hand the PDF to whatever reader the device already has.
  ///
  /// No render engine ships in the app: the OS reader gives search, bookmarks,
  /// zoom and night mode for free, and the URL is public so it opens without
  /// signing in — which is the whole point of a lent file.
  Future<void> _openPdf(Book book) async {
    final url = Uri.tryParse(book.pdfUrl ?? '');
    if (url == null) return;

    final opened =
        await launchUrl(url, mode: LaunchMode.externalApplication);
    if (opened || !mounted) return;

    // No handler — a bare device with no PDF reader and no browser. Sending it
    // is the fallback that still gets the file to them.
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Nothing on this device opens PDFs. Sending it '
          'instead.'),
      action: SnackBarAction(label: 'Send', onPressed: () => _sharePdf(book)),
    ));
  }

  /// Keep the file, rather than read it in place.
  ///
  /// The catalogue offers this to every reader, so the librarian's own screen
  /// has to behave the same way — a book that downloads for a member and only
  /// previews for the person who added it is the kind of split that makes
  /// someone doubt their own testing.
  Future<void> _downloadPdf(Book book) async {
    final url = book.pdfUrl;
    if (url == null) return;

    final ok = await launchUrl(bookDownloadUri(url, book.title),
        mode: LaunchMode.externalApplication);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? 'Saving ${downloadFileName(book.title)} to your downloads.'
          : 'Nothing on this device can open that file.'),
      backgroundColor: ok ? null : colorRed,
    ));
  }

  /// Share the link rather than the file.
  ///
  /// The bucket is public, so a link is all anyone needs — and it avoids
  /// downloading a 40MB book onto this phone just to pass it to another app.
  Future<void> _sharePdf(Book book) async {
    final url = book.pdfUrl;
    if (url == null) return;
    await Share.share('${book.title} — $url', subject: book.title);
  }

  Future<void> _edit(Book book) async {
    final result = await showModalBottomSheet<BookDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => BookFormSheet(existing: book),
    );
    if (result == null || !mounted) return;

    try {
      await saveBookDraft(ref, result, existing: book);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save the book.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _delete(Book book) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${book.title}?'),
        content: const Text(
          'The book and its whole borrowing history are removed. This cannot '
          'be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      await ref.read(booksNotifierProvider.notifier).delete(book.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      // The provider re-checks for open loans; the menu may have been stale.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is StateError
            ? e.message
            : 'Could not delete the book.'),
        backgroundColor: colorRed,
      ));
    }
  }
}
