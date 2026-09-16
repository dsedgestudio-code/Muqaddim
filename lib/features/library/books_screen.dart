
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../core/search_query.dart';
import '../../models/book.dart';
import '../../providers/library_provider.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';
import '../shared/role_shell.dart';

/// The catalogue.
class BooksScreen extends ConsumerStatefulWidget {
  const BooksScreen({super.key});

  @override
  ConsumerState<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends ConsumerState<BooksScreen> {
  SearchQuery _query = SearchQuery.empty;
  bool _exporting = false;
  bool _showSuccess = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final booksAsync = ref.watch(booksNotifierProvider);
    final all = booksAsync.valueOrNull ?? const <Book>[];

    return Stack(
      children: [
        Scaffold(
          appBar: AppHeader(
            title: 'Books',
            bottom: HeaderSearchField(
              hint: 'Search by title or author',
              onChanged: (v) => setState(() => _query = SearchQuery(v)),
            ),
            bottomHeight: HeaderSearchField.height,
            actions: [
              CsvExportButton(
                hasData: all.isNotEmpty,
                isLoading: _exporting,
                onExport: () => _export(all),
              ),
            ],
          ),
          floatingActionButtonLocation: aboveNavCapsule,
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: const Text('Add Book'),
          ),
          body: Column(
            children: [
              Expanded(
                child: booksAsync.when(
                  loading: () => const ShimmerList(),
                  error: (e, _) => ErrorState.fromError(
                      e, () => ref.invalidate(booksNotifierProvider)),
                  data: (books) {
                    if (books.isEmpty) {
                      return EmptyState(
                        illustration: EmptyStateArt.books,
                        title: 'No books yet',
                        subtitle: 'Add the first title to start the catalogue.',
                        action: SizedBox(
                          width: 220,
                          child: PrimaryButton(
                            label: 'Add Book',
                            icon: Icons.add,
                            onPressed: _openForm,
                          ),
                        ),
                      );
                    }

                    final shown = books.where(_matches).toList();
                    if (shown.isEmpty) {
                      return EmptyState(
                        illustration: EmptyStateArt.books,
                        title: 'Nothing matches "$_query"',
                        subtitle: 'Try a different title or author.',
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: shown.length,
                      itemBuilder: (_, i) => _BookRow(
                        book: shown[i],
                        onTap: () => context
                            .push('${Routes.library}/books/${shown[i].id}'),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        if (_showSuccess)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Book added',
              onComplete: () {
                if (mounted) setState(() => _showSuccess = false);
              },
            ),
          ),
      ],
    );
  }

  bool _matches(Book b) => _query.matches([b.title, b.author]);

  Future<void> _openForm() async {
    final result = await showModalBottomSheet<BookDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const BookFormSheet(),
    );
    if (result == null || !mounted) return;

    try {
      await saveBookDraft(ref, result);
      if (mounted) setState(() => _showSuccess = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save the book.'),
        backgroundColor: colorRed,
      ));
    }
  }

  Future<void> _export(List<Book> books) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('library-books'),
        shareText: 'Library catalogue',
        rows: [
          const [
            'Title',
            'Author',
            'Format',
            'Total Copies',
            'Available',
            'On Loan'
          ],
          for (final b in books)
            [
              b.title,
              b.author ?? '',
              b.isPdf ? 'PDF' : 'Physical',
              b.isPdf ? '' : b.totalCopies,
              b.isPdf ? 'Unlimited' : b.copiesAvailable,
              b.copiesOnLoan,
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

class _BookRow extends StatelessWidget {
  final Book book;
  final VoidCallback onTap;

  const _BookRow({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceSmall),
        child: Row(
          children: [
            BookCover(url: book.coverUrl, width: 44, height: 60),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title,
                      style:
                          AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                  if (book.author?.isNotEmpty == true)
                    Text(book.author!, style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                  const SizedBox(height: spaceMicro),
                  Text(
                    book.availabilityLabel,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: book.isFullyLoaned
                          ? colorRed
                          : (book.isPdfWithoutFile
                              ? context.textSecondary
                              : context.highlight),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// A cover image, or a placeholder shaped like one.
///
/// The placeholder keeps the row height identical whether or not a cover
/// exists, so a catalogue of mostly-coverless books does not jump around as
/// images load.
class BookCover extends StatelessWidget {
  final String? url;
  final double width;
  final double height;

  const BookCover({
    required this.url,
    this.width = 44,
    this.height = 60,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.pageSurface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: context.hairline),
      ),
      child:
          Icon(Icons.menu_book, size: width * 0.5, color: context.textSecondary),
    );

    if (url == null || url!.isEmpty) return placeholder;

    // AUDIT FIX [PASS 6]: covers are uploaded at up to 800px and drawn at 44px
    // in the catalogue list. Without cacheWidth/cacheHeight Flutter decodes and
    // holds the full-size bitmap for every row — the 44x60 thumbnail was
    // costing roughly 300x the memory it needs, on the cheap phones this runs
    // on. devicePixelRatio keeps it sharp on a high-DPI screen.
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.network(
        url!,
        width: width,
        height: height,
        cacheWidth: (width * ratio).round(),
        cacheHeight: (height * ratio).round(),
        fit: BoxFit.cover,
        // A cover that fails to load must not take the row with it — the
        // bucket is public, but a device can still be offline.
        errorBuilder: (_, __, ___) => placeholder,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : placeholder,
      ),
    );
  }
}

/// Persist a draft: the row first, then its files.
///
/// Shared by Add here and Edit on the book detail screen. It lived in both
/// places once, and the Edit copy silently dropped the PDF — a replaced file
/// went nowhere while the librarian was told it saved.
///
/// Files go up AFTER the row exists, because both objects are named from the
/// book id and there is nothing to name them after until the insert returns.
Future<void> saveBookDraft(WidgetRef ref, BookDraft d, {Book? existing}) async {
  final notifier = ref.read(booksNotifierProvider.notifier);

  final id = existing?.id ??
      await notifier.add(
        title: d.title,
        author: d.author,
        totalCopies: d.totalCopies,
        description: d.description,
        format: d.format,
      );

  if (existing != null) {
    await notifier.updateBook(id, {
      'title': d.title,
      'author': d.author,
      'total_copies': d.totalCopies,
      'description': d.description,
      // format is deliberately absent: the sheet does not offer it on an
      // existing book, and writing it back would let a stale draft flip a
      // lent-out physical book into a file.
    });
  }

  if (d.coverFile != null) {
    await notifier.setCover(id, d.coverFile!);
  } else if (d.removeCover) {
    await notifier.removeCover(id);
  }

  if (d.pdfFile != null) {
    await notifier.setPdf(id, d.pdfFile!, previousUrl: existing?.pdfUrl);
  } else if (d.removePdf) {
    await notifier.removePdf(id, existing?.pdfUrl);
  }
}

/// What the add/edit sheet hands back.
class BookDraft {
  final String title;
  final String? author;
  final int totalCopies;
  final String? description;
  final String format;
  final XFile? coverFile;
  final bool removeCover;
  final PlatformFile? pdfFile;
  final bool removePdf;

  const BookDraft({
    required this.title,
    this.author,
    required this.totalCopies,
    this.description,
    this.format = 'physical',
    this.coverFile,
    this.removeCover = false,
    this.pdfFile,
    this.removePdf = false,
  });

  bool get isPdf => format == 'pdf';
}

class BookFormSheet extends StatefulWidget {
  final Book? existing;

  const BookFormSheet({this.existing, super.key});

  @override
  State<BookFormSheet> createState() => _BookFormSheetState();
}

class _BookFormSheetState extends State<BookFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _author =
      TextEditingController(text: widget.existing?.author ?? '');
  late final _copies =
      TextEditingController(text: '${widget.existing?.totalCopies ?? 1}');
  late final _description =
      TextEditingController(text: widget.existing?.description ?? '');

  XFile? _cover;
  bool _removeCover = false;

  late String _format = widget.existing?.format ?? 'physical';
  PlatformFile? _pdf;
  bool _removePdf = false;

  bool get _isPdf => _format == 'pdf';

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _copies.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existingUrl = _removeCover ? null : widget.existing?.coverUrl;

    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.existing == null ? 'Add book' : 'Edit book',
                  style: AppTextStyles.headlineLarge),
              const SizedBox(height: spaceStandard),

              // Format is fixed once the book exists: switching a lent-out
              // physical book to a PDF would strand its copies, and switching
              // a PDF to physical would leave a file nothing points at.
              if (widget.existing == null)
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'physical',
                      label: Text('On the shelf'),
                      icon: Icon(Icons.menu_book, size: 18),
                    ),
                    ButtonSegment(
                      value: 'pdf',
                      label: Text('PDF'),
                      icon: Icon(Icons.picture_as_pdf, size: 18),
                    ),
                  ],
                  selected: {_format},
                  onSelectionChanged: (s) => setState(() => _format = s.first),
                )
              else
                Text(
                  widget.existing!.isPdf ? 'PDF book' : 'Physical book',
                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                ),
              const SizedBox(height: spaceLarge),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_cover != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      // network, not file: an XFile's path is a blob URL on
                      // web, which Image.file cannot open.
                      child: Image.network(_cover!.path,
                          width: 60, height: 82, fit: BoxFit.cover),
                    )
                  else
                    BookCover(url: existingUrl, width: 60, height: 82),
                  const SizedBox(width: spaceMedium),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickCover,
                          icon: const Icon(Icons.image_outlined, size: 18),
                          label: Text(
                            _cover != null || existingUrl != null
                                ? 'Change cover'
                                : 'Add cover',
                          ),
                        ),
                        if (_cover != null || existingUrl != null)
                          TextButton(
                            onPressed: () => setState(() {
                              _cover = null;
                              _removeCover = true;
                            }),
                            child: const Text('Remove cover',
                                style: TextStyle(color: colorRed)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _title,
                autofocus: widget.existing == null,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Give it a title' : null,
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _author,
                textCapitalization: TextCapitalization.words,
                decoration:
                    const InputDecoration(labelText: 'Author (optional)'),
              ),
              const SizedBox(height: spaceStandard),

              // A copy count is meaningless for a file — lend it to everyone
              // and there is still one of it. The field is absent rather than
              // disabled, because a greyed "1" invites the question.
              if (!_isPdf) ...[
                TextFormField(
                  controller: _copies,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Copies held'),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    // The column is CHECK (total_copies >= 1): a book with zero
                    // copies is not a book the library has.
                    if (n == null || n < 1) return 'At least one copy';
                    if (widget.existing != null &&
                        n < widget.existing!.copiesOnLoan) {
                      return 'Cannot be fewer than the '
                          '${widget.existing!.copiesOnLoan} currently on loan';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: spaceStandard),
              ] else
                _PdfField(
                  picked: _pdf,
                  existingUrl: _removePdf ? null : widget.existing?.pdfUrl,
                  onPick: _pickPdf,
                  onRemove: () => setState(() {
                    _pdf = null;
                    _removePdf = true;
                  }),
                ),

              TextFormField(
                controller: _description,
                maxLines: 2,
                // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
                maxLength: 500,
                decoration:
                    const InputDecoration(labelText: 'Description (optional)'),
              ),
              const SizedBox(height: spaceLarge),

              PrimaryButton(label: 'Save', onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickCover() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      // Covers are shown at thumbnail size and, at most, half a screen. A
      // 4000px photo would be a slow upload for no visible gain.
      maxWidth: 800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _cover = picked;
      _removeCover = false;
    });
  }

  Future<void> _pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      // ⚠️ ON WEB ONLY. A picked file on the web exists solely as bytes in the
      // page, so there is nothing to stream from and no choice.
      //
      // On mobile this stays FALSE, deliberately: the floor here is the
      // cheapest Android on the market, and pulling a 40MB scanned book into
      // RAM to hand it straight back out is an out-of-memory kill rather than
      // a slow moment. `uploadBookPdf` streams from `path` there instead.
      withData: kIsWeb,
    );
    final file = result?.files.singleOrNull;
    // Whichever half this platform provides.
    if (file == null || (file.bytes == null && file.path == null) || !mounted) {
      return;
    }

    setState(() {
      _pdf = file;
      _removePdf = false;
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final author = _author.text.trim();
    final description = _description.text.trim();

    Navigator.of(context).pop(BookDraft(
      title: _title.text.trim(),
      author: author.isEmpty ? null : author,
      // The copies field is not rendered for a PDF, so its controller still
      // holds whatever it was seeded with. One is what the provider writes.
      totalCopies: _isPdf ? 1 : int.parse(_copies.text.trim()),
      description: description.isEmpty ? null : description,
      format: _format,
      coverFile: _cover,
      removeCover: _removeCover,
      pdfFile: _pdf,
      removePdf: _removePdf,
    ));
  }
}

/// Pick, replace or clear the PDF file itself.
class _PdfField extends StatelessWidget {
  final PlatformFile? picked;
  final String? existingUrl;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const _PdfField({
    required this.picked,
    required this.existingUrl,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final has = picked != null || existingUrl != null;

    return Container(
      padding: const EdgeInsets.all(spaceStandard),
      margin: const EdgeInsets.only(bottom: spaceStandard),
      decoration: BoxDecoration(
        color: has ? context.pillTint : context.pageSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: has ? context.highlight : context.hairline),
      ),
      child: Row(
        children: [
          Icon(Icons.picture_as_pdf,
              color: has ? context.accent : context.textSecondary),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  // `name` rather than parsing `path`: on web a picked file has
                  // no path at all, and the name is the only thing that reads
                  // back as what the person chose.
                  picked != null
                      ? picked!.name
                      : (existingUrl != null ? 'File uploaded' : 'No file yet'),
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: has ? context.deep : context.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (!has)
                  Text(
                    'A PDF book without a file cannot be lent.',
                    style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: onPick,
            child: Text(has ? 'Replace' : 'Choose'),
          ),
          if (has)
            IconButton(
              icon: const Icon(Icons.close, size: 18, color: colorRed),
              tooltip: 'Remove file',
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}
