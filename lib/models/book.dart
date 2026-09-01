/// Maps to the `books` table, read through the `books_availability` view.
///
/// [copiesOnLoan] and [copiesAvailable] have no columns behind them — they are
/// computed by the view from open `book_loans`. Reading the `books` table
/// directly leaves both at their defaults, so a book would always look fully
/// available. Query the view.
///
/// The view must expose `description` and `created_at` as well; without them
/// `created_at` is absent and this model would throw on every row. It falls
/// back rather than crashing, but the view is the right place to fix it.
class Book {
  final String id;
  final String title;
  final String? author;
  final int totalCopies;
  final int copiesOnLoan;
  final int copiesAvailable;
  final String? description;

  /// Public URL of the cover in the `library-books` bucket, or null.
  ///
  /// Public because a book cover is not private and a signed URL per thumbnail
  /// would mean a round trip for every row in the catalogue.
  final String? coverUrl;

  /// 'physical' or 'pdf'.
  ///
  /// The only real difference is scarcity: a shelf runs out, a file does not.
  /// Everything else about a book — title, author, who borrowed it — is the
  /// same either way, which is why this is a column and not a second table.
  final String format;

  /// Public URL of the PDF, for a book that has one. Null for a physical book,
  /// and null for a PDF whose file has not been uploaded yet.
  final String? pdfUrl;

  final DateTime createdAt;

  const Book({
    required this.id,
    required this.title,
    this.author,
    required this.totalCopies,
    required this.copiesOnLoan,
    required this.copiesAvailable,
    this.coverUrl,
    this.format = 'physical',
    this.pdfUrl,
    this.description,
    required this.createdAt,
  });

  bool get isPdf => format == 'pdf';
  bool get isPhysical => format == 'physical';

  /// A PDF whose file has not been uploaded yet — a catalogue entry nobody can
  /// open. The librarian is warned rather than the row being rejected, because
  /// the row legitimately exists in that state between insert and upload.
  bool get isPdfWithoutFile => isPdf && (pdfUrl == null || pdfUrl!.isEmpty);

  /// ⚠️ A PDF NEVER RUNS OUT. Lending a file does not remove it from the
  /// shelf, so scarcity simply does not apply — the view keeps
  /// `copies_available` at `total_copies` for a PDF, and this guards the same
  /// rule on the client so a UI change cannot reintroduce it.
  ///
  /// The one exception: a PDF with no file uploaded cannot be lent at all.
  bool get hasAvailableCopies =>
      isPdf ? !isPdfWithoutFile : copiesAvailable > 0;

  /// Every copy is out. Drives the "unavailable" state on the book card, and
  /// is never true for a PDF.
  bool get isFullyLoaned => isPhysical && copiesAvailable <= 0;

  /// How availability reads on a card. A count means nothing for a file.
  String get availabilityLabel {
    if (isPdf) {
      return isPdfWithoutFile ? 'PDF — no file uploaded' : 'PDF — unlimited';
    }
    return isFullyLoaned
        ? 'All $totalCopies copies out'
        : '$copiesAvailable of $totalCopies available';
  }

  factory Book.fromJson(Map<String, dynamic> json) => Book(
    id:              json['id'] as String,
    title:           json['title'] as String,
    author:          json['author'] as String?,
    totalCopies:     (json['total_copies'] as num?)?.toInt() ?? 1,
    copiesOnLoan:    (json['copies_on_loan'] as num?)?.toInt() ?? 0,
    coverUrl:        json['cover_url'] as String?,
    format:          json['format'] as String? ?? 'physical',
    pdfUrl:          json['pdf_url'] as String?,
    // Defaults to totalCopies, not 1: reading the raw table should show a book
    // as fully available rather than inventing a single copy.
    copiesAvailable: (json['copies_available'] as num?)?.toInt()
                     ?? (json['total_copies'] as num?)?.toInt() ?? 1,
    description:     json['description'] as String?,
    createdAt:       json['created_at'] != null
                     ? DateTime.parse(json['created_at'] as String)
                     : DateTime.fromMillisecondsSinceEpoch(0),
  );
}
